package observer

import (
	"bytes"
	"encoding/json"
	"fmt"
	"net/http"
	"strconv"
	"sync"
	"time"

	"github.com/beamline-sync/node/internal/clock"
	"github.com/beamline-sync/node/internal/config"
	"github.com/beamline-sync/node/internal/consensus"
	"github.com/beamline-sync/node/internal/fault"
	"github.com/beamline-sync/node/internal/replication"
)

type LogRecord struct {
	Seq             int                 `json:"seq"`
	Term            int                 `json:"term"`
	EventID         string              `json:"event_id"`
	ClientID        string              `json:"client_id"`
	RequestID       string              `json:"request_id"`
	Kind            string              `json:"kind"`
	Sector          string              `json:"sector"`
	FromState       string              `json:"from_state"`
	ToState         string              `json:"to_state"`
	Message         string              `json:"message"`
	Committed       bool                `json:"committed"`
	ConflictOutcome string              `json:"conflict_outcome"`
	WallMs          int64               `json:"wall_ms"`
	HLC             clock.Timestamp     `json:"hlc"`
	VectorClock     map[string]int64    `json:"vector_clock"`
}

type FaultRequest struct {
	Type         string   `json:"type"`
	TargetNodeID string   `json:"target_node_id"`
	SkewMs       int64    `json:"skew_ms"`
	GroupA       []string `json:"group_a"`
	GroupB       []string `json:"group_b"`
	ScenarioTag  string   `json:"scenario_tag"`
}

type FaultResponse struct {
	Accepted       bool   `json:"accepted"`
	FaultID        string `json:"fault_id"`
	Type           string `json:"type"`
	IssuedAtWallMs int64  `json:"issued_at_wall_ms"`
	Details        string `json:"details"`
}

type WriteRequest struct {
	EventID   string                  `json:"event_id"`
	ClientID  string                  `json:"client_id"`
	RequestID string                  `json:"request_id"`
	Sector    string                  `json:"sector"`
	ToState   replication.SectorState `json:"to_state"`
	HLC       *clock.Timestamp        `json:"hlc,omitempty"`
}

type heartbeatRPC struct {
	FromID       string          `json:"from_id"`
	Term         int             `json:"term"`
	LeaderID     string          `json:"leader_id"`
	CommitIndex  int             `json:"commit_index"`
	HLC          clock.Timestamp `json:"hlc"`
	WallMs       int64           `json:"wall_ms"`
}

type voteRPC struct {
	CandidateID string `json:"candidate_id"`
	Term        int    `json:"term"`
}

type appendRPC struct {
	FromID      string          `json:"from_id"`
	Term        int             `json:"term"`
	LeaderID    string          `json:"leader_id"`
	CommitIndex int             `json:"commit_index"`
	Entry       LogRecord       `json:"entry"`
	HLC         clock.Timestamp `json:"hlc"`
	WallMs      int64           `json:"wall_ms"`
}

type ClusterNode struct {
	mu          sync.Mutex
	cfg         config.NodeConfig
	sysClock    clock.PhysicalClock
	skewClock   *clock.SkewedClock
	hlc         *clock.HLC
	cons        *consensus.State
	faults      *fault.Tracker
	repl        *replication.StateMachine
	logs        []LogRecord
	vectorClock map[string]int64
	faultSeq    int
	lastHBSeen  time.Time
	httpClient  *http.Client
}

func NewClusterNode(cfg config.NodeConfig, sysClock clock.PhysicalClock) *ClusterNode {
	var peerIDs []string
	for _, p := range cfg.Peers {
		if p.ID != cfg.NodeID {
			peerIDs = append(peerIDs, p.ID)
		}
	}
	clusterSize := len(cfg.Peers)
	if clusterSize < 1 {
		clusterSize = 1
	}

	skew := clock.NewSkewedClock(sysClock, cfg.InitialSkewMs)
	nowMs := skew.NowMs()

	vc := make(map[string]int64, len(cfg.Peers))
	for _, p := range cfg.Peers {
		vc[p.ID] = 0
	}
	vc[cfg.NodeID] = 0

	return &ClusterNode{
		cfg:         cfg,
		sysClock:    sysClock,
		skewClock:   skew,
		hlc:         clock.NewHLC(skew, clock.Timestamp{PtMs: nowMs, Logical: 0}),
		cons:        consensus.NewState(cfg.NodeID, clusterSize),
		faults:      fault.NewTracker(peerIDs, cfg.HeartbeatTimeout),
		repl:        replication.NewStateMachine(replication.DefaultSectors),
		logs:        make([]LogRecord, 0),
		vectorClock: vc,
		lastHBSeen:  time.UnixMilli(sysClock.NowMs()),
		httpClient:  &http.Client{Timeout: 250 * time.Millisecond},
	}
}

func (n *ClusterNode) Handler() http.Handler {
	mux := http.NewServeMux()
	mux.HandleFunc("/status", n.handleStatus)
	mux.HandleFunc("/logs", n.handleLogs)
	mux.HandleFunc("/fault", n.handleFault)
	mux.HandleFunc("/write", n.handleWrite)
	mux.HandleFunc("/rpc/heartbeat", n.handleRPCHeartbeat)
	mux.HandleFunc("/rpc/vote", n.handleRPCVote)
	mux.HandleFunc("/rpc/append", n.handleRPCAppend)
	return mux
}

func (n *ClusterNode) RunLoop(stop <-chan struct{}) {
	ticker := time.NewTicker(n.cfg.HeartbeatTick)
	defer ticker.Stop()

	for {
		select {
		case <-stop:
			return
		case <-ticker.C:
			n.step(time.UnixMilli(n.sysClock.NowMs()))
		}
	}
}

func (n *ClusterNode) step(now time.Time) {
	n.mu.Lock()
	if n.faults.Paused {
		n.mu.Unlock()
		return
	}

	suspected := n.faults.DetectFailures(now)
	_ = suspected

	if n.cons.Role == consensus.RoleLeader {
		term := n.cons.Term
		commitIdx := n.cons.CommitIndex
		ts := n.hlc.Tick()
		wall := n.sysClock.NowMs()
		leaderID := n.cons.NodeID
		peers := append([]config.PeerAddr(nil), n.cfg.Peers...)
		n.mu.Unlock()

		for _, p := range peers {
			if p.ID == leaderID || n.isBlocked(p.ID) {
				continue
			}
			body, _ := json.Marshal(heartbeatRPC{
				FromID:      leaderID,
				Term:        term,
				LeaderID:    leaderID,
				CommitIndex: commitIdx,
				HLC:         ts,
				WallMs:      wall,
			})
			resp, err := n.httpClient.Post(p.BaseURL+"/rpc/heartbeat", "application/json", bytes.NewReader(body))
			if err == nil {
				resp.Body.Close()
				n.mu.Lock()
				n.faults.RecordHeartbeat(p.ID, time.UnixMilli(n.sysClock.NowMs()))
				n.mu.Unlock()
			}
		}
		return
	}

	// Follower or Candidate start election if no leader heartbeat seen within timeout.
	if now.Sub(n.lastHBSeen) > n.cfg.HeartbeatTimeout {
		term := n.cons.StartElection()
		candidateID := n.cons.NodeID
		peers := append([]config.PeerAddr(nil), n.cfg.Peers...)
		n.mu.Unlock()

		votes := 1
		for _, p := range peers {
			if p.ID == candidateID || n.isBlocked(p.ID) {
				continue
			}
			body, _ := json.Marshal(voteRPC{CandidateID: candidateID, Term: term})
			resp, err := n.httpClient.Post(p.BaseURL+"/rpc/vote", "application/json", bytes.NewReader(body))
			if err != nil {
				continue
			}
			var vr struct {
				VoteGranted bool `json:"vote_granted"`
				Term        int  `json:"term"`
			}
			_ = json.NewDecoder(resp.Body).Decode(&vr)
			resp.Body.Close()
			if vr.VoteGranted {
				votes++
			}
		}

		n.mu.Lock()
		if n.cons.Term == term && n.cons.Role == consensus.RoleCandidate {
			if err := n.cons.BecomeLeader(votes); err == nil {
				n.faults.CompleteFailover(time.UnixMilli(n.sysClock.NowMs()))
			}
		}
		n.mu.Unlock()
		return
	}
	n.mu.Unlock()
}

func (n *ClusterNode) isBlocked(peerID string) bool {
	if n.faults.Isolated {
		return true
	}
	if p, ok := n.faults.Peers[peerID]; ok && p.Partitioned {
		return true
	}
	return false
}

func (n *ClusterNode) handleStatus(w http.ResponseWriter, r *http.Request) {
	n.mu.Lock()
	defer n.mu.Unlock()

	nowSys := n.sysClock.NowMs()
	nowSkew := n.skewClock.NowMs()
	curHLC := n.hlc.Current()

	var partitioned []string
	for id, p := range n.faults.Peers {
		if p.Partitioned {
			partitioned = append(partitioned, id)
		}
	}

	sectorsCopy := make(map[string]string, len(n.repl.SectorStates))
	for k, v := range n.repl.SectorStates {
		sectorsCopy[k] = string(v)
	}

	hbAge := time.Since(n.lastHBSeen).Milliseconds()
	if hbAge < 0 {
		hbAge = 0
	}

	resp := map[string]any{
		"node_id":              n.cfg.NodeID,
		"reachable":            !n.faults.Paused,
		"observed_at_wall_ms":  nowSys,
		"consensus": map[string]any{
			"role":                   n.cons.Role,
			"term":                   n.cons.Term,
			"leader_id":              n.cons.LeaderID,
			"commit_index":           n.cons.CommitIndex,
			"last_applied":           n.cons.LastApplied,
			"last_heartbeat_age_ms":  hbAge,
		},
		"time": map[string]any{
			"clock_type":                   "hlc",
			"physical_ms":                  nowSys,
			"configured_skew_ms":           n.skewClock.SkewMs(),
			"hlc_pt_ms":                    curHLC.PtMs,
			"hlc_logical":                  curHLC.Logical,
			"clock_sync_offset_ms":         float64(nowSkew - nowSys),
			"ordering_conflicts_detected":  n.hlc.OrderingConflicts,
		},
		"replication": map[string]any{
			"strategy":                   "leader-quorum",
			"consistency":                "linearizable-read",
			"sector_states":              sectorsCopy,
			"partitioned_peers":          partitioned,
			"duplicate_writes_prevented": n.repl.DuplicateWritesPrevented,
			"lost_writes_count":          n.repl.LostWritesCount,
		},
		"fault_state": map[string]any{
			"isolated":         n.faults.Isolated,
			"paused":           n.faults.Paused,
			"active_skew_ms":   n.skewClock.SkewMs(),
			"last_failover_ms": n.faults.LastFailoverMs,
			"last_recovery_ms": n.faults.LastRecoveryMs,
		},
	}

	w.Header().Set("Content-Type", "application/json")
	_ = json.NewEncoder(w).Encode(resp)
}

func (n *ClusterNode) handleLogs(w http.ResponseWriter, r *http.Request) {
	sinceSeq, _ := strconv.Atoi(r.URL.Query().Get("since_seq"))
	limit, _ := strconv.Atoi(r.URL.Query().Get("limit"))
	if limit <= 0 {
		limit = 200
	}

	n.mu.Lock()
	defer n.mu.Unlock()

	filtered := make([]LogRecord, 0)
	for _, entry := range n.logs {
		if entry.Seq > sinceSeq {
			filtered = append(filtered, entry)
			if len(filtered) >= limit {
				break
			}
		}
	}

	w.Header().Set("Content-Type", "application/json")
	_ = json.NewEncoder(w).Encode(map[string]any{
		"node_id":      n.cfg.NodeID,
		"term":         n.cons.Term,
		"commit_index": n.cons.CommitIndex,
		"entries":      filtered,
	})
}

func (n *ClusterNode) handleFault(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
		return
	}
	var req FaultRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		http.Error(w, err.Error(), http.StatusBadRequest)
		return
	}

	n.mu.Lock()
	defer n.mu.Unlock()

	n.faultSeq++
	faultID := fmt.Sprintf("flt-%d", n.faultSeq)
	nowSys := time.UnixMilli(n.sysClock.NowMs())
	details := ""

	switch req.Type {
	case "kill_leader":
		if n.cons.Role == consensus.RoleLeader || req.TargetNodeID == n.cfg.NodeID {
			n.faults.BeginRestart(nowSys)
			n.cons.Role = consensus.RoleFollower
			n.cons.LeaderID = ""
			details = fmt.Sprintf("Paused leader %s for failover test", n.cfg.NodeID)
		} else {
			details = fmt.Sprintf("kill_leader received on %s", n.cfg.NodeID)
		}
	case "partition":
		n.faults.SetPartition(req.GroupA, req.GroupB)
		if req.TargetNodeID == n.cfg.NodeID {
			n.faults.Isolated = true
		}
		details = fmt.Sprintf("Partition applied on %s", n.cfg.NodeID)
	case "heal_partition":
		n.faults.HealPartition()
		n.lastHBSeen = nowSys
		details = fmt.Sprintf("Partition healed on %s", n.cfg.NodeID)
	case "skew_clock":
		if req.TargetNodeID == "" || req.TargetNodeID == n.cfg.NodeID {
			n.skewClock.SetSkewMs(req.SkewMs)
			n.hlc.Tick()
			details = fmt.Sprintf("Applied %+dms clock skew to %s", req.SkewMs, n.cfg.NodeID)
		} else {
			details = fmt.Sprintf("Skew target %s != %s", req.TargetNodeID, n.cfg.NodeID)
		}
	case "restart_node":
		if req.TargetNodeID == "" || req.TargetNodeID == n.cfg.NodeID {
			recMs := n.faults.CompleteRestartCatchUp(nowSys)
			n.lastHBSeen = nowSys
			details = fmt.Sprintf("Restarted %s (catch-up %dms)", n.cfg.NodeID, recMs)
		}
	default:
		details = fmt.Sprintf("Recorded fault %s on %s", req.Type, n.cfg.NodeID)
	}

	w.Header().Set("Content-Type", "application/json")
	_ = json.NewEncoder(w).Encode(FaultResponse{
		Accepted:       true,
		FaultID:        faultID,
		Type:           req.Type,
		IssuedAtWallMs: nowSys.UnixMilli(),
		Details:        details,
	})
}

func (n *ClusterNode) handleWrite(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		http.Error(w, "method not allowed", http.StatusMethodNotAllowed)
		return
	}
	var req WriteRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		http.Error(w, err.Error(), http.StatusBadRequest)
		return
	}

	n.mu.Lock()
	if n.faults.Paused || n.faults.Isolated {
		n.mu.Unlock()
		http.Error(w, "node paused or isolated", http.StatusServiceUnavailable)
		return
	}
	if n.cons.Role != consensus.RoleLeader {
		leader := n.cons.LeaderID
		n.mu.Unlock()
		w.WriteHeader(http.StatusConflict)
		_ = json.NewEncoder(w).Encode(map[string]any{
			"accepted":  false,
			"error":     "not_leader",
			"leader_id": leader,
		})
		return
	}

	ts := n.hlc.Tick()
	if req.HLC != nil {
		ts = n.hlc.Observe(*req.HLC, n.skewClock.NowMs())
	}

	entry, err := n.cons.AppendCommand(req.EventID, string(req.ToState))
	if err != nil {
		n.mu.Unlock()
		http.Error(w, err.Error(), http.StatusInternalServerError)
		return
	}

	applyRes, err := n.repl.Apply(replication.TransitionRequest{
		EventID:   req.EventID,
		ClientID:  req.ClientID,
		RequestID: req.RequestID,
		Sector:    req.Sector,
		ToState:   req.ToState,
		WallMs:    n.sysClock.NowMs(),
		HLC:       ts,
	})
	if err != nil {
		n.mu.Unlock()
		http.Error(w, err.Error(), http.StatusBadRequest)
		return
	}

	n.vectorClock[n.cfg.NodeID]++
	vcCopy := make(map[string]int64, len(n.vectorClock))
	for k, v := range n.vectorClock {
		vcCopy[k] = v
	}

	outcome := "APPLIED"
	if applyRes.DuplicateIgnored {
		outcome = "DUPLICATE_IGNORED"
	} else if applyRes.ConflictLost {
		outcome = "CONFLICT_LOST"
	}

	rec := LogRecord{
		Seq:             entry.Seq,
		Term:            entry.Term,
		EventID:         req.EventID,
		ClientID:        req.ClientID,
		RequestID:       req.RequestID,
		Kind:            "STATE_TRANSITION",
		Sector:          req.Sector,
		FromState:       string(applyRes.FromState),
		ToState:         string(applyRes.ToState),
		Message:         fmt.Sprintf("%s -> %s on %s (%s)", applyRes.FromState, applyRes.ToState, req.Sector, outcome),
		Committed:       true,
		ConflictOutcome: outcome,
		WallMs:          n.sysClock.NowMs(),
		HLC:             ts,
		VectorClock:     vcCopy,
	}
	n.logs = append(n.logs, rec)
	n.cons.AdvanceCommit(nil) // single-node baseline - peer replication advances quorum in multi-node runs
	peers := append([]config.PeerAddr(nil), n.cfg.Peers...)
	leaderID := n.cons.NodeID
	term := n.cons.Term
	commitIdx := n.cons.CommitIndex
	n.mu.Unlock()

	for _, p := range peers {
		if p.ID == leaderID || n.isBlocked(p.ID) {
			continue
		}
		body, _ := json.Marshal(appendRPC{
			FromID:      leaderID,
			Term:        term,
			LeaderID:    leaderID,
			CommitIndex: commitIdx,
			Entry:       rec,
			HLC:         ts,
			WallMs:      rec.WallMs,
		})
		resp, err := n.httpClient.Post(p.BaseURL+"/rpc/append", "application/json", bytes.NewReader(body))
		if err == nil {
			resp.Body.Close()
		}
	}

	w.Header().Set("Content-Type", "application/json")
	_ = json.NewEncoder(w).Encode(map[string]any{
		"accepted": true,
		"entry":    rec,
	})
}

func (n *ClusterNode) handleRPCHeartbeat(w http.ResponseWriter, r *http.Request) {
	var hb heartbeatRPC
	if err := json.NewDecoder(r.Body).Decode(&hb); err != nil {
		http.Error(w, err.Error(), http.StatusBadRequest)
		return
	}
	n.mu.Lock()
	defer n.mu.Unlock()

	if n.faults.Paused || n.isBlocked(hb.FromID) {
		http.Error(w, "node unavailable", http.StatusServiceUnavailable)
		return
	}
	n.cons.StepDown(hb.Term, hb.LeaderID)
	if hb.Term >= n.cons.Term {
		n.cons.LeaderID = hb.LeaderID
		n.lastHBSeen = time.UnixMilli(n.sysClock.NowMs())
		n.faults.RecordHeartbeat(hb.FromID, n.lastHBSeen)
		n.hlc.Observe(hb.HLC, hb.WallMs)
		if hb.CommitIndex > n.cons.CommitIndex && hb.CommitIndex <= len(n.logs) {
			n.cons.CommitIndex = hb.CommitIndex
			n.cons.LastApplied = hb.CommitIndex
		}
	}
	w.WriteHeader(http.StatusOK)
}

func (n *ClusterNode) handleRPCVote(w http.ResponseWriter, r *http.Request) {
	var vr voteRPC
	if err := json.NewDecoder(r.Body).Decode(&vr); err != nil {
		http.Error(w, err.Error(), http.StatusBadRequest)
		return
	}
	n.mu.Lock()
	defer n.mu.Unlock()

	if n.faults.Paused || n.isBlocked(vr.CandidateID) {
		http.Error(w, "node unavailable", http.StatusServiceUnavailable)
		return
	}
	granted, _ := n.cons.GrantVote(vr.CandidateID, vr.Term)
	if granted {
		n.lastHBSeen = time.UnixMilli(n.sysClock.NowMs())
	}
	w.Header().Set("Content-Type", "application/json")
	_ = json.NewEncoder(w).Encode(map[string]any{
		"vote_granted": granted,
		"term":         n.cons.Term,
	})
}

func (n *ClusterNode) handleRPCAppend(w http.ResponseWriter, r *http.Request) {
	var ar appendRPC
	if err := json.NewDecoder(r.Body).Decode(&ar); err != nil {
		http.Error(w, err.Error(), http.StatusBadRequest)
		return
	}
	n.mu.Lock()
	defer n.mu.Unlock()

	if n.faults.Paused || n.isBlocked(ar.FromID) {
		http.Error(w, "node unavailable", http.StatusServiceUnavailable)
		return
	}
	n.cons.StepDown(ar.Term, ar.LeaderID)
	n.lastHBSeen = time.UnixMilli(n.sysClock.NowMs())
	n.hlc.Observe(ar.HLC, ar.WallMs)

	_, _ = n.repl.Apply(replication.TransitionRequest{
		EventID:   ar.Entry.EventID,
		ClientID:  ar.Entry.ClientID,
		RequestID: ar.Entry.RequestID,
		Sector:    ar.Entry.Sector,
		ToState:   replication.SectorState(ar.Entry.ToState),
		WallMs:    ar.Entry.WallMs,
		HLC:       ar.Entry.HLC,
	})
	n.logs = append(n.logs, ar.Entry)
	if ar.CommitIndex > n.cons.CommitIndex {
		n.cons.CommitIndex = ar.CommitIndex
		n.cons.LastApplied = ar.CommitIndex
	}
	w.WriteHeader(http.StatusOK)
}