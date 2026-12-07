package replication

import (
	"errors"

	"github.com/beamline-sync/node/internal/clock"
)

type SectorState string

const (
	StateStandby   SectorState = "STANDBY"
	StateRamp      SectorState = "RAMP"
	StateBeamReady SectorState = "BEAM_READY"
	StateTrip      SectorState = "TRIP"
)

var DefaultSectors = []string{"cryo-a", "cryo-b", "beamline-1"}

type TransitionRequest struct {
	EventID   string
	ClientID  string
	RequestID string
	Sector    string
	ToState   SectorState
	WallMs    int64
	HLC       clock.Timestamp
}

type ApplyResult struct {
	Applied          bool
	DuplicateIgnored bool
	ConflictLost     bool
	FromState        SectorState
	ToState          SectorState
	Reason           string
}

var (
	ErrUnknownSector = errors.New("unknown sector")
	ErrInvalidState  = errors.New("invalid sector operating state")
)

type StateMachine struct {
	SectorStates             map[string]SectorState
	lastAppliedHLC           map[string]clock.Timestamp
	seenRequests             map[string]bool
	DuplicateWritesPrevented int64
	LostWritesCount          int64
}

func NewStateMachine(sectors []string) *StateMachine {
	if len(sectors) == 0 {
		sectors = DefaultSectors
	}
	states := make(map[string]SectorState, len(sectors))
	lastHLC := make(map[string]clock.Timestamp, len(sectors))
	for _, s := range sectors {
		states[s] = StateStandby
		lastHLC[s] = clock.Timestamp{}
	}
	return &StateMachine{
		SectorStates:   states,
		lastAppliedHLC: lastHLC,
		seenRequests:   make(map[string]bool),
	}
}

func isValidState(s SectorState) bool {
	switch s {
	case StateStandby, StateRamp, StateBeamReady, StateTrip:
		return true
	default:
		return false
	}
}

func (sm *StateMachine) Apply(req TransitionRequest) (ApplyResult, error) {
	current, ok := sm.SectorStates[req.Sector]
	if !ok {
		return ApplyResult{}, ErrUnknownSector
	}
	if !isValidState(req.ToState) {
		return ApplyResult{}, ErrInvalidState
	}

	dedupKey := req.RequestID
	if dedupKey == "" {
		dedupKey = req.EventID
	}
	if dedupKey != "" && sm.seenRequests[dedupKey] {
		sm.DuplicateWritesPrevented++
		return ApplyResult{
			Applied:          false,
			DuplicateIgnored: true,
			FromState:        current,
			ToState:          current,
			Reason:           "duplicate request ignored",
		}, nil
	}

	prevHLC := sm.lastAppliedHLC[req.Sector]
	if req.HLC.Before(prevHLC) {
		sm.LostWritesCount++
		return ApplyResult{
			Applied:      false,
			ConflictLost: true,
			FromState:    current,
			ToState:      current,
			Reason:       "superseded by higher HLC transition",
		}, nil
	}

	if dedupKey != "" {
		sm.seenRequests[dedupKey] = true
	}
	sm.SectorStates[req.Sector] = req.ToState
	sm.lastAppliedHLC[req.Sector] = req.HLC

	return ApplyResult{
		Applied:   true,
		FromState: current,
		ToState:   req.ToState,
		Reason:    "applied",
	}, nil
}