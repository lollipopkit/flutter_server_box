// Copyright (c) ServerBox Contributors
// SPDX-License-Identifier: AGPL-3.0-or-later

package main

import (
	"context"
	"encoding/json"
	"errors"
	"io"
	"net"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"sync/atomic"
	"testing"
	"time"

	"tailscale.com/ipn"
	"tailscale.com/net/netmon"
	"tailscale.com/net/netns"
	"tailscale.com/types/logger"
)

func TestValidateNodeConfig(t *testing.T) {
	if err := validateNodeConfig(NodeConfig{}); err == nil {
		t.Fatal("expected empty config to fail validation")
	}
	if err := validateNodeConfig(NodeConfig{AccountID: "acc1"}); err == nil {
		t.Fatal("expected missing state dir to fail validation")
	}
	if err := validateNodeConfig(NodeConfig{
		AccountID:  "acc1",
		StateDir:   t.TempDir(),
		ControlURL: "ftp://bad.example.com",
	}); err == nil {
		t.Fatal("expected non-http(s) control url to fail validation")
	}
	if err := validateNodeConfig(NodeConfig{
		AccountID:  "acc1",
		StateDir:   t.TempDir(),
		ControlURL: "https://user:pass@headscale.example.com",
	}); err == nil {
		t.Fatal("expected control url with userInfo to fail validation")
	}
	if err := validateNodeConfig(NodeConfig{
		AccountID:  "acc1",
		StateDir:   t.TempDir(),
		ControlURL: "https://headscale.example.com",
	}); err != nil {
		t.Fatalf("expected valid headscale config, got %v", err)
	}
}

func TestIsSafeAuthURL(t *testing.T) {
	if !isSafeAuthURL("https://login.tailscale.com/a/abc", "") {
		t.Fatal("expected https auth url to be accepted")
	}
	if isSafeAuthURL("http://login.tailscale.com/a/abc", "") {
		t.Fatal("expected http auth url to be rejected when control url is default")
	}
	if isSafeAuthURL("http://headscale.local/register", "https://headscale.local") {
		t.Fatal("expected http auth url to be rejected when control url is https")
	}
	if !isSafeAuthURL("http://headscale.local:8080/register", "http://headscale.local:8080") {
		t.Fatal("expected http auth url to be accepted when control url is http")
	}
	for _, bad := range []string{
		"",
		"file:///etc/passwd",
		"smb://evil.example/share",
		"ssh://evil.example",
		"javascript:alert(1)",
		"https://user:pass@login.tailscale.com/a/abc",
		"https:///no-host",
	} {
		if isSafeAuthURL(bad, "http://headscale.local:8080") {
			t.Fatalf("expected %q to be rejected", bad)
		}
	}
}

func TestApplyNotifyIgnoresUnsafeAuthURL(t *testing.T) {
	h, code, _ := openNode(NodeConfig{
		AccountID: "  acct-unsafe-url  ",
		StateDir:  t.TempDir(),
	})
	if code != CodeOK {
		t.Fatalf("openNode failed: %d", code)
	}
	defer closeNode(h)

	// Trimmed lookup matches openNode.
	if got := lookupNode("acct-unsafe-url"); got != h {
		t.Fatalf("expected trimmed lookupNode %d, got %d", h, got)
	}

	n := getNode(h)
	badURL := "file:///etc/passwd"
	n.applyNotify(ipn.Notify{BrowseToURL: &badURL})
	raw, _ := n.stateJSON()
	var snap NodeStateSnapshot
	if err := json.Unmarshal([]byte(raw), &snap); err != nil {
		t.Fatal(err)
	}
	if snap.AuthURL != "" {
		t.Fatalf("expected unsafe authUrl to be ignored, got %q", snap.AuthURL)
	}
}

func TestOpenLookupAndCloseLifecycle(t *testing.T) {
	dir := t.TempDir()
	h1, code, msg := openNode(NodeConfig{
		AccountID: "acct-life-1",
		StateDir:  dir,
		Hostname:  "test-node",
	})
	if code != CodeOK || h1 <= 0 {
		t.Fatalf("openNode failed: code=%d msg=%s", code, msg)
	}
	defer closeNode(h1)

	if got := lookupNode("acct-life-1"); got != h1 {
		t.Fatalf("lookupNode got %d, want %d", got, h1)
	}

	// Opening the same account id returns the existing handle idempotently.
	h2, code, _ := openNode(NodeConfig{
		AccountID: "acct-life-1",
		StateDir:  dir,
	})
	if code != CodeOK || h2 != h1 {
		t.Fatalf("expected idempotent handle %d, got %d (code=%d)", h1, h2, code)
	}

	raw, code := getNode(h1).stateJSON()
	if code != CodeOK {
		t.Fatalf("stateJSON failed: code=%d", code)
	}
	var snap NodeStateSnapshot
	if err := json.Unmarshal([]byte(raw), &snap); err != nil {
		t.Fatalf("invalid state json: %v", err)
	}
	if snap.State != "NoState" {
		t.Fatalf("expected NoState before start, got %q", snap.State)
	}

	if code := closeNode(h1); code != CodeOK {
		t.Fatalf("closeNode failed: code=%d", code)
	}
	if got := lookupNode("acct-life-1"); got != 0 {
		t.Fatalf("expected lookupNode 0 after close, got %d", got)
	}
	if code := closeNode(h1); code != CodeInvalidHandle {
		t.Fatalf("expected CodeInvalidHandle on double close, got %d", code)
	}
}

func TestApplyNotifyTransitionsAndClearsAuthURL(t *testing.T) {
	h, code, _ := openNode(NodeConfig{
		AccountID: "acct-notify-1",
		StateDir:  t.TempDir(),
	})
	if code != CodeOK {
		t.Fatalf("openNode failed: %d", code)
	}
	defer closeNode(h)

	n := getNode(h)
	needsLogin := ipn.NeedsLogin
	authURL := "https://login.tailscale.com/a/example"
	n.applyNotify(ipn.Notify{
		State:       &needsLogin,
		BrowseToURL: &authURL,
	})

	raw, _ := n.stateJSON()
	var snap NodeStateSnapshot
	if err := json.Unmarshal([]byte(raw), &snap); err != nil {
		t.Fatal(err)
	}
	if snap.State != "NeedsLogin" || snap.AuthURL != authURL {
		t.Fatalf("unexpected snapshot: %+v", snap)
	}

	running := ipn.Running
	errMsg := "stale error"
	n.applyNotify(ipn.Notify{ErrMessage: &errMsg})
	n.applyNotify(ipn.Notify{State: &running})
	raw, _ = n.stateJSON()
	snap = NodeStateSnapshot{}
	if err := json.Unmarshal([]byte(raw), &snap); err != nil {
		t.Fatal(err)
	}
	if snap.State != "Running" || snap.AuthURL != "" || snap.LastError != "" {
		t.Fatalf("expected Running with cleared AuthURL and LastError, got %+v", snap)
	}
}

func TestWaitUpAllowsTransientNeedsLoginWithAuthKey(t *testing.T) {
	n := &managedNode{
		cfg:     NodeConfig{AuthKey: "test-key"},
		started: true,
		state:   NodeStateSnapshot{State: "NeedsLogin"},
		notify:  make(chan struct{}),
	}

	if code := n.waitUp(20 * time.Millisecond); code != CodeTimeout {
		t.Fatalf("waitUp returned %d while auth-key enrollment was pending", code)
	}

	url := "https://login.tailscale.com/a/example"
	n.applyNotify(ipn.Notify{BrowseToURL: &url})
	if code := n.waitUp(time.Second); code != CodeAuthRequired {
		t.Fatalf("waitUp returned %d for an interactive sign-in", code)
	}

	running := ipn.Running
	n.applyNotify(ipn.Notify{State: &running})
	if code := n.waitUp(time.Second); code != CodeOK {
		t.Fatalf("waitUp returned %d after enrollment", code)
	}

	n2 := &managedNode{
		cfg:     NodeConfig{AuthKey: "bad-key"},
		started: true,
		state:   NodeStateSnapshot{State: "NeedsLogin", LastError: "invalid auth key"},
		notify:  make(chan struct{}),
	}
	if code := n2.waitUp(time.Second); code != CodeAuthFailed {
		t.Fatalf("waitUp returned %d for NeedsLogin with auth error, want CodeAuthFailed", code)
	}
}

func TestConnReadWriteTimeoutEOFAndNodeCloseCascade(t *testing.T) {
	h, code, _ := openNode(NodeConfig{
		AccountID: "acct-conn-1",
		StateDir:  t.TempDir(),
	})
	if code != CodeOK {
		t.Fatalf("openNode failed: %d", code)
	}

	clientSide, peerSide := net.Pipe()
	defer peerSide.Close()

	connID := registerConn(getNode(h), clientSide)
	if connID <= 0 {
		t.Fatal("registerConn returned 0")
	}

	// Read with short timeout when peer sends nothing -> CodeTimeout.
	buf := make([]byte, 32)
	if readN, rCode := connRead(connID, buf, 20*time.Millisecond); rCode != CodeTimeout || readN != 0 {
		t.Fatalf("expected timeout, got n=%d code=%d", readN, rCode)
	}

	// Write from client -> read on peer.
	errCh := make(chan error, 1)
	go func() {
		in := make([]byte, 5)
		_, err := peerSide.Read(in)
		if err != nil {
			errCh <- err
			return
		}
		_, err = peerSide.Write([]byte("world"))
		errCh <- err
	}()

	written, wCode := connWrite(connID, []byte("hello"), time.Second)
	if wCode != CodeOK || written != 5 {
		t.Fatalf("connWrite got n=%d code=%d", written, wCode)
	}
	readN, rCode := connRead(connID, buf, time.Second)
	if rCode != CodeOK || string(buf[:readN]) != "world" {
		t.Fatalf("connRead got %q code=%d", string(buf[:readN]), rCode)
	}
	if err := <-errCh; err != nil {
		t.Fatalf("peer error: %v", err)
	}

	// Peer closes -> CodeEOF.
	_ = peerSide.Close()
	if _, eofCode := connRead(connID, buf, time.Second); eofCode != CodeEOF {
		t.Fatalf("expected CodeEOF after peer close, got %d", eofCode)
	}

	// Node close cascades and removes the connection handle.
	if cCode := closeNode(h); cCode != CodeOK {
		t.Fatalf("closeNode failed: %d", cCode)
	}
	if cCode := connClose(connID); cCode != CodeInvalidHandle {
		t.Fatalf("expected conn already removed on node close, got %d", cCode)
	}
}

func TestInitHostinfoDisablesNetns(t *testing.T) {
	initHostinfo()
	if lc := netns.Listener(logger.Discard, netmon.NewStatic()); lc.Control != nil {
		t.Fatalf("expected netns to be disabled in userspace mode, got non-nil Control hook")
	}
}

func TestConnCloseWriteHalfClose(t *testing.T) {
	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	defer ln.Close()

	peerErrCh := make(chan error, 1)
	go func() {
		srvConn, err := ln.Accept()
		if err != nil {
			peerErrCh <- err
			return
		}
		defer srvConn.Close()
		req, err := io.ReadAll(srvConn)
		if err != nil {
			peerErrCh <- err
			return
		}
		if string(req) != "hello" {
			peerErrCh <- net.InvalidAddrError("unexpected payload: " + string(req))
			return
		}
		_, err = srvConn.Write([]byte("reply"))
		peerErrCh <- err
	}()

	h, code, _ := openNode(NodeConfig{
		AccountID: "acct-halfclose-1",
		StateDir:  t.TempDir(),
	})
	if code != CodeOK {
		t.Fatalf("openNode failed: %d", code)
	}
	defer closeNode(h)

	clientConn, err := net.Dial("tcp", ln.Addr().String())
	if err != nil {
		t.Fatal(err)
	}
	connID := registerConn(getNode(h), clientConn)
	if connID <= 0 {
		t.Fatal("registerConn returned 0")
	}

	if written, wCode := connWrite(connID, []byte("hello"), time.Second); wCode != CodeOK || written != 5 {
		t.Fatalf("connWrite got n=%d code=%d", written, wCode)
	}
	if cwCode := connCloseWrite(connID); cwCode != CodeOK {
		t.Fatalf("connCloseWrite failed: %d", cwCode)
	}

	var received []byte
	buf := make([]byte, 32)
	deadline := time.Now().Add(time.Second)
	for len(received) < len("reply") {
		remaining := time.Until(deadline)
		if remaining <= 0 {
			t.Fatalf("timed out waiting for full reply, got %q", string(received))
		}
		readN, rCode := connRead(connID, buf, remaining)
		if rCode != CodeOK {
			t.Fatalf("expected reply after half-close, got %q code=%d", string(received), rCode)
		}
		received = append(received, buf[:readN]...)
	}
	if string(received) != "reply" {
		t.Fatalf("expected reply after half-close, got %q", string(received))
	}
	if err := <-peerErrCh; err != nil {
		t.Fatalf("peer error: %v", err)
	}
	if cCode := connClose(connID); cCode != CodeOK {
		t.Fatalf("connClose failed: %d", cCode)
	}
}

func TestConcurrentRegisterConnAndCloseNode(t *testing.T) {
	for iter := range 50 {
		h, code, _ := openNode(NodeConfig{
			AccountID: "acct-race-" + string(rune('a'+iter%26)),
			StateDir:  t.TempDir(),
		})
		if code != CodeOK {
			t.Fatalf("openNode failed: %d", code)
		}
		node := getNode(h)

		var wg sync.WaitGroup
		wg.Add(2)
		go func() {
			defer wg.Done()
			for range 20 {
				a, b := net.Pipe()
				if id := registerConn(node, a); id == 0 {
					_ = a.Close()
				}
				_ = b.Close()
			}
		}()
		go func() {
			defer wg.Done()
			closeNode(h)
		}()
		wg.Wait()
	}

	connMu.Lock()
	remaining := len(connsByID)
	connMu.Unlock()
	if remaining != 0 {
		t.Fatalf("expected 0 leaked conns in connsByID, got %d", remaining)
	}
}

func TestCloseNodeCancelsNodeContext(t *testing.T) {
	h, code, _ := openNode(NodeConfig{
		AccountID: "acct-ctx-cancel",
		StateDir:  t.TempDir(),
	})
	if code != CodeOK {
		t.Fatalf("openNode failed: %d", code)
	}
	node := getNode(h)
	if node.nodeCtx.Err() != nil {
		t.Fatalf("expected active nodeCtx before close, got %v", node.nodeCtx.Err())
	}
	if c := closeNode(h); c != CodeOK {
		t.Fatalf("closeNode failed: %d", c)
	}
	if node.nodeCtx.Err() == nil {
		t.Fatal("expected nodeCtx to be cancelled after closeNode")
	}
}

type fakeIPNWatcher struct {
	events []ipn.Notify
	err    error
	idx    int
	closed bool
}

func (f *fakeIPNWatcher) Next() (ipn.Notify, error) {
	if f.idx < len(f.events) {
		ev := f.events[f.idx]
		f.idx++
		return ev, nil
	}
	return ipn.Notify{}, f.err
}

func (f *fakeIPNWatcher) Close() error {
	f.closed = true
	return nil
}

func TestWatchLoopRetriesAndRecovers(t *testing.T) {
	origInit, origMax, origLimit := watchRetryInitialBackoff, watchRetryMaxBackoff, watchMaxConsecutiveFailures
	watchRetryInitialBackoff = time.Millisecond
	watchRetryMaxBackoff = 5 * time.Millisecond
	watchMaxConsecutiveFailures = 4
	t.Cleanup(func() {
		watchRetryInitialBackoff = origInit
		watchRetryMaxBackoff = origMax
		watchMaxConsecutiveFailures = origLimit
	})

	h, code, _ := openNode(NodeConfig{
		AccountID: "acct-watch-recover",
		StateDir:  t.TempDir(),
	})
	if code != CodeOK {
		t.Fatalf("openNode failed: %d", code)
	}
	defer closeNode(h)
	node := getNode(h)
	node.mu.Lock()
	node.started = true
	node.mu.Unlock()

	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()

	running := ipn.Running
	var attempts atomic.Int32
	done := make(chan struct{})
	go func() {
		defer close(done)
		node.watchLoop(ctx, func(ctx context.Context) (ipnBusWatcher, error) {
			n := attempts.Add(1)
			switch n {
			case 1, 2:
				return nil, errors.New("transient open failure")
			case 3:
				return &fakeIPNWatcher{
					events: []ipn.Notify{{State: &running}},
					err:    errors.New("transient next failure"),
				}, nil
			default:
				cancel()
				return &fakeIPNWatcher{
					events: []ipn.Notify{{State: &running}},
					err:    context.Canceled,
				}, nil
			}
		}, node.applyNotify)
	}()

	if waitCode := node.waitUp(2 * time.Second); waitCode != CodeOK {
		t.Fatalf("expected waitUp CodeOK after watcher recovery, got %d", waitCode)
	}
	<-done
	if attempts.Load() < 4 {
		t.Fatalf("expected watcher to retry after both open and Next failures, got %d attempts", attempts.Load())
	}
	node.mu.Lock()
	failed := node.watchFailed
	node.mu.Unlock()
	if failed {
		t.Fatal("expected watchFailed=false after recovery and clean cancel")
	}
}

func TestWatchLoopTerminalFailureMarksWatchFailed(t *testing.T) {
	origInit, origMax, origLimit := watchRetryInitialBackoff, watchRetryMaxBackoff, watchMaxConsecutiveFailures
	watchRetryInitialBackoff = time.Millisecond
	watchRetryMaxBackoff = 2 * time.Millisecond
	watchMaxConsecutiveFailures = 3
	t.Cleanup(func() {
		watchRetryInitialBackoff = origInit
		watchRetryMaxBackoff = origMax
		watchMaxConsecutiveFailures = origLimit
	})

	h, code, _ := openNode(NodeConfig{
		AccountID: "acct-watch-terminal",
		StateDir:  t.TempDir(),
	})
	if code != CodeOK {
		t.Fatalf("openNode failed: %d", code)
	}
	defer closeNode(h)
	node := getNode(h)
	node.mu.Lock()
	node.started = true
	node.state.State = "Starting"
	node.mu.Unlock()

	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()

	waitCh := make(chan int32, 1)
	go func() {
		waitCh <- node.waitUp(2 * time.Second)
	}()

	node.watchLoop(ctx, func(ctx context.Context) (ipnBusWatcher, error) {
		return nil, errors.New("broken localapi")
	}, node.applyNotify)

	if waitCode := <-waitCh; waitCode != CodeInternal {
		t.Fatalf("expected waitUp CodeInternal after terminal watch failure, got %d", waitCode)
	}
	if startCode := node.start(); startCode != CodeInternal {
		t.Fatalf("expected start() CodeInternal when watchFailed, got %d", startCode)
	}
	if _, stCode := node.statusJSON(time.Second); stCode != CodeInternal {
		t.Fatalf("expected statusJSON CodeInternal when watchFailed, got %d", stCode)
	}
}

func TestWatchLoopStopsImmediatelyOnContextCancel(t *testing.T) {
	h, code, _ := openNode(NodeConfig{
		AccountID: "acct-watch-cancel",
		StateDir:  t.TempDir(),
	})
	if code != CodeOK {
		t.Fatalf("openNode failed: %d", code)
	}
	defer closeNode(h)
	node := getNode(h)

	ctx, cancel := context.WithCancel(context.Background())
	cancel()

	var attempts atomic.Int32
	node.watchLoop(ctx, func(ctx context.Context) (ipnBusWatcher, error) {
		attempts.Add(1)
		return nil, context.Canceled
	}, node.applyNotify)

	if attempts.Load() != 0 {
		t.Fatalf("expected 0 open attempts on already-cancelled context, got %d", attempts.Load())
	}
	node.mu.Lock()
	failed := node.watchFailed
	node.mu.Unlock()
	if failed {
		t.Fatal("expected watchFailed=false when stopped by context cancellation")
	}
}

func TestStartWritesControlMarkerBeforeStart(t *testing.T) {
	dir := filepath.Join(t.TempDir(), "state")
	h, code, _ := openNode(NodeConfig{
		AccountID:  "acct-marker",
		StateDir:   dir,
		ControlURL: "https://headscale.example.com",
	})
	if code != CodeOK {
		t.Fatalf("openNode failed: %d", code)
	}
	defer closeNode(h)
	// Unwritable marker: start must fail before tsnet persists any state.
	if err := os.MkdirAll(filepath.Join(dir, controlMarker), 0o700); err != nil {
		t.Fatal(err)
	}
	if code := getNode(h).start(); code != CodeIO {
		t.Fatalf("start with unwritable marker = %d, want CodeIO", code)
	}
	if _, err := os.Stat(filepath.Join(dir, "tailscaled.state")); !os.IsNotExist(err) {
		t.Fatalf("state persisted without a control marker: %v", err)
	}
}

func TestOpenNodeDefaultsControlURLIgnoringEnv(t *testing.T) {
	t.Setenv("TS_CONTROL_URL", "https://rogue.example.com")
	h, code, _ := openNode(NodeConfig{
		AccountID: "acct-default-ctrl",
		StateDir:  t.TempDir(),
	})
	if code != CodeOK {
		t.Fatalf("openNode failed: %d", code)
	}
	defer closeNode(h)
	node := getNode(h)
	if node.srv.ControlURL != ipn.DefaultControlURL {
		t.Fatalf("expected srv.ControlURL=%q, got %q", ipn.DefaultControlURL, node.srv.ControlURL)
	}
	if node.cfg.ControlURL != "" {
		t.Fatalf("expected marker cfg.ControlURL empty, got %q", node.cfg.ControlURL)
	}
}

func TestLogoutOnUnstartedNodeReturnsNotStarted(t *testing.T) {
	h, code, _ := openNode(NodeConfig{
		AccountID: "acct-unstarted-logout",
		StateDir:  t.TempDir(),
	})
	if code != CodeOK {
		t.Fatalf("openNode failed: %d", code)
	}
	node := getNode(h)
	if lCode := node.logout(time.Second); lCode != CodeNotStarted {
		t.Fatalf("logout on unstarted node = %d, want CodeNotStarted (%d)", lCode, CodeNotStarted)
	}
	if getNode(h) != nil {
		t.Fatal("expected unstarted handle to be closed on logout")
	}
}

func TestWatchLoopDiesAfterInitialSnapshotReachesFailureLimit(t *testing.T) {
	origInit, origMax, origLimit, origStable :=
		watchRetryInitialBackoff, watchRetryMaxBackoff, watchMaxConsecutiveFailures, watchStableWindow
	watchRetryInitialBackoff = time.Millisecond
	watchRetryMaxBackoff = 2 * time.Millisecond
	watchMaxConsecutiveFailures = 3
	watchStableWindow = time.Hour
	t.Cleanup(func() {
		watchRetryInitialBackoff = origInit
		watchRetryMaxBackoff = origMax
		watchMaxConsecutiveFailures = origLimit
		watchStableWindow = origStable
	})

	h, code, _ := openNode(NodeConfig{
		AccountID: "acct-watch-initial-die",
		StateDir:  t.TempDir(),
	})
	if code != CodeOK {
		t.Fatalf("openNode failed: %d", code)
	}
	defer closeNode(h)
	node := getNode(h)
	node.mu.Lock()
	node.started = true
	node.mu.Unlock()

	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	starting := ipn.Starting
	node.watchLoop(ctx, func(ctx context.Context) (ipnBusWatcher, error) {
		return &fakeIPNWatcher{
			events: []ipn.Notify{{State: &starting}},
			err:    errors.New("eof after initial snapshot"),
		}, nil
	}, node.applyNotify)

	node.mu.Lock()
	failed := node.watchFailed
	node.mu.Unlock()
	if !failed {
		t.Fatal("expected watchFailed=true when stream dies immediately after initial snapshot")
	}
}

func TestSetAccountDeletedBlocksOpenNode(t *testing.T) {
	const id = "acct-deleted-block"
	setAccountDeleted(id, true)
	t.Cleanup(func() { setAccountDeleted(id, false) })

	if _, code, _ := openNode(NodeConfig{
		AccountID: id,
		StateDir:  t.TempDir(),
	}); code != CodeInvalidHandle {
		t.Fatalf("expected CodeInvalidHandle for deleted account, got %d", code)
	}

	setAccountDeleted(id, false)
	h, code, _ := openNode(NodeConfig{
		AccountID: id,
		StateDir:  t.TempDir(),
	})
	if code != CodeOK {
		t.Fatalf("expected openNode to succeed after clearing deleted flag, got %d", code)
	}
	closeNode(h)
}

type delayedErrWatcher struct {
	sent  bool
	delay time.Duration
	err   error
}

func (d *delayedErrWatcher) Next() (ipn.Notify, error) {
	if !d.sent {
		d.sent = true
		running := ipn.Running
		return ipn.Notify{State: &running}, nil
	}
	time.Sleep(d.delay)
	return ipn.Notify{}, d.err
}

func (d *delayedErrWatcher) Close() error { return nil }

func TestWatchLoopStableQuietStreamResetsFailureCount(t *testing.T) {
	origInit, origMax, origLimit, origStable :=
		watchRetryInitialBackoff, watchRetryMaxBackoff, watchMaxConsecutiveFailures, watchStableWindow
	watchRetryInitialBackoff = time.Millisecond
	watchRetryMaxBackoff = 2 * time.Millisecond
	watchMaxConsecutiveFailures = 2
	watchStableWindow = 10 * time.Millisecond
	t.Cleanup(func() {
		watchRetryInitialBackoff = origInit
		watchRetryMaxBackoff = origMax
		watchMaxConsecutiveFailures = origLimit
		watchStableWindow = origStable
	})

	h, code, _ := openNode(NodeConfig{
		AccountID: "acct-watch-quiet-stable",
		StateDir:  t.TempDir(),
	})
	if code != CodeOK {
		t.Fatalf("openNode failed: %d", code)
	}
	defer closeNode(h)
	node := getNode(h)

	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()

	var opens atomic.Int32
	node.watchLoop(ctx, func(ctx context.Context) (ipnBusWatcher, error) {
		n := opens.Add(1)
		if n >= 4 {
			cancel()
			return nil, context.Canceled
		}
		return &delayedErrWatcher{
			delay: 15 * time.Millisecond,
			err:   errors.New("idle stream reset"),
		}, nil
	}, node.applyNotify)

	if opens.Load() < 4 {
		t.Fatalf("expected >=4 opens after quiet stable resets, got %d", opens.Load())
	}
	node.mu.Lock()
	failed := node.watchFailed
	node.mu.Unlock()
	if failed {
		t.Fatal("expected watchFailed=false when each quiet stream lasted >= watchStableWindow")
	}
}

type zeroEventDelayedErrWatcher struct {
	delay time.Duration
	err   error
}

func (z *zeroEventDelayedErrWatcher) Next() (ipn.Notify, error) {
	time.Sleep(z.delay)
	return ipn.Notify{}, z.err
}

func (z *zeroEventDelayedErrWatcher) Close() error { return nil }

func TestWatchLoopZeroEventDelayedErrStillFails(t *testing.T) {
	origInit, origMax, origLimit, origStable :=
		watchRetryInitialBackoff, watchRetryMaxBackoff, watchMaxConsecutiveFailures, watchStableWindow
	watchRetryInitialBackoff = time.Millisecond
	watchRetryMaxBackoff = 2 * time.Millisecond
	watchMaxConsecutiveFailures = 2
	watchStableWindow = 10 * time.Millisecond
	t.Cleanup(func() {
		watchRetryInitialBackoff = origInit
		watchRetryMaxBackoff = origMax
		watchMaxConsecutiveFailures = origLimit
		watchStableWindow = origStable
	})

	h, code, _ := openNode(NodeConfig{
		AccountID: "acct-watch-zero-event-delay",
		StateDir:  t.TempDir(),
	})
	if code != CodeOK {
		t.Fatalf("openNode failed: %d", code)
	}
	defer closeNode(h)
	node := getNode(h)

	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()

	var opens atomic.Int32
	node.watchLoop(ctx, func(ctx context.Context) (ipnBusWatcher, error) {
		opens.Add(1)
		return &zeroEventDelayedErrWatcher{
			delay: 15 * time.Millisecond,
			err:   errors.New("hung before initial notify"),
		}, nil
	}, node.applyNotify)

	if opens.Load() != 2 {
		t.Fatalf("expected exactly 2 opens before giving up, got %d", opens.Load())
	}
	node.mu.Lock()
	failed := node.watchFailed
	node.mu.Unlock()
	if !failed {
		t.Fatal("expected watchFailed=true when stream fails without delivering any notification")
	}
}

func TestStartInteractiveRejectsAmbientAuthKeyEnv(t *testing.T) {
	allAuthEnvVars := []string{
		"TS_AUTHKEY",
		"TS_AUTH_KEY",
		"TS_CLIENT_SECRET",
		"TS_CLIENT_ID",
		"TS_ID_TOKEN",
		"TS_AUDIENCE",
	}
	clearAll := func(t *testing.T) {
		t.Helper()
		for _, k := range allAuthEnvVars {
			t.Setenv(k, "")
		}
	}

	activeSet := make(map[string]bool, len(ambientAuthEnvVars))
	for _, envName := range ambientAuthEnvVars {
		activeSet[envName] = true
		t.Run("rejects/"+envName, func(t *testing.T) {
			clearAll(t)
			t.Setenv(envName, "ambient-secret")
			dir := t.TempDir()
			// Even with an existing tailscaled.state file (e.g. incomplete
			// login or expired key), interactive nodes must not inherit env
			// credentials.
			if err := os.WriteFile(filepath.Join(dir, "tailscaled.state"), []byte(`{}`), 0o600); err != nil {
				t.Fatalf("seed state: %v", err)
			}
			h, code, _ := openNode(NodeConfig{
				AccountID:  "acct-interactive-ambient-" + envName,
				StateDir:   dir,
				ControlURL: "https://hs.example.com",
			})
			if code != CodeOK {
				t.Fatalf("openNode failed: %d", code)
			}
			defer closeNode(h)

			node := getNode(h)
			if startCode := node.start(); startCode != CodeInvalidArg {
				t.Fatalf("expected CodeInvalidArg (%d) when %s is set, got %d", CodeInvalidArg, envName, startCode)
			}
			if !strings.Contains(node.lastError(), envName) {
				t.Fatalf("expected error mentioning %s, got %q", envName, node.lastError())
			}
		})
	}

	for _, envName := range allAuthEnvVars {
		if activeSet[envName] {
			continue
		}
		t.Run("ignores/"+envName, func(t *testing.T) {
			clearAll(t)
			t.Setenv(envName, "unrelated-federation-value")
			if got := ambientAuthEnvVar(); got != "" {
				t.Fatalf("expected %s to be ignored in this build, got %q", envName, got)
			}
		})
	}
}
