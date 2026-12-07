package clock

import "testing"

type fakeClock struct {
	now int64
}

func (f *fakeClock) NowMs() int64 { return f.now }

func TestHLCMovesForwardWithClockSkew(t *testing.T) {
	base := &fakeClock{now: 1000}
	skewed := NewSkewedClock(base, 5000) // +5s skew
	hlc := NewHLC(skewed, Timestamp{})

	t1 := hlc.Tick()
	if t1.PtMs != 6000 || t1.Logical != 0 {
		t.Fatalf("expected HLC(6000.0), got %s", t1)
	}

	skewed.SetSkewMs(0)
	t2 := hlc.Tick()
	if t2.PtMs != 6000 || t2.Logical != 1 {
		t.Fatalf("expected HLC(6000.1), got %s", t2)
	}
}

func TestHLCObservePreservesCausality(t *testing.T) {
	nodeClock := &fakeClock{now: 1200}
	hlc := NewHLC(nodeClock, Timestamp{PtMs: 1200, Logical: 0})

	remoteTs := Timestamp{PtMs: 2500, Logical: 3}
	merged := hlc.Observe(remoteTs, 2500)

	if merged.PtMs != 2500 || merged.Logical != 4 {
		t.Fatalf("expected HLC(2500.4), got %s", merged)
	}
	if hlc.OrderingConflicts != 1 {
		t.Fatalf("expected 1 ordering conflict flagged under skew, got %d", hlc.OrderingConflicts)
	}
}