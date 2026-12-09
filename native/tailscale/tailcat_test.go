// Copyright (c) ServerBox Contributors
// SPDX-License-Identifier: AGPL-3.0-or-later

package main

import (
	"context"
	"encoding/json"
	"errors"
	"net"
	"net/http"
	"net/http/httptest"
	"net/url"
	"strings"
	"sync"
	"sync/atomic"
	"testing"
	"time"

	"github.com/tailscale/tailcat"
	"tailscale.com/tailcfg"
	"tailscale.com/types/key"
)

func sampleValidTailcatAddr() string {
	validInfo := tailcat.ConnInfo{
		ServerPublic:      tailcat.NodePublic{NodePublic: key.NewNode().Public()},
		ServerDiscoPublic: tailcat.DiscoPublic{DiscoPublic: key.NewDisco().Public()},
		RegionID:          tailcfg.DERPRegionID(1),
	}
	return string(validInfo.Addr())
}

func TestValidateTailcatAddrAndDerpURL(t *testing.T) {
	validAddr := sampleValidTailcatAddr()
	if got, code, msg := validateTailcatAddr(validAddr); code != CodeOK || string(got) != validAddr {
		t.Fatalf("valid addr: expected CodeOK, got code=%d msg=%q", code, msg)
	}
	if _, code, _ := validateTailcatAddr(""); code != CodeInvalidArg {
		t.Fatalf("empty addr: expected CodeInvalidArg, got %d", code)
	}
	if _, code, msg := validateTailcatAddr("tc-not-valid-cbor"); code != CodeInvalidArg {
		t.Fatalf("invalid addr: expected CodeInvalidArg, got %d", code)
	} else if strings.Contains(msg, "tc-not-valid-cbor") {
		t.Fatalf("error message echoed secret address: %q", msg)
	}

	// Legacy address lacking ServerDiscoPublic passes ParseAddr but fails in
	// Client.initLocked; validateTailcatAddr must reject it up front.
	legacyNoDisco := tailcat.ConnInfo{
		ServerPublic: tailcat.NodePublic{NodePublic: key.NewNode().Public()},
		RegionID:     tailcfg.DERPRegionID(1),
	}
	if _, code, _ := validateTailcatAddr(string(legacyNoDisco.Addr())); code != CodeInvalidArg {
		t.Fatalf("legacy addr without disco key: expected CodeInvalidArg, got %d", code)
	}

	// Address lacking both Region and RegionID cannot resolve any DERP relay.
	noRegion := tailcat.ConnInfo{
		ServerPublic:      tailcat.NodePublic{NodePublic: key.NewNode().Public()},
		ServerDiscoPublic: tailcat.DiscoPublic{DiscoPublic: key.NewDisco().Public()},
	}
	if _, code, _ := validateTailcatAddr(string(noRegion.Addr())); code != CodeInvalidArg {
		t.Fatalf("addr without region: expected CodeInvalidArg, got %d", code)
	}

	if got, code, _ := validateTailcatDerpMapURL(""); code != CodeOK || got != "" {
		t.Fatalf("empty DERP URL: expected CodeOK, got %d %q", code, got)
	}
	for _, allowed := range []string{
		"https://derp.example.com/map.json",
		"http://localhost:8080/derpmap.json",
		"http://sub.localhost/derpmap.json",
		"http://127.0.0.1:8080/derpmap.json",
		"http://[::1]:8080/derpmap.json",
		"http://10.0.0.5/derpmap.json",
		"http://172.16.0.9:8443/derpmap.json",
		"http://192.168.1.20/derpmap.json",
		"http://[fd00::1]:8080/derpmap.json",
	} {
		if got, code, msg := validateTailcatDerpMapURL(allowed); code != CodeOK || got != allowed {
			t.Fatalf("allowed DERP URL %q failed: code=%d msg=%q", allowed, code, msg)
		}
	}
	for _, rejected := range []string{
		"http://derp.example.com/map.json",
		"http://1.1.1.1/map.json",
		"http://[2001:4860:4860::8888]/map.json",
		"ftp://derp.example.com/map.json",
		"https://",
		"https://user:pass@derp.example.com/map.json",
		"https://@derp.example.com/map.json",
	} {
		if _, code, _ := validateTailcatDerpMapURL(rejected); code != CodeInvalidArg {
			t.Fatalf("rejected DERP URL %q: expected CodeInvalidArg, got %d", rejected, code)
		}
	}
}

func TestSanitizeTailcatErrRedactsAddress(t *testing.T) {
	secret := "tcSecretTokenValue123456"
	got := sanitizeTailcatErr(errors.New("dial "+secret+": timeout"), secret)
	if strings.Contains(got, secret) {
		t.Fatalf("secret address leaked in error: %q", got)
	}
	if !strings.Contains(got, "<tailcat>") {
		t.Fatalf("expected redaction marker, got %q", got)
	}
}

func TestRegisterStandaloneConnRunsOnClose(t *testing.T) {
	a, b := net.Pipe()
	defer b.Close()

	var cleaned atomic.Int32
	id := registerStandaloneConn(a, func() {
		cleaned.Add(1)
	})
	if id <= 0 {
		t.Fatalf("expected positive conn id, got %d", id)
	}

	// Smoke-test write/read through shared connRead/connWrite path.
	done := make(chan []byte, 1)
	go func() {
		buf := make([]byte, 16)
		n, _ := b.Read(buf)
		done <- buf[:n]
	}()
	written, code := connWrite(id, []byte("ping"), time.Second)
	if code != CodeOK || written != 4 {
		t.Fatalf("connWrite failed: written=%d code=%d", written, code)
	}
	if got := string(<-done); got != "ping" {
		t.Fatalf("peer read %q, want ping", got)
	}

	if code := connClose(id); code != CodeOK {
		t.Fatalf("connClose failed: %d", code)
	}
	if cleaned.Load() != 1 {
		t.Fatalf("expected onClose to run once, got %d", cleaned.Load())
	}
	if code := connClose(id); code != CodeInvalidHandle {
		t.Fatalf("second connClose: expected CodeInvalidHandle, got %d", code)
	}
}

type fakeTailcatClient struct {
	mu           sync.Mutex
	dialErr      error
	dialBudgets  []time.Duration
	dialCount    int
	drainCount   atomic.Int32
	closeCount   atomic.Int32
	closedCh     chan struct{}
	closeOnce    sync.Once
	peerConns    []net.Conn
}

func newFakeTailcatClient() *fakeTailcatClient {
	return &fakeTailcatClient{
		closedCh: make(chan struct{}),
	}
}

func (f *fakeTailcatClient) DialTCPPort(ctx context.Context, _ uint16) (net.Conn, error) {
	f.mu.Lock()
	defer f.mu.Unlock()
	if dl, ok := ctx.Deadline(); ok {
		f.dialBudgets = append(f.dialBudgets, time.Until(dl))
	}
	f.dialCount++
	if f.dialErr != nil {
		return nil, f.dialErr
	}
	a, b := net.Pipe()
	f.peerConns = append(f.peerConns, b)
	return a, nil
}

func (f *fakeTailcatClient) DrainTCP(context.Context) error {
	f.drainCount.Add(1)
	return nil
}

func (f *fakeTailcatClient) Close() error {
	f.closeCount.Add(1)
	f.closeOnce.Do(func() { close(f.closedCh) })
	f.mu.Lock()
	conns := append([]net.Conn(nil), f.peerConns...)
	f.peerConns = nil
	f.mu.Unlock()
	for _, c := range conns {
		_ = c.Close()
	}
	return nil
}

func TestTailcatClientPoolReuseColdStartTimeoutAndIdleEviction(t *testing.T) {
	addr := sampleValidTailcatAddr()
	var created []*fakeTailcatClient
	var mu sync.Mutex

	pool := newTailcatClientPool(
		func(tailcat.Addr, string) tailcatClientIface {
			c := newFakeTailcatClient()
			mu.Lock()
			created = append(created, c)
			mu.Unlock()
			return c
		},
		func() time.Duration { return 60 * time.Millisecond },
	)

	// 1. Cold start lifts a 5s caller timeout to at least tailcatColdStartMinTimeout (15s).
	id1, code, msg := tailcatDialTCPWithPool(pool, addr, "", 22, 5*time.Second)
	if code != CodeOK || id1 <= 0 {
		t.Fatalf("first dial failed: code=%d msg=%q", code, msg)
	}
	// 2. Second dial reuses the warm client and honors the caller's 5s timeout.
	id2, code, msg := tailcatDialTCPWithPool(pool, addr, "", 22, 5*time.Second)
	if code != CodeOK || id2 <= 0 {
		t.Fatalf("second dial failed: code=%d msg=%q", code, msg)
	}

	mu.Lock()
	if len(created) != 1 {
		mu.Unlock()
		t.Fatalf("expected 1 pooled client, got %d", len(created))
	}
	c := created[0]
	mu.Unlock()

	c.mu.Lock()
	budgets := append([]time.Duration(nil), c.dialBudgets...)
	c.mu.Unlock()
	if len(budgets) != 2 {
		t.Fatalf("expected 2 dial budgets, got %d", len(budgets))
	}
	if budgets[0] < 13*time.Second {
		t.Fatalf("cold start budget too short: %v", budgets[0])
	}
	if budgets[1] > 6*time.Second {
		t.Fatalf("warm dial should honor caller timeout (5s), got %v", budgets[1])
	}

	// Closing both connections triggers idle eviction after TTL.
	_ = connClose(id1)
	_ = connClose(id2)
	select {
	case <-c.closedCh:
	case <-time.After(time.Second):
		t.Fatal("pooled client was not evicted after idle TTL")
	}
	if c.drainCount.Load() != 1 || c.closeCount.Load() != 1 {
		t.Fatalf("expected 1 drain + 1 close, got drain=%d close=%d", c.drainCount.Load(), c.closeCount.Load())
	}
}

func TestTailcatClientPoolEvictsFailedClientWithoutInterruptingActive(t *testing.T) {
	addr := sampleValidTailcatAddr()
	var created []*fakeTailcatClient
	var mu sync.Mutex

	pool := newTailcatClientPool(
		func(tailcat.Addr, string) tailcatClientIface {
			c := newFakeTailcatClient()
			mu.Lock()
			created = append(created, c)
			mu.Unlock()
			return c
		},
		func() time.Duration { return time.Minute },
	)

	id1, code, _ := tailcatDialTCPWithPool(pool, addr, "", 22, 5*time.Second)
	if code != CodeOK {
		t.Fatalf("initial dial failed: %d", code)
	}
	mu.Lock()
	first := created[0]
	mu.Unlock()

	// Next dial on the same warm client fails: entry is evicted from pool, but
	// first client stays open while id1 is still active.
	first.mu.Lock()
	first.dialErr = errors.New("tunnel reset")
	first.mu.Unlock()

	if _, failCode, _ := tailcatDialTCPWithPool(pool, addr, "", 22, 5*time.Second); failCode != CodeDialFailed {
		t.Fatalf("expected CodeDialFailed, got %d", failCode)
	}
	if first.closeCount.Load() != 0 {
		t.Fatalf("evicted client closed while active connection still open")
	}

	// Subsequent dial creates a fresh client instead of reusing the evicted one.
	id2, code, _ := tailcatDialTCPWithPool(pool, addr, "", 22, 5*time.Second)
	if code != CodeOK {
		t.Fatalf("fresh dial failed: %d", code)
	}
	mu.Lock()
	nCreated := len(created)
	second := created[1]
	mu.Unlock()
	if nCreated != 2 {
		t.Fatalf("expected 2 clients after eviction, got %d", nCreated)
	}

	// Closing id1 now closes the evicted first client.
	_ = connClose(id1)
	select {
	case <-first.closedCh:
	case <-time.After(time.Second):
		t.Fatal("evicted client was not closed after last active connection closed")
	}

	_ = connClose(id2)
	_ = second.Close()
}

func TestTailcatClientPoolColdStartFailureSkipsDrainTCP(t *testing.T) {
	addr := sampleValidTailcatAddr()
	client := newFakeTailcatClient()
	client.dialErr = errors.New("cold start failed before init")

	pool := newTailcatClientPool(
		func(tailcat.Addr, string) tailcatClientIface { return client },
		func() time.Duration { return time.Minute },
	)

	if _, code, _ := tailcatDialTCPWithPool(pool, addr, "", 22, 5*time.Second); code != CodeDialFailed {
		t.Fatalf("expected CodeDialFailed, got %d", code)
	}
	select {
	case <-client.closedCh:
	case <-time.After(time.Second):
		t.Fatal("failed cold-start client was not closed")
	}
	if client.drainCount.Load() != 0 {
		t.Fatalf("cold-start failure must not call DrainTCP (would panic when lb==nil), got %d", client.drainCount.Load())
	}
	if client.closeCount.Load() != 1 {
		t.Fatalf("expected 1 Close call, got %d", client.closeCount.Load())
	}
}

func TestTailcatDerpMapRedirectValidation(t *testing.T) {
	installTailcatRedirectPolicy()

	// Target server returning a valid minimal DERPMap JSON on loopback.
	validDM := &tailcfg.DERPMap{
		Regions: map[tailcfg.DERPRegionID]*tailcfg.DERPRegion{
			900: {
				RegionID:   900,
				RegionCode: "local",
				RegionName: "Local Test",
				Nodes: []*tailcfg.DERPNode{
					{Name: "900a", RegionID: 900, HostName: "127.0.0.1"},
				},
			},
		},
	}
	targetSrv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		_ = json.NewEncoder(w).Encode(validDM)
	}))
	defer targetSrv.Close()

	// Redirecting from loopback HTTP to another loopback HTTP target is allowed.
	goodRedirect := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		http.Redirect(w, r, targetSrv.URL+"/ok.json", http.StatusFound)
	}))
	defer goodRedirect.Close()

	dm, err := tailcat.FetchDERPMap(context.Background(), tailcat.DERPMapURL(goodRedirect.URL+"/good"))
	if err != nil {
		t.Fatalf("allowed loopback redirect failed: %v", err)
	}
	if dm == nil || dm.Regions[900] == nil {
		t.Fatalf("expected region 900 from redirected DERP map, got %+v", dm)
	}

	// Relative redirect on the same loopback server is also allowed.
	relSrv := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path == "/rel-start" {
			http.Redirect(w, r, "/rel-final", http.StatusFound)
			return
		}
		w.Header().Set("Content-Type", "application/json")
		_ = json.NewEncoder(w).Encode(validDM)
	}))
	defer relSrv.Close()

	relDM, err := tailcat.FetchDERPMap(context.Background(), tailcat.DERPMapURL(relSrv.URL+"/rel-start"))
	if err != nil || relDM == nil || relDM.Regions[900] == nil {
		t.Fatalf("allowed relative loopback redirect failed: dm=%+v err=%v", relDM, err)
	}

	// Redirects to public HTTP, embedded credentials, or non-HTTP schemes must
	// be explicitly rejected by our CheckRedirect hook (not by network/DNS).
	for _, tc := range []struct {
		name   string
		target string
	}{
		{"public-http", "http://public.example.com/derpmap.json"},
		{"public-ipv4-http", "http://1.1.1.1/derpmap.json"},
		{"credentials", "https://user:pass@derp.example.com/derpmap.json"},
		{"empty-userinfo", "https://@derp.example.com/derpmap.json"},
		{"ftp-scheme", "ftp://127.0.0.1/derpmap.json"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			badRedirect := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
				http.Redirect(w, r, tc.target, http.StatusFound)
			}))
			defer badRedirect.Close()

			_, err := tailcat.FetchDERPMap(context.Background(), tailcat.DERPMapURL(badRedirect.URL+"/"+tc.name))
			if err == nil {
				t.Fatalf("expected redirect to %q to be rejected", tc.target)
			}
			if !strings.Contains(err.Error(), "rejected DERP map redirect") {
				t.Fatalf("expected rejection from redirect policy for %q, got: %v", tc.target, err)
			}
		})
	}

	// Empty non-nil URL struct must also be rejected.
	if err := checkTailcatDerpRedirect(&http.Request{URL: &url.URL{}}, nil); err == nil ||
		!strings.Contains(err.Error(), "rejected DERP map redirect") {
		t.Fatalf("expected empty URL struct to be rejected, got: %v", err)
	}

	// Downgrading from https:// to http:// (single-hop or multi-hop http -> https -> http) must be rejected.
	httpOrigin, _ := url.Parse("http://127.0.0.1:8080/start")
	httpsHop, _ := url.Parse("https://derp.example.com/map.json")
	httpLoopback, _ := url.Parse("http://127.0.0.1:8080/map.json")
	if err := checkTailcatDerpRedirect(
		&http.Request{URL: httpLoopback},
		[]*http.Request{{URL: httpsHop}},
	); err == nil || !strings.Contains(err.Error(), "rejected DERP map redirect") {
		t.Fatalf("expected single-hop https -> http redirect downgrade to be rejected, got: %v", err)
	}
	if err := checkTailcatDerpRedirect(
		&http.Request{URL: httpLoopback},
		[]*http.Request{{URL: httpOrigin}, {URL: httpsHop}},
	); err == nil || !strings.Contains(err.Error(), "rejected DERP map redirect") {
		t.Fatalf("expected multi-hop http -> https -> http downgrade to be rejected, got: %v", err)
	}

	// Non-Tailcat requests on http.DefaultClient must not be blocked by the Tailcat redirect policy.
	nonTcReq, _ := http.NewRequest("GET", "http://public.example.com/ok", nil)
	nonTcPrev, _ := http.NewRequest("GET", "https://origin.example.com/start", nil)
	if err := http.DefaultClient.CheckRedirect(nonTcReq, []*http.Request{nonTcPrev}); err != nil {
		t.Fatalf("non-Tailcat redirect should not be blocked, got: %v", err)
	}
}
