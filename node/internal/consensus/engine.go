package consensus

import "errors"

type Role string

const (
	RoleFollower  Role = "follower"
	RoleCandidate Role = "candidate"
	RoleLeader    Role = "leader"
)

type LogEntry struct {
	Seq     int    `json:"seq"`
	Term    int    `json:"term"`
	EventID string `json:"event_id"`
	Payload string `json:"payload"`
}

type State struct {
	NodeID      string
	ClusterSize int
	Role        Role
	Term        int
	VotedFor    string
	LeaderID    string
	CommitIndex int
	LastApplied int
	Log         []LogEntry
}

var (
	ErrNotLeader   = errors.New("node is not the current leader")
	ErrStaleTerm   = errors.New("stale term")
	ErrDuplicateVote = errors.New("already voted in current term")
)

func NewState(nodeID string, clusterSize int) *State {
	return &State{
		NodeID:      nodeID,
		ClusterSize: clusterSize,
		Role:        RoleFollower,
		Term:        0,
		Log:         make([]LogEntry, 0),
	}
}

func (s *State) Quorum() int {
	return (s.ClusterSize / 2) + 1
}

func (s *State) StartElection() int {
	s.Term++
	s.Role = RoleCandidate
	s.VotedFor = s.NodeID
	s.LeaderID = ""
	return s.Term
}

func (s *State) GrantVote(candidateID string, candidateTerm int) (bool, error) {
	if candidateTerm < s.Term {
		return false, ErrStaleTerm
	}
	if candidateTerm > s.Term {
		s.Term = candidateTerm
		s.Role = RoleFollower
		s.VotedFor = ""
		s.LeaderID = ""
	}
	if s.VotedFor != "" && s.VotedFor != candidateID {
		return false, ErrDuplicateVote
	}
	s.VotedFor = candidateID
	return true, nil
}

func (s *State) BecomeLeader(votesReached int) error {
	if s.Role != RoleCandidate {
		return errors.New("only a candidate can become leader")
	}
	if votesReached < s.Quorum() {
		return errors.New("insufficient votes for quorum")
	}
	s.Role = RoleLeader
	s.LeaderID = s.NodeID
	return nil
}

func (s *State) StepDown(term int, leaderID string) {
	if term > s.Term {
		s.Term = term
		s.VotedFor = ""
		s.Role = RoleFollower
		s.LeaderID = leaderID
		return
	}
	if term == s.Term && s.Role == RoleCandidate && leaderID != "" {
		s.Role = RoleFollower
		s.LeaderID = leaderID
	}
}

func (s *State) AppendCommand(eventID, payload string) (LogEntry, error) {
	if s.Role != RoleLeader {
		return LogEntry{}, ErrNotLeader
	}
	nextSeq := len(s.Log) + 1
	entry := LogEntry{
		Seq:     nextSeq,
		Term:    s.Term,
		EventID: eventID,
		Payload: payload,
	}
	s.Log = append(s.Log, entry)
	return entry, nil
}

func (s *State) AdvanceCommit(matchIndices []int) int {
	if s.Role != RoleLeader {
		return s.CommitIndex
	}
	for seq := len(s.Log); seq > s.CommitIndex; seq-- {
		entry := s.Log[seq-1]
		if entry.Term != s.Term {
			continue
		}
		replicatedCount := 1
		for _, idx := range matchIndices {
			if idx >= seq {
				replicatedCount++
			}
		}
		if replicatedCount >= s.Quorum() {
			s.CommitIndex = seq
			s.LastApplied = seq
			break
		}
	}
	return s.CommitIndex
}