// Copyright (c) ServerBox Contributors
// SPDX-License-Identifier: AGPL-3.0-or-later

package main

import (
	"errors"
	"net"
	"strings"
	"sync/atomic"
	"testing"
	"time"

	"github.com/tailscale/tailcat"
	"tailscale.com/tailcfg"
	"tailscale.com/types/key"
)

func TestValidateTailcatAddrAndDerpURL(t *testing.T) {
	validInfo := tailcat.ConnInfo{
		ServerPublic:      tailcat.NodePublic{NodePublic: key.NewNode().Public()},
		ServerDiscoPublic: tailcat.DiscoPublic{DiscoPublic: key.NewDisco().Public()},
		RegionID:          tailcfg.DERPRegionID(1),
	}
	validAddr := string(validInfo.Addr())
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

	if got, code, _ := validateTailcatDerpMapURL(""); code != CodeOK || got != "" {
		t.Fatalf("empty DERP URL: expected CodeOK, got %d %q", code, got)
	}
	if got, code, _ := validateTailcatDerpMapURL("https://derp.example.com/map.json"); code != CodeOK || got != "https://derp.example.com/map.json" {
		t.Fatalf("valid HTTPS DERP URL failed: %d %q", code, got)
	}
	if _, code, _ := validateTailcatDerpMapURL("ftp://derp.example.com/map.json"); code != CodeInvalidArg {
		t.Fatalf("ftp DERP URL: expected CodeInvalidArg, got %d", code)
	}
	if _, code, _ := validateTailcatDerpMapURL("https://"); code != CodeInvalidArg {
		t.Fatalf("hostless DERP URL: expected CodeInvalidArg, got %d", code)
	}
	if _, code, _ := validateTailcatDerpMapURL("https://user:pass@derp.example.com/map.json"); code != CodeInvalidArg {
		t.Fatalf("userinfo DERP URL: expected CodeInvalidArg, got %d", code)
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
