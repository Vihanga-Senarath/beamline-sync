package fault

import (
	"testing"
	"time"
)

func TestFailureDetectionAndFailoverTiming(t *testing.T) {
	tr := NewTracker([]string{"node-2", "node-3", "node-4"}, 300*time.Millisecond)
	t0 := time.UnixMilli(10_000)
	tr.RecordHeartbeat("node-2", t0)
	tr.RecordHeartbeat("node-3", t0)
	tr.RecordHeartbeat("node-4", t0)

	tHealthy := t0.Add(200 * time.Millisecond)
	tr.RecordHeartbeat("node-3", tHealthy)
	tr.RecordHeartbeat("node-4", tHealthy)

	suspected := tr.DetectFailures(t0.Add(350 * time.Millisecond))
	if len(suspected) != 1 || suspected[0] != "node-2" {
		t.Fatalf("expected node-2 suspected, got %v", suspected)
	}

	failoverMs := tr.CompleteFailover(t0.Add(770 * time.Millisecond))
	if failoverMs != 420 {
		t.Fatalf("expected 420ms failover duration, got %d", failoverMs)
	}
}