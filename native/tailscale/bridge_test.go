// Copyright (c) ServerBox Contributors
// SPDX-License-Identifier: AGPL-3.0-or-later

package main

import (
	"encoding/json"
	"net"
	"testing"
	"time"

	"tailscale.com/ipn"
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
		ControlURL: "https://headscale.example.com",
	}); err != nil {
		t.Fatalf("expected valid headscale config, got %v", err)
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
	n.applyNotify(ipn.Notify{State: &running})
	raw, _ = n.stateJSON()
	snap = NodeStateSnapshot{}
	if err := json.Unmarshal([]byte(raw), &snap); err != nil {
		t.Fatal(err)
	}
	if snap.State != "Running" || snap.AuthURL != "" {
		t.Fatalf("expected Running with cleared AuthURL, got %+v", snap)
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
