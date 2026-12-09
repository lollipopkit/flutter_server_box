// Copyright (c) ServerBox Contributors
// SPDX-License-Identifier: AGPL-3.0-or-later

// Package main implements a cross-platform userspace Tailscale C ABI backed by
// tailscale.com/tsnet. Multiple Tailscale accounts can run side by side inside
// the same process without occupying the OS VPN slot.
package main

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net"
	"net/url"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"sync"
	"sync/atomic"
	"time"

	"tailscale.com/client/local"
	"tailscale.com/envknob"
	"tailscale.com/hostinfo"
	"tailscale.com/ipn"
	"tailscale.com/net/netns"
	"tailscale.com/tsnet"
	"tailscale.com/types/logger"
)

// Typed status codes returned across the C ABI so Dart never branches on error
// strings.
const (
	CodeOK             int32 = 0
	CodeInvalidHandle  int32 = -1
	CodeInvalidArg     int32 = -2
	CodeAlreadyStarted int32 = -3
	CodeNotStarted     int32 = -4
	CodeAuthRequired   int32 = -5
	CodeAuthFailed     int32 = -6
	CodeTimeout        int32 = -7
	CodeDialFailed     int32 = -8
	CodeEOF            int32 = -9
	CodeIO             int32 = -10
	CodeInternal       int32 = -11
)

// controlMarker names the file in a state directory recording the control
// server URL (empty for tailscale.com) whose node key the directory holds.
const controlMarker = "serverbox-control"

// NodeConfig holds the immutable configuration for one userspace Tailscale node.
type NodeConfig struct {
	AccountID  string
	StateDir   string
	Hostname   string
	ControlURL string
	AuthKey    string
	Ephemeral  bool
}

// NodeStateSnapshot is the JSON payload returned by GetStateJSON.
type NodeStateSnapshot struct {
	State       string   `json:"state"`
	AuthURL     string   `json:"authUrl,omitempty"`
	Tailnet     string   `json:"tailnet,omitempty"`
	SelfName    string   `json:"selfName,omitempty"`
	SelfDNSName string   `json:"selfDnsName,omitempty"`
	IPs         []string `json:"ips,omitempty"`
	LastError   string   `json:"lastError,omitempty"`
}

type managedNode struct {
	handle    int32
	accountID string
	cfg       NodeConfig
	srv       *tsnet.Server

	startMu     sync.Mutex
	mu          sync.Mutex
	started     bool
	watchFailed bool
	closed      bool
	nodeCtx     context.Context
	nodeCancel  context.CancelFunc
	watchEnd    chan struct{}
	state       NodeStateSnapshot
	notify      chan struct{}
	conns       map[int32]*managedConn
}

type ipnBusWatcher interface {
	Next() (ipn.Notify, error)
	Close() error
}

var (
	watchRetryInitialBackoff    = 200 * time.Millisecond
	watchRetryMaxBackoff        = 5 * time.Second
	watchMaxConsecutiveFailures = 5
	watchStableWindow           = 5 * time.Second
)

type managedConn struct {
	id         int32
	nodeHandle int32
	conn       net.Conn
	onClose    func()
}

var (
	hostinfoOnce sync.Once

	regMu       sync.Mutex
	nextHandle  atomic.Int32
	nodesByID   = map[int32]*managedNode{}
	nodesByAcc  = map[string]int32{}
	deletedAccs = map[string]struct{}{}

	connMu     sync.Mutex
	nextConnID atomic.Int32
	connsByID  = map[int32]*managedConn{}
)

func setAccountDeleted(accountID string, deleted bool) {
	id := strings.TrimSpace(accountID)
	if id == "" {
		return
	}
	regMu.Lock()
	if deleted {
		deletedAccs[id] = struct{}{}
	} else {
		delete(deletedAccs, id)
	}
	regMu.Unlock()
}

func initHostinfo() {
	hostinfoOnce.Do(func() {
		// Disable Tailscale telemetry log uploads by default.
		if os.Getenv("TS_NO_LOGS_NO_SUPPORT") != "true" {
			envknob.SetNoLogsNoSupport()
		}
		// Pure userspace tsnet owns no OS TUN or routes (matching tailscaled
		// --tun=userspace-networking), so outbound traffic should follow the OS
		// routing table including any active system VPN instead of binding via
		// IP_BOUND_IF to the underlying physical interface.
		netns.SetEnabled(false)
		hostinfo.SetApp("serverbox")
	})
}

func validateNodeConfig(cfg NodeConfig) error {
	if strings.TrimSpace(cfg.AccountID) == "" {
		return errors.New("account id must not be empty")
	}
	if strings.TrimSpace(cfg.StateDir) == "" {
		return errors.New("state dir must not be empty")
	}
	if raw := strings.TrimSpace(cfg.ControlURL); raw != "" {
		u, err := url.Parse(raw)
		if err != nil || (u.Scheme != "https" && u.Scheme != "http") || u.Host == "" || u.User != nil {
			return fmt.Errorf("invalid control url: %q", raw)
		}
	}
	return nil
}

func isSafeAuthURL(raw, controlURL string) bool {
	trimmed := strings.TrimSpace(raw)
	if trimmed == "" {
		return false
	}
	u, err := url.Parse(trimmed)
	if err != nil || u.Host == "" || u.User != nil {
		return false
	}
	switch strings.ToLower(u.Scheme) {
	case "https":
		return true
	case "http":
		ctrl := strings.TrimSpace(controlURL)
		if ctrl == "" {
			return false
		}
		cu, err := url.Parse(ctrl)
		return err == nil && strings.EqualFold(cu.Scheme, "http")
	default:
		return false
	}
}

func openNode(cfg NodeConfig) (int32, int32, string) {
	if err := validateNodeConfig(cfg); err != nil {
		return 0, CodeInvalidArg, err.Error()
	}
	initHostinfo()

	cfg.AccountID = strings.TrimSpace(cfg.AccountID)
	cfg.StateDir = strings.TrimSpace(cfg.StateDir)
	cfg.Hostname = strings.TrimSpace(cfg.Hostname)
	cfg.ControlURL = strings.TrimSpace(cfg.ControlURL)
	cfg.AuthKey = strings.TrimSpace(cfg.AuthKey)

	regMu.Lock()
	defer regMu.Unlock()

	if _, gone := deletedAccs[cfg.AccountID]; gone {
		return 0, CodeInvalidHandle, "Tailscale account was deleted"
	}

	if existingHandle, ok := nodesByAcc[cfg.AccountID]; ok {
		return existingHandle, CodeOK, ""
	}

	hostname := cfg.Hostname
	if hostname == "" {
		hostname = "serverbox"
	}

	// Pass the official control URL explicitly for default accounts so tsnet
	// never inherits an unrelated TS_CONTROL_URL from the desktop environment.
	srvControlURL := cfg.ControlURL
	if srvControlURL == "" {
		srvControlURL = ipn.DefaultControlURL
	}

	srv := &tsnet.Server{
		Dir:        cfg.StateDir,
		Hostname:   hostname,
		ControlURL: srvControlURL,
		AuthKey:    cfg.AuthKey,
		Ephemeral:  cfg.Ephemeral,
		Logf:       logger.Discard,
		UserLogf:   logger.Discard,
	}

	handle := nextHandle.Add(1)
	if handle <= 0 {
		handle = 1
		nextHandle.Store(1)
	}

	nodeCtx, nodeCancel := context.WithCancel(context.Background())
	node := &managedNode{
		handle:     handle,
		accountID:  cfg.AccountID,
		cfg:        cfg,
		srv:        srv,
		nodeCtx:    nodeCtx,
		nodeCancel: nodeCancel,
		state: NodeStateSnapshot{
			State: "NoState",
		},
		notify: make(chan struct{}),
		conns:  map[int32]*managedConn{},
	}
	nodesByID[handle] = node
	nodesByAcc[cfg.AccountID] = handle
	return handle, CodeOK, ""
}

func lookupNode(accountID string) int32 {
	accountID = strings.TrimSpace(accountID)
	if accountID == "" {
		return 0
	}
	regMu.Lock()
	defer regMu.Unlock()
	return nodesByAcc[accountID]
}

func getNode(handle int32) *managedNode {
	regMu.Lock()
	defer regMu.Unlock()
	return nodesByID[handle]
}

func (n *managedNode) broadcastLocked() {
	close(n.notify)
	n.notify = make(chan struct{})
}

func (n *managedNode) setError(err error) {
	if err == nil {
		return
	}
	n.mu.Lock()
	n.state.LastError = err.Error()
	n.broadcastLocked()
	n.mu.Unlock()
}

func ambientAuthEnvVar() string {
	for _, name := range ambientAuthEnvVars {
		if strings.TrimSpace(os.Getenv(name)) != "" {
			return name
		}
	}
	return ""
}

func (n *managedNode) start() int32 {
	n.startMu.Lock()
	defer n.startMu.Unlock()

	n.mu.Lock()
	if n.closed {
		n.mu.Unlock()
		return CodeInvalidHandle
	}
	if n.watchFailed {
		n.mu.Unlock()
		return CodeInternal
	}
	if n.started {
		n.mu.Unlock()
		return CodeOK
	}
	stateDir := n.cfg.StateDir
	n.mu.Unlock()

	if err := os.MkdirAll(stateDir, 0o700); err != nil {
		n.setError(err)
		return CodeIO
	}
	if err := excludeFromBackup(stateDir); err != nil {
		n.setError(err)
		return CodeIO
	}
	// Written atomically before the node can persist a key, so state on disk
	// always names the control server that issued it (TailscaleManager reads it).
	if err := writeControlMarker(stateDir, n.cfg.ControlURL); err != nil {
		n.setError(err)
		return CodeIO
	}
	// tsnet v1.106.4 has no Server field to disable ambient auth env var
	// fallback when Server.AuthKey is empty (and resolveAuthKey runs before
	// checking existing login state), while os.Unsetenv in a multithreaded cgo
	// library is unsafe. Refuse starting interactive nodes while any ambient
	// auth env var is set so credentials are never leaked or minted implicitly.
	if n.cfg.AuthKey == "" {
		if envName := ambientAuthEnvVar(); envName != "" {
			n.setError(fmt.Errorf(
				"ambient %s environment variable is set; unset it before starting interactive Tailscale login",
				envName,
			))
			return CodeInvalidArg
		}
	}
	if err := n.srv.Start(); err != nil {
		_ = n.srv.Close()
		n.setError(err)
		return CodeInternal
	}

	n.mu.Lock()
	if n.closed {
		n.mu.Unlock()
		_ = n.srv.Close()
		return CodeInvalidHandle
	}
	n.started = true
	n.watchEnd = make(chan struct{})
	n.state.State = "Starting"
	n.state.LastError = ""
	n.broadcastLocked()
	n.mu.Unlock()

	go n.watchBus(n.nodeCtx)
	return CodeOK
}

func writeControlMarker(stateDir, controlURL string) error {
	target := filepath.Join(stateDir, controlMarker)
	if existing, err := os.ReadFile(target); err == nil && string(existing) == controlURL {
		return nil
	}
	tmp, err := os.CreateTemp(stateDir, controlMarker+".tmp-*")
	if err != nil {
		return err
	}
	tmpPath := tmp.Name()
	cleanup := true
	defer func() {
		if cleanup {
			_ = os.Remove(tmpPath)
		}
	}()
	if err := tmp.Chmod(0o600); err != nil {
		_ = tmp.Close()
		return err
	}
	if _, err := tmp.WriteString(controlURL); err != nil {
		_ = tmp.Close()
		return err
	}
	if err := tmp.Close(); err != nil {
		return err
	}
	if err := os.Rename(tmpPath, target); err != nil {
		return err
	}
	cleanup = false
	return nil
}

func (n *managedNode) watchBus(ctx context.Context) {
	defer close(n.watchEnd)

	var lc *local.Client
	openWatcher := func(ctx context.Context) (ipnBusWatcher, error) {
		var err error
		lc, err = n.srv.LocalClient()
		if err != nil {
			return nil, err
		}
		return lc.WatchIPNBus(ctx, ipn.NotifyInitialState)
	}
	n.watchLoop(ctx, openWatcher, func(notif ipn.Notify) {
		if notif.State != nil && *notif.State == ipn.Running && lc != nil {
			n.refreshSelfMetadata(ctx, lc)
		}
		n.applyNotify(notif)
		if notif.SelfChange != nil && lc != nil {
			n.refreshSelfMetadata(ctx, lc)
		}
	})
}

func (n *managedNode) watchLoop(
	ctx context.Context,
	openWatcher func(context.Context) (ipnBusWatcher, error),
	onNotify func(ipn.Notify),
) {
	backoff := watchRetryInitialBackoff
	if backoff <= 0 {
		backoff = time.Millisecond
	}
	consecutiveFailures := 0

	waitRetry := func(err error) bool {
		if ctx.Err() != nil {
			return false
		}
		consecutiveFailures++
		if consecutiveFailures >= watchMaxConsecutiveFailures {
			n.markWatchFailed(err)
			return false
		}
		timer := time.NewTimer(backoff)
		select {
		case <-ctx.Done():
			timer.Stop()
			return false
		case <-timer.C:
		}
		backoff *= 2
		if backoff > watchRetryMaxBackoff {
			backoff = watchRetryMaxBackoff
		}
		return true
	}

	for ctx.Err() == nil {
		watcher, err := openWatcher(ctx)
		if err != nil {
			if !waitRetry(err) {
				return
			}
			continue
		}

		var healthySince time.Time
		eventsOnStream := 0
		var nextErr error
		var stableBeforeErr bool
		for {
			notif, err := watcher.Next()
			if err != nil {
				nextErr = err
				stableBeforeErr = eventsOnStream > 0 &&
					!healthySince.IsZero() &&
					time.Since(healthySince) >= watchStableWindow
				break
			}
			eventsOnStream++
			// Only reset retry accounting once the stream has progressed past
			// its initial snapshot (or stayed healthy across the stability
			// window), so a stream that dies immediately after its initial
			// snapshot still reaches watchMaxConsecutiveFailures.
			if eventsOnStream >= 2 ||
				(!healthySince.IsZero() && time.Since(healthySince) >= watchStableWindow) {
				consecutiveFailures = 0
				backoff = watchRetryInitialBackoff
				if backoff <= 0 {
					backoff = time.Millisecond
				}
			}
			onNotify(notif)
			if eventsOnStream == 1 {
				healthySince = time.Now()
			}
		}
		_ = watcher.Close()

		// A quiet stream that delivered its initial notification and stayed
		// healthy for at least watchStableWindow before its terminating error
		// gets a fresh retry budget.
		if stableBeforeErr {
			consecutiveFailures = 0
			backoff = watchRetryInitialBackoff
			if backoff <= 0 {
				backoff = time.Millisecond
			}
		}

		if !waitRetry(nextErr) {
			return
		}
	}
}

func (n *managedNode) markWatchFailed(err error) {
	n.mu.Lock()
	n.watchFailed = true
	if err != nil {
		n.state.LastError = err.Error()
	}
	n.broadcastLocked()
	n.mu.Unlock()
}

func (n *managedNode) refreshSelfMetadata(ctx context.Context, lc *local.Client) {
	stCtx, cancel := context.WithTimeout(ctx, 5*time.Second)
	defer cancel()
	st, err := lc.StatusWithoutPeers(stCtx)
	if err != nil || st == nil {
		return
	}
	n.mu.Lock()
	defer n.mu.Unlock()
	changed := false
	if st.CurrentTailnet != nil && st.CurrentTailnet.Name != "" && n.state.Tailnet != st.CurrentTailnet.Name {
		n.state.Tailnet = st.CurrentTailnet.Name
		changed = true
	}
	if st.Self != nil {
		if st.Self.HostName != "" && n.state.SelfName != st.Self.HostName {
			n.state.SelfName = st.Self.HostName
			changed = true
		}
		if dns := strings.TrimSuffix(st.Self.DNSName, "."); dns != "" && n.state.SelfDNSName != dns {
			n.state.SelfDNSName = dns
			changed = true
		}
		ips := make([]string, 0, len(st.TailscaleIPs))
		for _, ip := range st.TailscaleIPs {
			ips = append(ips, ip.String())
		}
		if !equalStringSlices(n.state.IPs, ips) {
			n.state.IPs = ips
			changed = true
		}
	}
	if changed {
		n.broadcastLocked()
	}
}

func (n *managedNode) applyNotify(notif ipn.Notify) {
	n.mu.Lock()
	defer n.mu.Unlock()

	changed := false
	if notif.State != nil {
		next := notif.State.String()
		if next != n.state.State {
			n.state.State = next
			changed = true
		}
		if *notif.State == ipn.Running {
			if n.state.AuthURL != "" {
				n.state.AuthURL = ""
				changed = true
			}
			if n.state.LastError != "" {
				n.state.LastError = ""
				changed = true
			}
		}
	}
	if notif.BrowseToURL != nil && *notif.BrowseToURL != "" {
		if isSafeAuthURL(*notif.BrowseToURL, n.cfg.ControlURL) && n.state.AuthURL != *notif.BrowseToURL {
			n.state.AuthURL = *notif.BrowseToURL
			changed = true
		}
	}
	if notif.ErrMessage != nil && *notif.ErrMessage != "" {
		if n.state.LastError != *notif.ErrMessage {
			n.state.LastError = *notif.ErrMessage
			changed = true
		}
	}
	if changed {
		n.broadcastLocked()
	}
}

func equalStringSlices(a, b []string) bool {
	if len(a) != len(b) {
		return false
	}
	for i := range a {
		if a[i] != b[i] {
			return false
		}
	}
	return true
}

func (n *managedNode) startLoginInteractive() int32 {
	if code := n.start(); code != CodeOK {
		return code
	}
	lc, err := n.srv.LocalClient()
	if err != nil {
		n.setError(err)
		return CodeInternal
	}
	ctx, cancel := context.WithTimeout(n.nodeCtx, 15*time.Second)
	defer cancel()
	if err := lc.StartLoginInteractive(ctx); err != nil {
		if n.nodeCtx.Err() != nil {
			return CodeInvalidHandle
		}
		n.setError(err)
		return CodeAuthFailed
	}
	return CodeOK
}

func (n *managedNode) waitUp(timeout time.Duration) int32 {
	if code := n.start(); code != CodeOK {
		return code
	}
	if timeout <= 0 {
		timeout = 30 * time.Second
	}
	timer := time.NewTimer(timeout)
	defer timer.Stop()

	for {
		n.mu.Lock()
		if n.closed {
			n.mu.Unlock()
			return CodeInvalidHandle
		}
		if n.watchFailed {
			n.mu.Unlock()
			return CodeInternal
		}
		st := n.state.State
		authURL := n.state.AuthURL
		lastErr := n.state.LastError
		ch := n.notify
		n.mu.Unlock()

		switch st {
		case "Running":
			return CodeOK
		case "NeedsLogin":
			// tsnet can publish NeedsLogin before the auth key exchange
			// finishes. Only an interactive URL or a missing key requires
			// the caller to stop waiting and ask the user to sign in.
			if authURL != "" || strings.TrimSpace(n.cfg.AuthKey) == "" {
				return CodeAuthRequired
			}
			if lastErr != "" {
				return CodeAuthFailed
			}
		case "NeedsMachineAuth":
			return CodeAuthFailed
		}

		select {
		case <-ch:
		case <-timer.C:
			return CodeTimeout
		}
	}
}

func (n *managedNode) stateJSON() (string, int32) {
	n.mu.Lock()
	snap := n.state
	if len(n.state.IPs) > 0 {
		snap.IPs = append([]string(nil), n.state.IPs...)
	}
	n.mu.Unlock()

	raw, err := json.Marshal(snap)
	if err != nil {
		return "", CodeInternal
	}
	return string(raw), CodeOK
}

func (n *managedNode) statusJSON(timeout time.Duration) (string, int32) {
	n.mu.Lock()
	started := n.started && !n.closed
	watchFailed := n.watchFailed
	n.mu.Unlock()
	if watchFailed {
		return "", CodeInternal
	}
	if !started {
		return "", CodeNotStarted
	}
	lc, err := n.srv.LocalClient()
	if err != nil {
		n.setError(err)
		return "", CodeInternal
	}
	if timeout <= 0 {
		timeout = 10 * time.Second
	}
	ctx, cancel := context.WithTimeout(n.nodeCtx, timeout)
	defer cancel()
	st, err := lc.Status(ctx)
	if err != nil {
		if n.nodeCtx.Err() != nil {
			return "", CodeInvalidHandle
		}
		n.setError(err)
		if errors.Is(err, context.DeadlineExceeded) {
			return "", CodeTimeout
		}
		return "", CodeIO
	}
	raw, err := json.Marshal(st)
	if err != nil {
		n.setError(err)
		return "", CodeInternal
	}
	return string(raw), CodeOK
}

func (n *managedNode) dialTCP(host string, port int32, timeout time.Duration) (int32, int32, string) {
	host = strings.TrimSpace(host)
	if host == "" || port < 1 || port > 65535 {
		return 0, CodeInvalidArg, "invalid target host or port"
	}
	if timeout <= 0 {
		timeout = 15 * time.Second
	}
	deadline := time.Now().Add(timeout)

	if code := n.waitUp(time.Until(deadline)); code != CodeOK {
		return 0, code, n.lastError()
	}

	remaining := time.Until(deadline)
	if remaining <= 0 {
		return 0, CodeTimeout, "dial timed out"
	}
	ctx, cancel := context.WithTimeout(n.nodeCtx, remaining)
	defer cancel()

	addr := net.JoinHostPort(host, strconv.Itoa(int(port)))
	c, err := n.srv.Dial(ctx, "tcp", addr)
	if err != nil {
		if n.nodeCtx.Err() != nil {
			return 0, CodeInvalidHandle, "node closed"
		}
		if errors.Is(err, context.DeadlineExceeded) {
			return 0, CodeTimeout, err.Error()
		}
		var netErr net.Error
		if errors.As(err, &netErr) && netErr.Timeout() {
			return 0, CodeTimeout, err.Error()
		}
		return 0, CodeDialFailed, err.Error()
	}

	id := registerConn(n, c)
	if id == 0 {
		_ = c.Close()
		return 0, CodeInvalidHandle, "node closed"
	}
	return id, CodeOK, ""
}

func registerConn(n *managedNode, c net.Conn) int32 {
	id := nextConnID.Add(1)
	if id <= 0 {
		id = 1
		nextConnID.Store(1)
	}
	mc := &managedConn{id: id, nodeHandle: n.handle, conn: c}

	n.mu.Lock()
	if n.closed {
		n.mu.Unlock()
		return 0
	}
	n.conns[id] = mc
	connMu.Lock()
	connsByID[id] = mc
	connMu.Unlock()
	n.mu.Unlock()
	return id
}

func registerStandaloneConn(c net.Conn, onClose func()) int32 {
	id := nextConnID.Add(1)
	if id <= 0 {
		id = 1
		nextConnID.Store(1)
	}
	mc := &managedConn{id: id, nodeHandle: 0, conn: c, onClose: onClose}
	connMu.Lock()
	connsByID[id] = mc
	connMu.Unlock()
	return id
}

func connRead(connID int32, dst []byte, timeout time.Duration) (int32, int32) {
	mc := getConn(connID)
	if mc == nil {
		return 0, CodeInvalidHandle
	}
	if len(dst) == 0 {
		return 0, CodeOK
	}
	if timeout > 0 {
		_ = mc.conn.SetReadDeadline(time.Now().Add(timeout))
	} else {
		_ = mc.conn.SetReadDeadline(time.Time{})
	}
	n, err := mc.conn.Read(dst)
	if n > 0 {
		return int32(n), CodeOK
	}
	if err != nil {
		if errors.Is(err, io.EOF) {
			return 0, CodeEOF
		}
		var netErr net.Error
		if errors.As(err, &netErr) && netErr.Timeout() {
			return 0, CodeTimeout
		}
		return 0, CodeIO
	}
	return 0, CodeOK
}

func connWrite(connID int32, src []byte, timeout time.Duration) (int32, int32) {
	mc := getConn(connID)
	if mc == nil {
		return 0, CodeInvalidHandle
	}
	if len(src) == 0 {
		return 0, CodeOK
	}
	if timeout > 0 {
		_ = mc.conn.SetWriteDeadline(time.Now().Add(timeout))
	} else {
		_ = mc.conn.SetWriteDeadline(time.Time{})
	}
	n, err := mc.conn.Write(src)
	if err != nil {
		var netErr net.Error
		if errors.As(err, &netErr) && netErr.Timeout() {
			return int32(n), CodeTimeout
		}
		return int32(n), CodeIO
	}
	return int32(n), CodeOK
}

func connCloseWrite(connID int32) int32 {
	mc := getConn(connID)
	if mc == nil {
		return CodeInvalidHandle
	}
	if cw, ok := mc.conn.(interface{ CloseWrite() error }); ok {
		if err := cw.CloseWrite(); err != nil {
			return CodeIO
		}
	}
	return CodeOK
}

func connClose(connID int32) int32 {
	connMu.Lock()
	mc := connsByID[connID]
	delete(connsByID, connID)
	connMu.Unlock()

	if mc == nil {
		return CodeInvalidHandle
	}
	if mc.nodeHandle > 0 {
		if node := getNode(mc.nodeHandle); node != nil {
			node.mu.Lock()
			delete(node.conns, connID)
			node.mu.Unlock()
		}
	}
	_ = mc.conn.Close()
	if mc.onClose != nil {
		mc.onClose()
	}
	return CodeOK
}

func getConn(connID int32) *managedConn {
	connMu.Lock()
	defer connMu.Unlock()
	return connsByID[connID]
}

func (n *managedNode) logout(timeout time.Duration) int32 {
	n.mu.Lock()
	started := n.started && !n.closed
	n.mu.Unlock()
	if !started {
		closeNode(n.handle)
		return CodeNotStarted
	}
	logoutCode := CodeOK
	lc, err := n.srv.LocalClient()
	if err != nil {
		n.setError(err)
		logoutCode = CodeInternal
	} else {
		if timeout <= 0 {
			timeout = 10 * time.Second
		}
		ctx, cancel := context.WithTimeout(n.nodeCtx, timeout)
		err = lc.Logout(ctx)
		cancel()
		if err != nil {
			n.setError(err)
			if errors.Is(err, context.DeadlineExceeded) {
				logoutCode = CodeTimeout
			} else if n.nodeCtx.Err() != nil {
				logoutCode = CodeInvalidHandle
			} else {
				logoutCode = CodeIO
			}
		}
	}
	closeCode := closeNode(n.handle)
	if logoutCode != CodeOK {
		return logoutCode
	}
	return closeCode
}

func closeNode(handle int32) int32 {
	regMu.Lock()
	n := nodesByID[handle]
	if n != nil {
		delete(nodesByID, handle)
		if nodesByAcc[n.accountID] == handle {
			delete(nodesByAcc, n.accountID)
		}
	}
	regMu.Unlock()

	if n == nil {
		return CodeInvalidHandle
	}

	n.mu.Lock()
	n.closed = true
	activeConns := make([]*managedConn, 0, len(n.conns))
	for id, mc := range n.conns {
		activeConns = append(activeConns, mc)
		delete(n.conns, id)
	}
	if len(activeConns) > 0 {
		connMu.Lock()
		for _, mc := range activeConns {
			delete(connsByID, mc.id)
		}
		connMu.Unlock()
	}
	n.state.State = "Stopped"
	n.broadcastLocked()
	n.mu.Unlock()

	for _, mc := range activeConns {
		_ = mc.conn.Close()
	}

	if n.nodeCancel != nil {
		n.nodeCancel()
	}

	// Wait for any in-flight start() to complete so srv.Start() and srv.Close()
	// never overlap. If start() was running, it observes n.closed and closes
	// srv itself before releasing startMu.
	n.startMu.Lock()
	n.mu.Lock()
	started := n.started
	watchEnd := n.watchEnd
	n.started = false
	n.mu.Unlock()
	if started {
		_ = n.srv.Close()
	}
	n.startMu.Unlock()

	if watchEnd != nil {
		select {
		case <-watchEnd:
		case <-time.After(2 * time.Second):
		}
	}
	return CodeOK
}

func (n *managedNode) lastError() string {
	n.mu.Lock()
	defer n.mu.Unlock()
	return n.state.LastError
}

func main() {}
