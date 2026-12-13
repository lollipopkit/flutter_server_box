// Multi-purpose Alpine E2E helper for Tier 2 routes integration tests (#2146):
//   - derp:         self-hosted TLS DERP relay + /derpmap.json server
//   - proxy:        SOCKS5 (RFC 1929) + HTTP CONNECT (Basic) proxy into private_net
//   - ts-peer:      userspace tsnet peer joining Headscale and forwarding :22 / :3770
//   - tailcat-peer: tailcat server on the self-hosted DERP forwarding :22 to sshd
package main

import (
	"bufio"
	"context"
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/tls"
	"crypto/x509"
	"crypto/x509/pkix"
	"encoding/base64"
	"encoding/binary"
	"encoding/json"
	"fmt"
	"io"
	"log"
	"math/big"
	"net"
	"net/http"
	"os"
	"os/signal"
	"path/filepath"
	"strconv"
	"strings"
	"sync"
	"syscall"
	"time"

	"github.com/tailscale/tailcat"
	"tailscale.com/derp/derpserver"
	"tailscale.com/tailcfg"
	"tailscale.com/tsnet"
	"tailscale.com/types/key"
)

func main() {
	log.SetFlags(log.LstdFlags | log.Lmicroseconds)
	if len(os.Args) < 2 {
		log.Fatalf("usage: routes-e2e-helper <derp|proxy|ts-peer|tailcat-peer|wait-tcp|wait-https>")
	}
	switch os.Args[1] {
	case "derp":
		runDerp()
	case "proxy":
		runProxy()
	case "ts-peer":
		runTsPeer()
	case "tailcat-peer":
		runTailcatPeer()
	case "wait-tcp":
		runWaitTCP(os.Args[2:])
	case "wait-https":
		runWaitHTTPS(os.Args[2:])
	default:
		log.Fatalf("unknown subcommand: %s", os.Args[1])
	}
}

func envOr(k, fallback string) string {
	if v := strings.TrimSpace(os.Getenv(k)); v != "" {
		return v
	}
	return fallback
}

func envOrVerbatim(k, fallback string) string {
	if v, ok := os.LookupEnv(k); ok && v != "" {
		return v
	}
	return fallback
}

func envIntOr(k string, fallback int) int {
	if v := strings.TrimSpace(os.Getenv(k)); v != "" {
		if n, err := strconv.Atoi(v); err == nil {
			return n
		}
	}
	return fallback
}

func generateSelfSignedCert() tls.Certificate {
	priv, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if err != nil {
		log.Fatalf("generate ecdsa key: %v", err)
	}
	tmpl := &x509.Certificate{
		SerialNumber: big.NewInt(1),
		Subject:      pkix.Name{CommonName: "127.0.0.1"},
		NotBefore:    time.Now().Add(-time.Hour),
		NotAfter:     time.Now().Add(30 * 24 * time.Hour),
		KeyUsage:     x509.KeyUsageDigitalSignature | x509.KeyUsageKeyEncipherment,
		ExtKeyUsage:  []x509.ExtKeyUsage{x509.ExtKeyUsageServerAuth},
		IPAddresses:  []net.IP{net.ParseIP("127.0.0.1")},
		DNSNames:     []string{"localhost", "derp"},
	}
	der, err := x509.CreateCertificate(rand.Reader, tmpl, tmpl, &priv.PublicKey, priv)
	if err != nil {
		log.Fatalf("create self-signed cert: %v", err)
	}
	return tls.Certificate{
		Certificate: [][]byte{der},
		PrivateKey:  priv,
	}
}

func writeReadyFile(path, content string) {
	if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
		log.Fatalf("mkdir ready dir for %s: %v", path, err)
	}
	tmp := path + ".tmp"
	if err := os.WriteFile(tmp, []byte(content), 0o644); err != nil {
		log.Fatalf("write temp ready file %s: %v", tmp, err)
	}
	if err := os.Rename(tmp, path); err != nil {
		log.Fatalf("rename ready file %s -> %s: %v", tmp, path, err)
	}
}

func runWaitTCP(args []string) {
	if len(args) < 1 {
		log.Fatalf("usage: routes-e2e-helper wait-tcp <host:port>")
	}
	deadline := time.Now().Add(30 * time.Second)
	for time.Now().Before(deadline) {
		c, err := net.DialTimeout("tcp", args[0], 500*time.Millisecond)
		if err == nil {
			_ = c.Close()
			return
		}
		time.Sleep(100 * time.Millisecond)
	}
	log.Fatalf("timed out waiting for tcp %s", args[0])
}

func runWaitHTTPS(args []string) {
	if len(args) < 1 {
		log.Fatalf("usage: routes-e2e-helper wait-https <url>")
	}
	client := &http.Client{
		Timeout: 2 * time.Second,
		Transport: &http.Transport{
			TLSClientConfig: &tls.Config{InsecureSkipVerify: true},
		},
	}
	deadline := time.Now().Add(45 * time.Second)
	for time.Now().Before(deadline) {
		resp, err := client.Get(args[0])
		if err == nil {
			_, _ = io.Copy(io.Discard, resp.Body)
			_ = resp.Body.Close()
			if resp.StatusCode >= 200 && resp.StatusCode < 300 {
				return
			}
		}
		time.Sleep(150 * time.Millisecond)
	}
	log.Fatalf("timed out waiting for %s", args[0])
}

func runDerp() {
	derpPort := envIntOr("DERP_TLS_PORT", 18443)
	derpPublicPort := envIntOr("DERP_PUBLIC_PORT", derpPort)
	mapPort := envIntOr("DERP_MAP_PORT", 18088)
	regionID := tailcfg.DERPRegionID(envIntOr("DERP_REGION_ID", 900))

	srv := derpserver.New(key.NewNode(), log.Printf)
	defer srv.Close()

	cert := generateSelfSignedCert()
	tlsCfg := &tls.Config{
		Certificates: []tls.Certificate{cert},
	}

	derpHTTP := &http.Server{
		Addr:      fmt.Sprintf("0.0.0.0:%d", derpPort),
		Handler:   derpserver.AddWebSocketSupport(srv, derpserver.Handler(srv)),
		TLSConfig: tlsCfg,
		// Disable HTTP/2 so HTTP/1.1 Upgrade: DERP and WebSocket both work.
		TLSNextProto: make(map[string]func(*http.Server, *tls.Conn, http.Handler)),
	}

	derpMap := tailcfg.DERPMap{
		Regions: map[tailcfg.DERPRegionID]*tailcfg.DERPRegion{
			regionID: {
				RegionID:   regionID,
				RegionCode: "e2e",
				RegionName: "Routes E2E Local DERP",
				Nodes: []*tailcfg.DERPNode{
					{
						Name:             "e2e-derp-1",
						RegionID:         regionID,
						HostName:         "127.0.0.1",
						IPv4:             "127.0.0.1",
						IPv6:             "none",
						DERPPort:         derpPublicPort,
						STUNPort:         -1,
						InsecureForTests: true,
					},
				},
			},
		},
	}
	mapJSON, err := json.Marshal(&derpMap)
	if err != nil {
		log.Fatalf("marshal derp map: %v", err)
	}

	mux := http.NewServeMux()
	mux.HandleFunc("/health", func(w http.ResponseWriter, _ *http.Request) {
		w.WriteHeader(http.StatusOK)
		_, _ = w.Write([]byte("ok\n"))
	})
	mux.HandleFunc("/derpmap.json", func(w http.ResponseWriter, _ *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusOK)
		_, _ = w.Write(mapJSON)
	})
	mapHTTP := &http.Server{
		Addr:    fmt.Sprintf("0.0.0.0:%d", mapPort),
		Handler: mux,
	}

	ln, err := tls.Listen("tcp", derpHTTP.Addr, tlsCfg)
	if err != nil {
		log.Fatalf("listen derp tls %s: %v", derpHTTP.Addr, err)
	}
	go func() {
		log.Printf("DERP TLS listening on %s", derpHTTP.Addr)
		if err := derpHTTP.Serve(ln); err != nil && err != http.ErrServerClosed {
			log.Fatalf("derp serve: %v", err)
		}
	}()
	go func() {
		log.Printf("DERP map HTTP listening on %s", mapHTTP.Addr)
		if err := mapHTTP.ListenAndServe(); err != nil && err != http.ErrServerClosed {
			log.Fatalf("derp map serve: %v", err)
		}
	}()

	waitSignal()
}

func startLocalForward(listenAddr, upstreamAddr string) {
	ln, err := net.Listen("tcp", listenAddr)
	if err != nil {
		log.Fatalf("local forward listen %s -> %s: %v", listenAddr, upstreamAddr, err)
	}
	log.Printf("local forward %s -> %s", listenAddr, upstreamAddr)
	go func() {
		for {
			c, err := ln.Accept()
			if err != nil {
				return
			}
			go func(client net.Conn) {
				upstream, err := net.DialTimeout("tcp", upstreamAddr, 5*time.Second)
				if err != nil {
					_ = client.Close()
					return
				}
				relayBidirectional(client, upstream)
			}(c)
		}
	}()
}

func relayBidirectional(a, b net.Conn) {
	var wg sync.WaitGroup
	wg.Add(2)
	copyOne := func(dst, src net.Conn) {
		defer wg.Done()
		_, _ = io.Copy(dst, src)
		if cw, ok := dst.(interface{ CloseWrite() error }); ok {
			_ = cw.CloseWrite()
		} else {
			_ = dst.Close()
		}
	}
	go copyOne(a, b)
	go copyOne(b, a)
	wg.Wait()
	_ = a.Close()
	_ = b.Close()
}

func runTsPeer() {
	hostname := envOr("TS_HOSTNAME", "ts-peer")
	controlURL := envOr("TS_CONTROL_URL", "http://127.0.0.1:18080")
	authKey := strings.TrimSpace(os.Getenv("TS_AUTHKEY"))
	if authKey == "" {
		if f := strings.TrimSpace(os.Getenv("TS_AUTHKEY_FILE")); f != "" {
			raw, err := os.ReadFile(f)
			if err != nil {
				log.Fatalf("read TS_AUTHKEY_FILE %s: %v", f, err)
			}
			authKey = strings.TrimSpace(string(raw))
		}
	}
	if authKey == "" {
		log.Fatalf("TS_AUTHKEY or TS_AUTHKEY_FILE is required")
	}
	stateDir := envOr("TS_STATE_DIR", "/tmp/tsnet-state")
	readyFile := envOr("READY_FILE", "/state/ts-peer.ip")
	derpUpstream := envOr("DERP_UPSTREAM", "derp:18443")
	headscaleUpstream := envOr("HEADSCALE_UPSTREAM", "headscale:8080")
	derpLocalPort := envIntOr("DERP_TLS_PORT", 18443)
	headscaleLocalPort := envIntOr("HEADSCALE_LOCAL_PORT", 18080)
	monitorPort := envIntOr("MONITOR_PORT", 0)

	startLocalForward(fmt.Sprintf("127.0.0.1:%d", derpLocalPort), derpUpstream)
	startLocalForward(fmt.Sprintf("127.0.0.1:%d", headscaleLocalPort), headscaleUpstream)

	if err := os.MkdirAll(stateDir, 0o700); err != nil {
		log.Fatalf("mkdir stateDir: %v", err)
	}

	s := &tsnet.Server{
		Hostname:   hostname,
		Dir:        stateDir,
		ControlURL: controlURL,
		AuthKey:    authKey,
		Ephemeral:  envOr("TS_EPHEMERAL", "1") != "0",
		Logf:       log.Printf,
	}
	defer s.Close()

	ctx, cancel := context.WithTimeout(context.Background(), 60*time.Second)
	status, err := s.Up(ctx)
	cancel()
	if err != nil {
		log.Fatalf("tsnet Up failed: %v", err)
	}
	var ipv4 string
	for _, ip := range status.TailscaleIPs {
		if ip.Is4() {
			ipv4 = ip.String()
			break
		}
	}
	if ipv4 == "" {
		log.Fatalf("tsnet Up returned no IPv4 address")
	}

	forwardTailnetPort := func(port int) {
		ln, err := s.Listen("tcp", fmt.Sprintf(":%d", port))
		if err != nil {
			log.Fatalf("tsnet listen :%d: %v", port, err)
		}
		log.Printf("ts-peer %s (%s) forwarding tailnet :%d -> 127.0.0.1:%d", hostname, ipv4, port, port)
		go func() {
			for {
				conn, err := ln.Accept()
				if err != nil {
					return
				}
				go func(c net.Conn) {
					dst, err := net.DialTimeout("tcp", fmt.Sprintf("127.0.0.1:%d", port), 5*time.Second)
					if err != nil {
						_ = c.Close()
						return
					}
					relayBidirectional(c, dst)
				}(conn)
			}
		}()
	}

	forwardTailnetPort(22)
	if monitorPort > 0 {
		forwardTailnetPort(monitorPort)
	}

	writeReadyFile(readyFile, ipv4+"\n")
	log.Printf("ts-peer %s ready at %s", hostname, ipv4)
	waitSignal()
}

func runTailcatPeer() {
	derpUpstream := envOr("DERP_UPSTREAM", "derp:18443")
	derpLocalPort := envIntOr("DERP_TLS_PORT", 18443)
	derpMapURL := envOr("DERP_MAP_URL", "http://derp:18088/derpmap.json")
	regionID := tailcfg.DERPRegionID(envIntOr("DERP_REGION_ID", 900))
	readyFile := envOr("READY_FILE", "/state/tailcat.addr")

	startLocalForward(fmt.Sprintf("127.0.0.1:%d", derpLocalPort), derpUpstream)

	s := &tailcat.Server{
		Key:        key.NewNode(),
		RegionID:   regionID,
		DERPMapURL: derpMapURL,
		Logf:       log.Printf,
	}
	s.OnTCP = func(port uint16) func(net.Conn) {
		return func(c net.Conn) {
			dst, err := net.DialTimeout("tcp", fmt.Sprintf("127.0.0.1:%d", port), 5*time.Second)
			if err != nil {
				log.Printf("tailcat forward 127.0.0.1:%d failed: %v", port, err)
				_ = c.Close()
				return
			}
			relayBidirectional(c, dst)
		}
	}
	if err := s.Start(); err != nil {
		log.Fatalf("tailcat Start failed: %v", err)
	}
	defer s.Close()

	ci, err := tailcat.ParseAddr(s.TailcatAddr())
	if err != nil {
		log.Fatalf("parse tailcat server addr: %v", err)
	}
	// Strip inline DERP nodes so clients must resolve RegionID via custom DERPMapURL.
	ci.Region = nil
	ci.RegionID = regionID
	addr := string(ci.Addr())
	writeReadyFile(readyFile, addr+"\n")
	log.Printf("tailcat-peer ready (addr length=%d)", len(addr))
	waitSignal()
}

func runProxy() {
	socksPort := envIntOr("SOCKS5_PORT", 1080)
	httpPort := envIntOr("HTTP_PROXY_PORT", 8081)
	user := envOrVerbatim("PROXY_USER", "e2eproxy")
	pass := envOrVerbatim("PROXY_PASS", "e2eproxypass")

	go serveSocks5(fmt.Sprintf("0.0.0.0:%d", socksPort), user, pass)
	go serveHTTPConnect(fmt.Sprintf("0.0.0.0:%d", httpPort), user, pass)
	waitSignal()
}

func serveSocks5(addr, reqUser, reqPass string) {
	ln, err := net.Listen("tcp", addr)
	if err != nil {
		log.Fatalf("socks5 listen %s: %v", addr, err)
	}
	log.Printf("SOCKS5 proxy listening on %s", addr)
	for {
		c, err := ln.Accept()
		if err != nil {
			return
		}
		go handleSocks5(c, reqUser, reqPass)
	}
}

func handleSocks5(c net.Conn, reqUser, reqPass string) {
	defer c.Close()
	_ = c.SetDeadline(time.Now().Add(10 * time.Second))
	hdr := make([]byte, 2)
	if _, err := io.ReadFull(c, hdr); err != nil || hdr[0] != 0x05 {
		return
	}
	methods := make([]byte, int(hdr[1]))
	if _, err := io.ReadFull(c, methods); err != nil {
		return
	}
	hasUserPass := false
	for _, m := range methods {
		if m == 0x02 {
			hasUserPass = true
		}
	}
	if !hasUserPass {
		_, _ = c.Write([]byte{0x05, 0xFF})
		return
	}
	_, _ = c.Write([]byte{0x05, 0x02})

	authHdr := make([]byte, 2)
	if _, err := io.ReadFull(c, authHdr); err != nil || authHdr[0] != 0x01 {
		return
	}
	uBytes := make([]byte, int(authHdr[1]))
	if _, err := io.ReadFull(c, uBytes); err != nil {
		return
	}
	pLen := make([]byte, 1)
	if _, err := io.ReadFull(c, pLen); err != nil {
		return
	}
	pBytes := make([]byte, int(pLen[0]))
	if _, err := io.ReadFull(c, pBytes); err != nil {
		return
	}
	if string(uBytes) != reqUser || string(pBytes) != reqPass {
		_, _ = c.Write([]byte{0x01, 0x01})
		return
	}
	_, _ = c.Write([]byte{0x01, 0x00})

	req := make([]byte, 4)
	if _, err := io.ReadFull(c, req); err != nil || req[0] != 0x05 || req[1] != 0x01 {
		_, _ = c.Write([]byte{0x05, 0x07, 0x00, 0x01, 0, 0, 0, 0, 0, 0})
		return
	}
	var host string
	switch req[3] {
	case 0x01:
		b := make([]byte, 4)
		if _, err := io.ReadFull(c, b); err != nil {
			return
		}
		host = net.IP(b).String()
	case 0x04:
		b := make([]byte, 16)
		if _, err := io.ReadFull(c, b); err != nil {
			return
		}
		host = net.IP(b).String()
	case 0x03:
		l := make([]byte, 1)
		if _, err := io.ReadFull(c, l); err != nil {
			return
		}
		b := make([]byte, int(l[0]))
		if _, err := io.ReadFull(c, b); err != nil {
			return
		}
		host = string(b)
	default:
		_, _ = c.Write([]byte{0x05, 0x08, 0x00, 0x01, 0, 0, 0, 0, 0, 0})
		return
	}
	portBuf := make([]byte, 2)
	if _, err := io.ReadFull(c, portBuf); err != nil {
		return
	}
	port := binary.BigEndian.Uint16(portBuf)

	upstream, err := net.DialTimeout("tcp", net.JoinHostPort(host, strconv.Itoa(int(port))), 5*time.Second)
	if err != nil {
		_, _ = c.Write([]byte{0x05, 0x05, 0x00, 0x01, 0, 0, 0, 0, 0, 0})
		return
	}
	_, _ = c.Write([]byte{0x05, 0x00, 0x00, 0x01, 127, 0, 0, 1, 0, 0})
	_ = c.SetDeadline(time.Time{})
	relayBidirectional(c, upstream)
}

func serveHTTPConnect(addr, reqUser, reqPass string) {
	ln, err := net.Listen("tcp", addr)
	if err != nil {
		log.Fatalf("http connect listen %s: %v", addr, err)
	}
	expected := "Basic " + base64.StdEncoding.EncodeToString([]byte(reqUser+":"+reqPass))
	log.Printf("HTTP CONNECT proxy listening on %s", addr)
	for {
		c, err := ln.Accept()
		if err != nil {
			return
		}
		go handleHTTPConnect(c, expected)
	}
}

func handleHTTPConnect(c net.Conn, expectedAuth string) {
	defer c.Close()
	_ = c.SetDeadline(time.Now().Add(10 * time.Second))
	br := bufio.NewReader(c)
	reqLine, err := br.ReadString('\n')
	if err != nil {
		return
	}
	parts := strings.Fields(strings.TrimSpace(reqLine))
	if len(parts) < 3 || parts[0] != "CONNECT" {
		_, _ = io.WriteString(c, "HTTP/1.1 405 Method Not Allowed\r\n\r\n")
		return
	}
	var gotAuth string
	for {
		line, err := br.ReadString('\n')
		if err != nil {
			return
		}
		line = strings.TrimSpace(line)
		if line == "" {
			break
		}
		if idx := strings.IndexByte(line, ':'); idx > 0 {
			if strings.EqualFold(strings.TrimSpace(line[:idx]), "Proxy-Authorization") {
				gotAuth = strings.TrimSpace(line[idx+1:])
			}
		}
	}
	if gotAuth != expectedAuth {
		_, _ = io.WriteString(c, "HTTP/1.1 407 Proxy Authentication Required\r\n\r\n")
		return
	}
	upstream, err := net.DialTimeout("tcp", parts[1], 5*time.Second)
	if err != nil {
		_, _ = io.WriteString(c, "HTTP/1.1 502 Bad Gateway\r\n\r\n")
		return
	}
	_, _ = io.WriteString(c, "HTTP/1.1 200 Connection Established\r\n\r\n")
	_ = c.SetDeadline(time.Time{})

	if br.Buffered() > 0 {
		buffered := make([]byte, br.Buffered())
		if n, _ := br.Read(buffered); n > 0 {
			if _, err := upstream.Write(buffered[:n]); err != nil {
				_ = upstream.Close()
				return
			}
		}
	}
	relayBidirectional(c, upstream)
}

func waitSignal() {
	ch := make(chan os.Signal, 1)
	signal.Notify(ch, syscall.SIGINT, syscall.SIGTERM)
	<-ch
}
