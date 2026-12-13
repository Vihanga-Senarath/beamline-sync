package main

import (
	"bufio"
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"log"
	"net/http"
	"os"
	"os/signal"
	"strings"
	"syscall"
	"time"
)

var (
	validSectors = map[string]bool{
		"cryo-a":     true,
		"cryo-b":     true,
		"beamline-1": true,
	}
	validStates = map[string]bool{
		"STANDBY":    true,
		"RAMP":       true,
		"BEAM_READY": true,
		"TRIP":       true,
	}
)

type writeRequest struct {
	EventID   string `json:"event_id"`
	ClientID  string `json:"client_id"`
	RequestID string `json:"request_id"`
	Sector    string `json:"sector"`
	ToState   string `json:"to_state"`
}

func sendToLeader(httpClient *http.Client, urls []string, req writeRequest) (string, bool) {
	raw, err := json.Marshal(req)
	if err != nil {
		return "", false
	}

	for _, base := range urls {
		base = strings.TrimSpace(base)
		if base == "" {
			continue
		}
		resp, err := httpClient.Post(base+"/write", "application/json", bytes.NewReader(raw))
		if err != nil {
			continue
		}
		_, _ = io.Copy(io.Discard, resp.Body)
		resp.Body.Close()

		if resp.StatusCode == http.StatusOK {
			return base, true
		}
	}
	return "", false
}

func parseCommand(line string) (sector, state string, ok bool) {
	cleaned := strings.ToLower(strings.TrimSpace(line))
	cleaned = strings.NewReplacer(
		"change ", "",
		"set ", "",
		"move ", "",
		" to ", " ",
	).Replace(cleaned)

	parts := strings.Fields(cleaned)
	if len(parts) < 2 {
		return "", "", false
	}

	s := parts[0]
	st := strings.ToUpper(parts[1])
	if !validSectors[s] || !validStates[st] {
		return "", "", false
	}
	return s, st, true
}

func printStatusSummary(httpClient *http.Client, urls []string) {
	for _, base := range urls {
		base = strings.TrimSpace(base)
		if base == "" {
			continue
		}
		resp, err := httpClient.Get(base + "/status")
		if err != nil {
			fmt.Printf("  %s -> unreachable\n", base)
			continue
		}
		body, _ := io.ReadAll(resp.Body)
		resp.Body.Close()
		fmt.Printf("  %s -> %s\n", base, strings.TrimSpace(string(body)))
	}
}

func main() {
	targetsEnv := os.Getenv("NODE_URLS")
	if targetsEnv == "" {
		targetsEnv = "http://localhost:8081,http://localhost:8082,http://localhost:8083,http://localhost:8084,http://localhost:8085,http://localhost:8086"
	}
	urls := strings.Split(targetsEnv, ",")

	httpClient := &http.Client{Timeout: 2 * time.Second}

	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()

	fmt.Println("BeamLine-Sync Interactive Client")
	fmt.Println("Sectors: cryo-a, cryo-b, beamline-1")
	fmt.Println("States:  STANDBY, RAMP, BEAM_READY, TRIP")
	fmt.Println("Commands:")
	fmt.Println("  <sector> <STATE>          (e.g. 'cryo-a RAMP' or 'change beamline-1 to BEAM_READY')")
	fmt.Println("  status                    (check /status across configured nodes)")
	fmt.Println("  exit | quit               (leave client)")

	scanner := bufio.NewScanner(os.Stdin)
	seq := 0

	for {
		if ctx.Err() != nil {
			fmt.Println("\nExiting...")
			return
		}

		fmt.Print("\nWhat do you want to do next? > ")
		if !scanner.Scan() {
			return
		}

		line := strings.TrimSpace(scanner.Text())
		if line == "" {
			continue
		}

		switch strings.ToLower(line) {
		case "exit", "quit":
			fmt.Println("Bye.")
			return
		case "status":
			printStatusSummary(httpClient, urls)
			continue
		}

		sector, toState, ok := parseCommand(line)
		if !ok {
			fmt.Println("Try '<sector> <STATE>', e.g. 'cryo-a RAMP', 'cryo-b BEAM_READY', or 'beamline-1 TRIP' (or type 'status' / 'exit').")
			continue
		}

		seq++
		payload := writeRequest{
			EventID:   fmt.Sprintf("evt-%d-%d", time.Now().UnixNano(), seq),
			ClientID:  "interactive-cli",
			RequestID: fmt.Sprintf("req-%d-%d", time.Now().UnixNano(), seq),
			Sector:    sector,
			ToState:   toState,
		}

		if leaderURL, accepted := sendToLeader(httpClient, urls, payload); accepted {
			log.Printf("Sent %s -> %s (accepted by leader at %s)", sector, toState, leaderURL)
		} else {
			log.Printf("Could not send %s -> %s: no leader ready", sector, toState)
		}
	}
}