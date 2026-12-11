package config

import (
	"os"
	"strconv"
	"strings"
	"time"
)

type PeerAddr struct {
	ID      string
	BaseURL string
}

type NodeConfig struct {
	NodeID           string
	HTTPAddr         string
	Peers            []PeerAddr
	HeartbeatTick    time.Duration
	HeartbeatTimeout time.Duration
	InitialSkewMs    int64
}

func FromEnv() NodeConfig {
	nodeID := envOr("NODE_ID", "node-1")
	httpAddr := envOr("HTTP_ADDR", ":8081")
	peersRaw := envOr("PEERS", "node-1=http://localhost:8081,node-2=http://localhost:8082,node-3=http://localhost:8083,node-4=http://localhost:8084,node-5=http://localhost:8085,node-6=http://localhost:8086")
	tickMs := envIntOr("HEARTBEAT_TICK_MS", 150)
	timeoutMs := envIntOr("HEARTBEAT_TIMEOUT_MS", 500)
	skewMs := envInt64Or("INITIAL_SKEW_MS", 0)

	var peers []PeerAddr
	for _, item := range strings.Split(peersRaw, ",") {
		item = strings.TrimSpace(item)
		if item == "" {
			continue
		}
		parts := strings.SplitN(item, "=", 2)
		if len(parts) == 2 {
			peers = append(peers, PeerAddr{
				ID:      strings.TrimSpace(parts[0]),
				BaseURL: strings.TrimRight(strings.TrimSpace(parts[1]), "/"),
			})
		}
	}

	return NodeConfig{
		NodeID:           nodeID,
		HTTPAddr:         httpAddr,
		Peers:            peers,
		HeartbeatTick:    time.Duration(tickMs) * time.Millisecond,
		HeartbeatTimeout: time.Duration(timeoutMs) * time.Millisecond,
		InitialSkewMs:    skewMs,
	}
}

func envOr(k, def string) string {
	if v := os.Getenv(k); v != "" {
		return v
	}
	return def
}

func envIntOr(k string, def int) int {
	if v := os.Getenv(k); v != "" {
		if n, err := strconv.Atoi(v); err == nil {
			return n
		}
	}
	return def
}

func envInt64Or(k string, def int64) int64 {
	if v := os.Getenv(k); v != "" {
		if n, err := strconv.ParseInt(v, 10, 64); err == nil {
			return n
		}
	}
	return def
}