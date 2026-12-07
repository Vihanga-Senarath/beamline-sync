# BeamLine-Sync: Distributed Beamline & Cryo Sector Coordinator

CERN-inspired distributed state and fault-log coordinator managing sector operating states (`STANDBY`, `RAMP`, `BEAM_READY`, `TRIP`) and ordered telemetry/state-transition logs across a 4-node Go cluster on a Docker bridge network (`sim_net`), paired with a Flutter desktop observer and fault-injection dashboard.

## System Roles & Packages
1. **Time and Ordering (`node/internal/clock`)**: Hybrid Logical Clocks (HLC), clock skew simulation, ordering error detection, and overhead metrics.
2. **Consensus (`node/internal/consensus`)**: Leader election, term management, and log replication/agreement.
3. **Fault Tolerance (`node/internal/fault`)**: Heartbeats, failure detection, failover, node restart/catch-up, and recovery timing.
4. **Replication and Consistency (`node/internal/replication`)**: Sector state machine, quorum/consistency handling, concurrent conflict resolution, and duplicate/lost write tracking.

## Fault-Injection Scenarios
1. **Kill Leader**: Stop/pause the current leader while clients submit writes.
2. **Network Partition & Heal**: Split `sim_net` into majority and minority groups, then heal.
3. **Clock Skew**: Shift a node's clock by several seconds to observe ordering discrepancies.
4. **Node Restart & Catch-Up**: Restart a stopped node and measure state/log catch-up time.
5. **Concurrent Conflicting Writes**: Issue conflicting sector transitions concurrently from two clients.

## Quick Start (Planned)
- **Go tests**: `cd node && go test ./...`
- **Cluster**: `docker compose -f deploy/docker-compose.yml up --build`
- **Dashboard**: `cd dashboard && flutter run`

## Setup & Run (PowerShell)

### 1. Run Go Unit Tests
```powershell
cd C:\Users\LENOVO\Documents\beamline-sync\node
go test ./...
```

### 2. Start the 4-Node Cluster (`sim_net`)
```powershell
cd C:\Users\LENOVO\Documents\beamline-sync
docker compose -f deploy/docker-compose.yml up --build -d
```

### 3. Run Concurrent Client Writes
```powershell
docker compose -f deploy/docker-compose.yml --profile tools run --rm client
```

### 4. Run Fault Scenarios
```powershell
.\scripts\run-faults.ps1
```

### 5. Run the Flutter Dashboard
```powershell
cd C:\Users\LENOVO\Documents\beamline-sync\dashboard
flutter pub get
flutter run -d windows
```

## Project Structure
```
.
├── .github/
│   └── workflows/
│       └── ci.yml                 # Go unit tests (TDD) + Flutter analyze/test
├── docs/
│   ├── architecture.md            # 4 mechanisms, ports, HTTP contracts (/status, /logs, /fault)
│   └── fault-scenarios.md         # Step-by-step runbook & expected metrics for the 5 faults
├── node/                          # Go cluster node + concurrent client runner
│   ├── go.mod
│   ├── cmd/
│   │   ├── node/
│   │   │   └── main.go
│   │   └── client/
│   │       └── main.go
│   └── internal/
│       ├── config/                # Node IDs, peers, ports, skew/timeout settings
│       ├── clock/                 # Role 1: Time & ordering (HLC, vector/logical clocks, skew)
│       ├── consensus/             # Role 2: Leader election, terms, log agreement
│       ├── fault/                 # Role 3: Heartbeats, failure detection, failover, catch-up
│       ├── replication/           # Role 4: Quorum/state machine, conflicts, idempotency/dedup
│       ├── observer/              # HTTP control/observer server (/status, /logs, /fault)
│       └── metrics/               # Failover/recovery latency, ordering & write counters
├── dashboard/                     # Flutter desktop observer & fault controller
│   ├── pubspec.yaml
│   └── lib/
│       ├── main.dart
│       ├── models/
│       ├── data/
│       ├── state/
│       ├── widgets/
│       └── screens/
├── deploy/
│   ├── docker-compose.yml         # 4 Go nodes + client runner on sim_net bridge network
│   └── Dockerfile.node
├── scripts/
│   ├── run-faults.sh              # CLI fallback harness for all 5 fault scenarios + CSV/JSON export
│   └── reset-cluster.sh
├── .gitignore
└── README.md
```

## System Architecture

```mermaid
flowchart LR
  subgraph External["Clients & Observer"]
    Client["Client\n(POST /write)"]
    UI["Flutter Dashboard\n(GET /status, /logs\nPOST /fault)"]
  end

  subgraph Cluster["sim_net Cluster (node-1..node-4)"]
    Leader["Leader Node\n(observer + clock, consensus,\nfault, replication)"]
    Peers["Follower Nodes (x3)\n(observer + clock, consensus,\nfault, replication)"]
  end

  Client -->|"write sector state\n(cryo-a, cryo-b, beamline-1)"| Leader
  UI -->|"poll state & logs\ninject faults"| Leader
  UI -.->|"poll state & logs"| Peers
  Leader <-->|"heartbeats, votes,\nlog & state replication"| Peers
  ```