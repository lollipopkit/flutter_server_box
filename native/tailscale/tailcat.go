// Copyright (c) ServerBox Contributors
// SPDX-License-Identifier: AGPL-3.0-or-later

package main

import (
	"context"
	"errors"
	"net"
	"net/http"
	"net/netip"
	"net/url"
	"strings"
	"sync"
	"time"

	"github.com/tailscale/tailcat"
	"tailscale.com/types/logger"
)

func init() {
	installTailcatRedirectPolicy()
}

var tailcatRedirectOnce sync.Once

// installTailcatRedirectPolicy enforces DERP map URL scheme/host/credential
// validation on every HTTP redirect followed by tailcat.FetchDERPMap, which
// uses http.DefaultClient.
func installTailcatRedirectPolicy() {
	tailcatRedirectOnce.Do(func() {
		prev := http.DefaultClient.CheckRedirect
		http.DefaultClient.CheckRedirect = func(req *http.Request, via []*http.Request) error {
			if isTailcatDerpMapRequest(req, via) {
				if err := checkTailcatDerpRedirect(req, via); err != nil {
					return err
				}
			}
			if prev != nil {
				return prev(req, via)
			}
			if len(via) >= 10 {
				return errors.New("stopped after 10 redirects")
			}
			return nil
		}
	})
}

func isTailcatDerpMapRequest(req *http.Request, via []*http.Request) bool {
	if req != nil && req.Header.Get("Tailcat-Mode") != "" {
		return true
	}
	for _, r := range via {
		if r != nil && r.Header.Get("Tailcat-Mode") != "" {
			return true
		}
	}
	return false
}

func checkTailcatDerpRedirect(req *http.Request, via []*http.Request) error {
	if req == nil || req.URL == nil {
		return errors.New("rejected DERP map redirect: empty target URL")
	}
	target := strings.TrimSpace(req.URL.String())
	if target == "" {
		return errors.New("rejected DERP map redirect: empty target URL")
	}
	if req.URL.User != nil {
		return errors.New("rejected DERP map redirect: DERP map URL must not include credentials")
	}
	if _, code, msg := validateTailcatDerpMapURL(target); code != CodeOK {
		return errors.New("rejected DERP map redirect: " + msg)
	}
	for _, prev := range via {
		if prev != nil && prev.URL != nil &&
			strings.EqualFold(prev.URL.Scheme, "https") &&
			!strings.EqualFold(req.URL.Scheme, "https") {
			return errors.New("rejected DERP map redirect: cannot downgrade from https:// to http://")
		}
	}
	return nil
}

const (
	tailcatDrainTimeout        = 250 * time.Millisecond
	tailcatColdStartMinTimeout = 15 * time.Second
)

var tailcatIdleTTL = 2 * time.Minute

type tailcatClientIface interface {
	DialTCPPort(ctx context.Context, port uint16) (net.Conn, error)
	DrainTCP(ctx context.Context) error
	Close() error
}

type tailcatPoolKey struct {
	addr       tailcat.Addr
	derpMapURL string
}

type tailcatEntry struct {
	key       tailcatPoolKey
	client    tailcatClientIface
	active    int
	warm      bool
	evicted   bool
	idleGen   uint64
	idleTimer *time.Timer
}

type tailcatClientPool struct {
	mu        sync.Mutex
	entries   map[tailcatPoolKey]*tailcatEntry
	newClient func(addr tailcat.Addr, derpMapURL string) tailcatClientIface
	idleTTL   func() time.Duration
}

func newTailcatClientPool(
	newClient func(addr tailcat.Addr, derpMapURL string) tailcatClientIface,
	idleTTL func() time.Duration,
) *tailcatClientPool {
	return &tailcatClientPool{
		entries:   make(map[tailcatPoolKey]*tailcatEntry),
		newClient: newClient,
		idleTTL:   idleTTL,
	}
}

var defaultTailcatPool = newTailcatClientPool(
	func(addr tailcat.Addr, derpMapURL string) tailcatClientIface {
		return &tailcat.Client{
			Server:     addr,
			DERPMapURL: derpMapURL,
			Logf:       logger.Discard,
		}
	},
	func() time.Duration { return tailcatIdleTTL },
)

func (p *tailcatClientPool) acquire(addr tailcat.Addr, derpMapURL string) (*tailcatEntry, bool) {
	key := tailcatPoolKey{addr: addr, derpMapURL: derpMapURL}
	p.mu.Lock()
	defer p.mu.Unlock()

	if entry, ok := p.entries[key]; ok && !entry.evicted {
		if entry.idleTimer != nil {
			entry.idleTimer.Stop()
			entry.idleTimer = nil
		}
		entry.idleGen++
		entry.active++
		return entry, entry.warm
	}

	entry := &tailcatEntry{
		key:    key,
		client: p.newClient(addr, derpMapURL),
		active: 1,
	}
	p.entries[key] = entry
	return entry, false
}

func (p *tailcatClientPool) markWarm(entry *tailcatEntry) {
	p.mu.Lock()
	entry.warm = true
	p.mu.Unlock()
}

func (p *tailcatClientPool) release(entry *tailcatEntry, failed bool) {
	var toClose tailcatClientIface
	var shouldDrain bool

	p.mu.Lock()
	if entry.active <= 0 {
		p.mu.Unlock()
		return
	}
	entry.active--
	if failed {
		if p.entries[entry.key] == entry {
			delete(p.entries, entry.key)
		}
		entry.evicted = true
		entry.idleGen++
		if entry.idleTimer != nil {
			entry.idleTimer.Stop()
			entry.idleTimer = nil
		}
		if entry.active == 0 {
			toClose = entry.client
			shouldDrain = entry.warm
		}
	} else if entry.evicted {
		if entry.active == 0 {
			toClose = entry.client
			shouldDrain = entry.warm
		}
	} else if entry.active == 0 {
		entry.idleGen++
		gen := entry.idleGen
		ttl := p.idleTTL()
		if ttl <= 0 {
			if p.entries[entry.key] == entry {
				delete(p.entries, entry.key)
			}
			entry.evicted = true
			toClose = entry.client
			shouldDrain = entry.warm
		} else {
			entry.idleTimer = time.AfterFunc(ttl, func() {
				p.evictIfIdle(entry, gen)
			})
		}
	}
	p.mu.Unlock()

	if toClose != nil {
		closeTailcatClientAsync(toClose, shouldDrain)
	}
}

func (p *tailcatClientPool) evictIfIdle(entry *tailcatEntry, gen uint64) {
	var toClose tailcatClientIface
	var shouldDrain bool

	p.mu.Lock()
	if !entry.evicted &&
		entry.active == 0 &&
		entry.idleGen == gen &&
		p.entries[entry.key] == entry {
		delete(p.entries, entry.key)
		entry.evicted = true
		entry.idleTimer = nil
		toClose = entry.client
		shouldDrain = entry.warm
	}
	p.mu.Unlock()

	if toClose != nil {
		closeTailcatClient(toClose, shouldDrain)
	}
}

func closeTailcatClientAsync(client tailcatClientIface, drain bool) {
	// Run DrainTCP + client.Close off the FFI caller thread so closing a
	// Tailcat socket never stalls the Flutter UI isolate.
	go closeTailcatClient(client, drain)
}

func closeTailcatClient(client tailcatClientIface, drain bool) {
	// Only drain clients that completed startup: upstream tailcat.Client.DrainTCP
	// dereferences c.lb.ns without a nil guard, so calling it after a failed
	// cold start can panic the host process.
	if drain {
		drainCtx, drainCancel := context.WithTimeout(context.Background(), tailcatDrainTimeout)
		_ = client.DrainTCP(drainCtx)
		drainCancel()
	}
	_ = client.Close()
}

func sanitizeTailcatErr(err error, secretAddr string) string {
	if err == nil {
		return ""
	}
	msg := err.Error()
	if secretAddr != "" {
		msg = strings.ReplaceAll(msg, secretAddr, "<tailcat>")
	}
	return msg
}

func validateTailcatAddr(rawAddr string) (tailcat.Addr, int32, string) {
	trimmed := strings.TrimSpace(rawAddr)
	if trimmed == "" {
		return "", CodeInvalidArg, "tailcat address is empty"
	}
	addr := tailcat.Addr(trimmed)
	ci, err := tailcat.ParseAddr(addr)
	if err != nil {
		return "", CodeInvalidArg, "invalid tailcat address"
	}
	if ci.ServerPublic.IsZero() {
		return "", CodeInvalidArg, "tailcat address lacks a server public key"
	}
	if ci.ServerDiscoPublic.IsZero() {
		return "", CodeInvalidArg, "legacy tailcat address lacks a disco key"
	}
	if len(ci.Region) == 0 && ci.RegionID == 0 {
		return "", CodeInvalidArg, "tailcat address lacks a DERP region"
	}
	return addr, CodeOK, ""
}

func isLocalOrPrivateHost(host string) bool {
	h := strings.ToLower(strings.TrimSpace(host))
	if h == "" {
		return false
	}
	if h == "localhost" || strings.HasSuffix(h, ".localhost") {
		return true
	}
	if idx := strings.IndexByte(h, '%'); idx >= 0 {
		h = h[:idx]
	}
	ip, err := netip.ParseAddr(h)
	if err != nil {
		return false
	}
	ip = ip.Unmap()
	return ip.IsLoopback() || ip.IsPrivate() || ip.IsLinkLocalUnicast()
}

func validateTailcatDerpMapURL(rawURL string) (string, int32, string) {
	trimmed := strings.TrimSpace(rawURL)
	if trimmed == "" {
		return "", CodeOK, ""
	}
	parsed, err := url.Parse(trimmed)
	if err != nil || parsed == nil {
		return "", CodeInvalidArg, "invalid DERP map URL"
	}
	if parsed.User != nil {
		return "", CodeInvalidArg, "DERP map URL must not include credentials"
	}
	host := parsed.Hostname()
	if parsed.Host == "" || host == "" {
		return "", CodeInvalidArg, "DERP map URL must include a host"
	}
	scheme := strings.ToLower(parsed.Scheme)
	switch scheme {
	case "https":
		return trimmed, CodeOK, ""
	case "http":
		if !isLocalOrPrivateHost(host) {
			return "", CodeInvalidArg, "http:// DERP map URL is only allowed for loopback or private hosts"
		}
		return trimmed, CodeOK, ""
	default:
		return "", CodeInvalidArg, "DERP map URL must use https://"
	}
}

func tailcatDialTCP(
	rawAddr string,
	rawDerpMapURL string,
	port int32,
	timeout time.Duration,
) (int32, int32, string) {
	return tailcatDialTCPWithPool(defaultTailcatPool, rawAddr, rawDerpMapURL, port, timeout)
}

func tailcatDialTCPWithPool(
	pool *tailcatClientPool,
	rawAddr string,
	rawDerpMapURL string,
	port int32,
	timeout time.Duration,
) (int32, int32, string) {
	initHostinfo()
	installTailcatRedirectPolicy()

	addr, code, errMsg := validateTailcatAddr(rawAddr)
	if code != CodeOK {
		return 0, code, errMsg
	}
	derpMapURL, code, errMsg := validateTailcatDerpMapURL(rawDerpMapURL)
	if code != CodeOK {
		return 0, code, errMsg
	}
	if port < 1 || port > 65535 {
		return 0, CodeInvalidArg, "invalid target port"
	}
	if timeout <= 0 {
		timeout = tailcatColdStartMinTimeout
	}

	entry, warm := pool.acquire(addr, derpMapURL)
	dialTimeout := timeout
	if !warm && dialTimeout < tailcatColdStartMinTimeout {
		// Cold startup builds WireGuard + netstack, fetches the DERP map, and
		// performs the meow handshake (up to 10s internal ping timeout).
		dialTimeout = tailcatColdStartMinTimeout
	}

	ctx, cancel := context.WithTimeout(context.Background(), dialTimeout)
	defer cancel()

	conn, err := entry.client.DialTCPPort(ctx, uint16(port))
	if err != nil {
		pool.release(entry, true)
		sanitized := sanitizeTailcatErr(err, string(addr))
		if errors.Is(err, context.DeadlineExceeded) {
			return 0, CodeTimeout, sanitized
		}
		var netErr net.Error
		if errors.As(err, &netErr) && netErr.Timeout() {
			return 0, CodeTimeout, sanitized
		}
		return 0, CodeDialFailed, sanitized
	}

	pool.markWarm(entry)

	var closeOnce sync.Once
	onClose := func() {
		closeOnce.Do(func() {
			pool.release(entry, false)
		})
	}
	id := registerStandaloneConn(conn, onClose)
	return id, CodeOK, ""
}
