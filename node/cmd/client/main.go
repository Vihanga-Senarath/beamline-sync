package main

import (
	"bytes"
	"encoding/json"
	"fmt"
	"log"
	"net/http"
	"os"
	"strconv"
	"strings"
	"sync"
	"time"
)

func main() {
	targetsEnv := os.Getenv("NODE_URLS")
	if targetsEnv == "" {
		targetsEnv = "http://localhost:8081,http://localhost:8082,http://localhost:8083,http://localhost:8084"
	}
	urls := strings.Split(targetsEnv, ",")

	count := 6
	if v := os.Getenv("WRITES"); v != "" {
		if n, err := strconv.Atoi(v); err == nil && n > 0 {
			count = n
		}
	}

	sectors := []string{"cryo-a", "cryo-b", "beamline-1"}
	states := []string{"RAMP", "BEAM_READY", "STANDBY"}
	client := &http.Client{Timeout: 2 * time.Second}

	var wg sync.WaitGroup
	for i := 1; i <= count; i++ {
		wg.Add(1)
		go func(idx int) {
			defer wg.Done()
			payload := map[string]any{
				"event_id":   fmt.Sprintf("evt-%d-%d", time.Now().UnixNano(), idx),
				"client_id":  fmt.Sprintf("client-%d", (idx%2)+1),
				"request_id": fmt.Sprintf("req-%d", idx),
				"sector":     sectors[idx%len(sectors)],
				"to_state":   states[idx%len(states)],
			}
			raw, _ := json.Marshal(payload)

			for _, base := range urls {
				base = strings.TrimSpace(base)
				resp, err := client.Post(base+"/write", "application/json", bytes.NewReader(raw))
				if err != nil {
					continue
				}
				resp.Body.Close()
				if resp.StatusCode == http.StatusOK {
					log.Printf("write #%d (%s -> %s) accepted by %s", idx, payload["sector"], payload["to_state"], base)
					return
				}
			}
			log.Printf("write #%d had no leader ready", idx)
		}(i)
	}
	wg.Wait()
}