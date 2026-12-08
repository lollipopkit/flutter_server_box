// Copyright (c) ServerBox Contributors
// SPDX-License-Identifier: AGPL-3.0-or-later

package main

import (
	"context"
	"errors"
	"net"
	"net/url"
	"strings"
	"sync"
	"time"

	"github.com/tailscale/tailcat"
	"tailscale.com/types/logger"
)

const tailcatDrainTimeout = 250 * time.Millisecond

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
	if _, err := tailcat.ParseAddr(addr); err != nil {
		return "", CodeInvalidArg, "invalid tailcat address"
	}
	return addr, CodeOK, ""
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
	scheme := strings.ToLower(parsed.Scheme)
	if (scheme != "https" && scheme != "http") || parsed.Host == "" {
		return "", CodeInvalidArg, "DERP map URL must use http:// or https://"
	}
	if parsed.User != nil {
		return "", CodeInvalidArg, "DERP map URL must not include credentials"
	}
	return trimmed, CodeOK, ""
}

func tailcatDialTCP(
	rawAddr string,
	rawDerpMapURL string,
	port int32,
	timeout time.Duration,
) (int32, int32, string) {
	initHostinfo()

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
		timeout = 15 * time.Second
	}

	client := &tailcat.Client{
		Server:     addr,
		DERPMapURL: derpMapURL,
		Logf:       logger.Discard,
	}

	ctx, cancel := context.WithTimeout(context.Background(), timeout)
	defer cancel()

	conn, err := client.DialTCPPort(ctx, uint16(port))
	if err != nil {
		_ = client.Close()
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

	var closeOnce sync.Once
	onClose := func() {
		closeOnce.Do(func() {
			// Run DrainTCP + client.Close off the FFI caller thread so closing
			// a Tailcat socket never stalls the Flutter UI isolate.
			go func() {
				drainCtx, drainCancel := context.WithTimeout(context.Background(), tailcatDrainTimeout)
				_ = client.DrainTCP(drainCtx)
				drainCancel()
				_ = client.Close()
			}()
		})
	}
	id := registerStandaloneConn(conn, onClose)
	return id, CodeOK, ""
}
