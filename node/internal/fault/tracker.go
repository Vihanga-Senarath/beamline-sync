package fault

import "time"

type PeerHealth struct {
	PeerID          string
	LastHeartbeatAt time.Time
	SuspectedDown   bool
	Partitioned     bool
}

type Tracker struct {
	HeartbeatTimeout time.Duration
	Peers            map[string]*PeerHealth

	Paused             bool
	Isolated           bool
	LastFailoverMs     int64
	LastRecoveryMs     int64
	failoverStartedAt  *time.Time
	restartStartedAt   *time.Time
}

func NewTracker(peerIDs []string, heartbeatTimeout time.Duration) *Tracker {
	peers := make(map[string]*PeerHealth, len(peerIDs))
	for _, id := range peerIDs {
		peers[id] = &PeerHealth{PeerID: id}
	}
	return &Tracker{
		HeartbeatTimeout: heartbeatTimeout,
		Peers:            peers,
	}
}

func (t *Tracker) RecordHeartbeat(peerID string, now time.Time) {
	p, ok := t.Peers[peerID]
	if !ok {
		p = &PeerHealth{PeerID: peerID}
		t.Peers[peerID] = p
	}
	p.LastHeartbeatAt = now
	p.SuspectedDown = false
}

func (t *Tracker) DetectFailures(now time.Time) []string {
	var newlySuspected []string
	for id, p := range t.Peers {
		if p.Partitioned {
			continue
		}
		if p.LastHeartbeatAt.IsZero() || now.Sub(p.LastHeartbeatAt) > t.HeartbeatTimeout {
			if !p.SuspectedDown {
				p.SuspectedDown = true
				newlySuspected = append(newlySuspected, id)
				if t.failoverStartedAt == nil {
					start := now
					t.failoverStartedAt = &start
				}
			}
		}
	}
	return newlySuspected
}

func (t *Tracker) CompleteFailover(now time.Time) int64 {
	if t.failoverStartedAt == nil {
		return t.LastFailoverMs
	}
	ms := now.Sub(*t.failoverStartedAt).Milliseconds()
	if ms < 1 {
		ms = 1
	}
	t.LastFailoverMs = ms
	t.failoverStartedAt = nil
	return t.LastFailoverMs
}

func (t *Tracker) BeginRestart(now time.Time) {
	t.Paused = true
	start := now
	t.restartStartedAt = &start
}

func (t *Tracker) CompleteRestartCatchUp(now time.Time) int64 {
	t.Paused = false
	if t.restartStartedAt == nil {
		return t.LastRecoveryMs
	}
	ms := now.Sub(*t.restartStartedAt).Milliseconds()
	if ms < 1 {
		ms = 1
	}
	t.LastRecoveryMs = ms
	t.restartStartedAt = nil
	return t.LastRecoveryMs
}

func (t *Tracker) SetPartition(peersA, peersB []string) {
	setA := make(map[string]bool, len(peersA))
	for _, id := range peersA {
		setA[id] = true
	}
	setB := make(map[string]bool, len(peersB))
	for _, id := range peersB {
		setB[id] = true
	}
	for id, p := range t.Peers {
		p.Partitioned = (setA[id] && !setB[id]) || (setB[id] && !setA[id])
	}
	t.Isolated = len(peersA) > 0 && len(peersB) > 0
}

func (t *Tracker) HealPartition() {
	for _, p := range t.Peers {
		p.Partitioned = false
	}
	t.Isolated = false
}