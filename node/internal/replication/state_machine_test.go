package replication

import (
	"testing"

	"github.com/beamline-sync/node/internal/clock"
)

func TestIdempotencyAndConcurrentConflictResolution(t *testing.T) {
	sm := NewStateMachine(DefaultSectors)

	resA, err := sm.Apply(TransitionRequest{
		EventID:   "evt-1",
		ClientID:  "client-a",
		RequestID: "req-1",
		Sector:    "beamline-1",
		ToState:   StateBeamReady,
		HLC:       clock.Timestamp{PtMs: 500, Logical: 1},
	})
	if err != nil || !resA.Applied {
		t.Fatalf("expected first transition applied, got %+v err=%v", resA, err)
	}

	resB, err := sm.Apply(TransitionRequest{
		EventID:   "evt-2",
		ClientID:  "client-b",
		RequestID: "req-2",
		Sector:    "beamline-1",
		ToState:   StateTrip,
		HLC:       clock.Timestamp{PtMs: 500, Logical: 2},
	})
	if err != nil || !resB.Applied || sm.SectorStates["beamline-1"] != StateTrip {
		t.Fatalf("expected higher HLC transition TRIP to win, got %+v state=%s", resB, sm.SectorStates["beamline-1"])
	}

	resLate, err := sm.Apply(TransitionRequest{
		EventID:   "evt-3",
		ClientID:  "client-c",
		RequestID: "req-3",
		Sector:    "beamline-1",
		ToState:   StateStandby,
		HLC:       clock.Timestamp{PtMs: 490, Logical: 0},
	})
	if err != nil || !resLate.ConflictLost || sm.SectorStates["beamline-1"] != StateTrip {
		t.Fatalf("expected stale write to be marked conflict_lost, got %+v", resLate)
	}

	resDup, err := sm.Apply(TransitionRequest{
		EventID:   "evt-2",
		ClientID:  "client-b",
		RequestID: "req-2",
		Sector:    "beamline-1",
		ToState:   StateTrip,
		HLC:       clock.Timestamp{PtMs: 500, Logical: 2},
	})
	if err != nil || !resDup.DuplicateIgnored || sm.DuplicateWritesPrevented != 1 {
		t.Fatalf("expected duplicate request ignored, got %+v", resDup)
	}
}