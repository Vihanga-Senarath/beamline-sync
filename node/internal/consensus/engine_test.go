package consensus

import "testing"

func TestSingleVotePerTermAndQuorumCommit(t *testing.T) {
	n1 := NewState("node-1", 4) // quorum = 3
	term := n1.StartElection()
	if term != 1 {
		t.Fatalf("expected term 1, got %d", term)
	}
	if err := n1.BecomeLeader(3); err != nil {
		t.Fatalf("unexpected error becoming leader: %v", err)
	}

	granted, err := n1.GrantVote("node-2", 1)
	if granted || err == nil {
		t.Fatalf("expected duplicate vote rejection in term 1")
	}

	if _, err := n1.AppendCommand("evt-1", "cryo-a:STANDBY->RAMP"); err != nil {
		t.Fatalf("append failed: %v", err)
	}
	if committed := n1.AdvanceCommit([]int{1, 0, 0}); committed != 0 {
		t.Fatalf("expected commit_index 0 before quorum, got %d", committed)
	}
	if committed := n1.AdvanceCommit([]int{1, 1, 0}); committed != 1 {
		t.Fatalf("expected commit_index 1 at quorum, got %d", committed)
	}
}