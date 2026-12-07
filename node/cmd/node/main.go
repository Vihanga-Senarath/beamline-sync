package main

import (
	"log"
	"net/http"
	"time"

	"github.com/beamline-sync/node/internal/config"
	"github.com/beamline-sync/node/internal/observer"
)

type realClock struct{}

func (realClock) NowMs() int64 { return time.Now().UnixMilli() }

func main() {
	cfg := config.FromEnv()
	clusterNode := observer.NewClusterNode(cfg, realClock{})

	stop := make(chan struct{})
	defer close(stop)
	go clusterNode.RunLoop(stop)

	log.Printf("[beamline-sync] starting %s on %s", cfg.NodeID, cfg.HTTPAddr)
	if err := http.ListenAndServe(cfg.HTTPAddr, clusterNode.Handler()); err != nil {
		log.Fatalf("server failed: %v", err)
	}
}