#!/usr/bin/env bash
set -euo pipefail

NODES=("http://localhost:8081" "http://localhost:8082" "http://localhost:8083" "http://localhost:8084")
OUT_DIR="results"
mkdir -p "$OUT_DIR"

post_fault() {
  local url="$1"
  local body="$2"
  curl -sf -X POST "${url}/fault" \
    -H "Content-Type: application/json" \
    -d "$body"
}

send_write() {
  local url="$1"
  local body="$2"
  curl -s -o /dev/null -w "%{http_code}" -X POST "${url}/write" \
    -H "Content-Type: application/json" \
    -d "$body" || true
}

find_leader() {
  for url in "${NODES[@]}"; do
    status_json=$(curl -sf "${url}/status" || true)
    if [[ -n "$status_json" ]]; then
      role=$(echo "$status_json" | grep -o '"role":"[^"]*"' | head -n1 | cut -d'"' -f4)
      if [[ "$role" == "leader" ]]; then
        echo "$url"
        return 0
      fi
    fi
  done
  echo "${NODES[0]}"
}

echo "=== 1. Baseline & Client Writes ==="
sleep 1
LEADER=$(find_leader)
echo "Active leader: $LEADER"
for i in 1 2 3 4; do
  send_write "$LEADER" "{\"event_id\":\"base-evt-$i\",\"client_id\":\"c1\",\"request_id\":\"base-req-$i\",\"sector\":\"cryo-a\",\"to_state\":\"RAMP\"}" >/dev/null
done

echo "=== 2. Fault 1: Kill Leader ==="
LEADER=$(find_leader)
post_fault "$LEADER" '{"type":"kill_leader","scenario_tag":"fault-1-kill-leader"}' >/dev/null
sleep 1
NEW_LEADER=$(find_leader)
echo "New leader after failover: $NEW_LEADER"
curl -sf "${NEW_LEADER}/status" > "${OUT_DIR}/after-kill-leader.json"

echo "=== 3. Fault 2: Partition & Heal ==="
post_fault "$NEW_LEADER" '{"type":"partition","group_a":["node-1","node-2"],"group_b":["node-3","node-4"],"scenario_tag":"fault-2-partition"}' >/dev/null
sleep 0.5
post_fault "$NEW_LEADER" '{"type":"heal_partition","scenario_tag":"fault-2-heal"}' >/dev/null
sleep 0.5
curl -sf "${NEW_LEADER}/status" > "${OUT_DIR}/after-partition-heal.json"

echo "=== 4. Fault 3: Clock Skew (+6000ms on node-3) ==="
post_fault "http://localhost:8083" '{"type":"skew_clock","target_node_id":"node-3","skew_ms":6000,"scenario_tag":"fault-3-clock-skew"}' >/dev/null
sleep 0.5
curl -sf "http://localhost:8083/status" > "${OUT_DIR}/after-clock-skew.json"
post_fault "http://localhost:8083" '{"type":"skew_clock","target_node_id":"node-3","skew_ms":0,"scenario_tag":"reset-skew"}' >/dev/null

echo "=== 5. Fault 4: Restart Node & Catch-Up ==="
post_fault "http://localhost:8084" '{"type":"restart_node","target_node_id":"node-4","scenario_tag":"fault-4-restart"}' >/dev/null
sleep 0.5
curl -sf "http://localhost:8084/status" > "${OUT_DIR}/after-restart.json"

echo "=== 6. Fault 5: Concurrent Conflicting Writes ==="
LEADER=$(find_leader)
send_write "$LEADER" '{"event_id":"conf-1","client_id":"client-a","request_id":"req-conf-a","sector":"beamline-1","to_state":"BEAM_READY"}' &
send_write "$LEADER" '{"event_id":"conf-2","client_id":"client-b","request_id":"req-conf-b","sector":"beamline-1","to_state":"TRIP"}' &
wait
sleep 0.5
curl -sf "${LEADER}/logs?since_seq=0&limit=200" > "${OUT_DIR}/final-logs.json"

echo "Done. Artifacts saved in ${OUT_DIR}/"