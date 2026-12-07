package clock

import "fmt"

type Timestamp struct {
	PtMs    int64 `json:"pt_ms"`
	Logical int64 `json:"logical"`
}

func (t Timestamp) Before(other Timestamp) bool {
	if t.PtMs != other.PtMs {
		return t.PtMs < other.PtMs
	}
	return t.Logical < other.Logical
}

func (t Timestamp) Equal(other Timestamp) bool {
	return t.PtMs == other.PtMs && t.Logical == other.Logical
}

func (t Timestamp) String() string {
	return fmt.Sprintf("HLC(%d.%d)", t.PtMs, t.Logical)
}

type PhysicalClock interface {
	NowMs() int64
}

type SkewedClock struct {
	base   PhysicalClock
	skewMs int64
}

func NewSkewedClock(base PhysicalClock, skewMs int64) *SkewedClock {
	return &SkewedClock{base: base, skewMs: skewMs}
}

func (c *SkewedClock) SetSkewMs(skewMs int64) {
	c.skewMs = skewMs
}

func (c *SkewedClock) SkewMs() int64 {
	return c.skewMs
}

func (c *SkewedClock) NowMs() int64 {
	return c.base.NowMs() + c.skewMs
}

type HLC struct {
	clock             PhysicalClock
	current           Timestamp
	OrderingConflicts int64
}

func NewHLC(clock PhysicalClock, initial Timestamp) *HLC {
	return &HLC{
		clock:   clock,
		current: initial,
	}
}

func (h *HLC) Current() Timestamp {
	return h.current
}

func (h *HLC) Tick() Timestamp {
	now := h.clock.NowMs()
	prevPt := h.current.PtMs

	if now > h.current.PtMs {
		h.current.PtMs = now
		h.current.Logical = 0
	} else {
		h.current.Logical++
	}

	if h.current.PtMs < prevPt {
		h.OrderingConflicts++
	}
	return h.current
}

func (h *HLC) Observe(remote Timestamp, remoteWallMs int64) Timestamp {
	now := h.clock.NowMs()
	prevPt := h.current.PtMs

	nextPt := maxInt64(prevPt, maxInt64(now, remote.PtMs))
	switch {
	case nextPt == prevPt && nextPt == remote.PtMs:
		h.current.Logical = maxInt64(h.current.Logical, remote.Logical) + 1
	case nextPt == prevPt:
		h.current.Logical++
	case nextPt == remote.PtMs:
		h.current.Logical = remote.Logical + 1
	default:
		h.current.Logical = 0
	}
	h.current.PtMs = nextPt

	if remote.PtMs > now && remoteWallMs > now {
		h.OrderingConflicts++
	}
	return h.current
}

func maxInt64(a, b int64) int64 {
	if a > b {
		return a
	}
	return b
}