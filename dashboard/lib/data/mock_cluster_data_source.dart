import 'dart:math';
import '../models/fault_command.dart';
import '../models/log_entry.dart';
import '../models/node_status.dart';
import 'cluster_data_source.dart';

class MockClusterDataSource implements ClusterDataSource {
  static const List<String> nodeIds = ['node-1', 'node-2', 'node-3', 'node-4'];
  static const List<String> sectors = ['cryo-a', 'cryo-b', 'beamline-1'];

  final Random _rng = Random(2314);

  int _seq = 10;
  int _term = 1;
  String _leaderId = 'node-1';
  int _lastFailoverMs = 0;
  int _lastRecoveryMs = 0;
  int _orderingConflicts = 0;
  int _duplicateWritesPrevented = 1;
  int _lostWritesCount = 0;

  final Map<String, bool> _alive = {
    'node-1': true,
    'node-2': true,
    'node-3': true,
    'node-4': true,
  };
  final Map<String, int> _skewMs = {
    'node-1': 0,
    'node-2': 0,
    'node-3': 0,
    'node-4': 0,
  };
  final Map<String, List<String>> _partitionedPeers = {
    'node-1': [],
    'node-2': [],
    'node-3': [],
    'node-4': [],
  };
  final Map<String, String> _sectorStates = {
    'cryo-a': 'STANDBY',
    'cryo-b': 'STANDBY',
    'beamline-1': 'STANDBY',
  };
  final Map<String, int> _vc = {
    'node-1': 4,
    'node-2': 4,
    'node-3': 4,
    'node-4': 4,
  };

  final List<LogEntry> _logs = [];

  MockClusterDataSource() {
    _seedInitialLogs();
  }

  void _seedInitialLogs() {
    final now = DateTime.now().millisecondsSinceEpoch - 5000;
    _logs.addAll([
      LogEntry(
        seq: 1,
        term: 1,
        eventId: 'evt-init-1',
        clientId: 'sys',
        requestId: 'req-init-1',
        kind: 'STATE_TRANSITION',
        sector: 'cryo-a',
        fromState: 'INIT',
        toState: 'STANDBY',
        message: 'Sector cryo-a initialized to STANDBY',
        committed: true,
        conflictOutcome: 'APPLIED',
        wallMs: now,
        hlc: HlcTimestamp(ptMs: now, logical: 0),
        vectorClock: {'node-1': 1, 'node-2': 1, 'node-3': 1, 'node-4': 1},
      ),
      LogEntry(
        seq: 2,
        term: 1,
        eventId: 'evt-init-2',
        clientId: 'sys',
        requestId: 'req-init-2',
        kind: 'STATE_TRANSITION',
        sector: 'beamline-1',
        fromState: 'INIT',
        toState: 'STANDBY',
        message: 'Sector beamline-1 initialized to STANDBY',
        committed: true,
        conflictOutcome: 'APPLIED',
        wallMs: now + 400,
        hlc: HlcTimestamp(ptMs: now + 400, logical: 1),
        vectorClock: {'node-1': 2, 'node-2': 2, 'node-3': 2, 'node-4': 2},
      ),
    ]);
    _seq = 2;
  }

  String _nextState(String current, {bool trip = false}) {
    if (trip) return 'TRIP';
    switch (current) {
      case 'STANDBY':
        return 'RAMP';
      case 'RAMP':
        return 'BEAM_READY';
      case 'BEAM_READY':
        return 'STANDBY';
      case 'TRIP':
        return 'STANDBY';
      default:
        return 'STANDBY';
    }
  }

  LogEntry _appendEntry({
    required String clientId,
    required String requestId,
    required String kind,
    required String sector,
    required String fromState,
    required String toState,
    required String message,
    required String conflictOutcome,
    required bool committed,
    String? sourceNodeOverride,
    List<String>? targetNodesOverride,
    int? wallOverrideMs,
    int? hlcPtOverrideMs,
  }) {
    _seq += 1;
    final realWall = DateTime.now().millisecondsSinceEpoch;
    final origin = sourceNodeOverride ??
        (_leaderId.isNotEmpty
            ? _leaderId
            : nodeIds.firstWhere((id) => _alive[id] == true,
                orElse: () => 'node-1'));
    final actorSkew = _skewMs[origin] ?? 0;
    final wall = wallOverrideMs ?? (realWall + actorSkew);
    final prevHlc = _logs.isNotEmpty
        ? _logs.last.hlc
        : HlcTimestamp(ptMs: wall, logical: 0);
    final pt = max(wall, hlcPtOverrideMs ?? prevHlc.ptMs);
    final logical = pt == prevHlc.ptMs ? prevHlc.logical + 1 : 0;

    final blocked = _partitionedPeers[origin] ?? const [];
    final targets = targetNodesOverride ??
        nodeIds
            .where((id) =>
                id != origin && _alive[id] == true && !blocked.contains(id))
            .toList();

    for (final id in nodeIds) {
      if (_alive[id] == true) {
        _vc[id] = (_vc[id] ?? 0) + (id == origin ? 2 : 1);
      }
    }

    final entry = LogEntry(
      seq: _seq,
      term: _term,
      eventId: 'evt-$_seq-${_rng.nextInt(899) + 100}',
      clientId: clientId,
      requestId: requestId,
      kind: kind,
      sector: sector,
      fromState: fromState,
      toState: toState,
      message: message,
      committed: committed,
      conflictOutcome: conflictOutcome,
      wallMs: wall,
      hlc: HlcTimestamp(ptMs: pt, logical: logical),
      vectorClock: Map<String, int>.from(_vc),
      sourceNode: origin,
      targetNodes: targets,
    );
    _logs.add(entry);
    return entry;
  }

  void _stepSimulation() {
    final aliveNodes = nodeIds.where((id) => _alive[id] == true).toList();
    if (aliveNodes.isEmpty) return;

    final leaderAlive = _leaderId.isNotEmpty &&
        _alive[_leaderId] == true &&
        (_partitionedPeers[_leaderId]?.length ?? 0) < 2;
    if (!leaderAlive && aliveNodes.length >= 2) {
      _term += 1;
      _leaderId = aliveNodes.first;
      _lastFailoverMs = 280 + _rng.nextInt(220);
      _appendEntry(
        clientId: 'consensus',
        requestId: 'req-term-$_term',
        kind: 'LEADER_ELECTION',
        sector: 'beamline-1',
        fromState: 'CANDIDATE',
        toState: 'LEADER',
        message: '$_leaderId elected leader in term $_term',
        conflictOutcome: 'APPLIED',
        committed: true,
      );
    }

    if (aliveNodes.length >= 2 && _rng.nextDouble() < 0.45) {
      final sector = sectors[_rng.nextInt(sectors.length)];
      final prev = _sectorStates[sector] ?? 'STANDBY';
      final next = _nextState(prev);
      _sectorStates[sector] = next;
      _appendEntry(
        clientId: 'client-1',
        requestId: 'req-$_seq',
        kind: 'STATE_TRANSITION',
        sector: sector,
        fromState: prev,
        toState: next,
        message: 'Sector $sector transitioned $prev -> $next',
        conflictOutcome: 'APPLIED',
        committed: true,
      );
    }
  }

  @override
  Future<List<NodeStatus>> pollAllStatuses() async {
    _stepSimulation();
    final now = DateTime.now().millisecondsSinceEpoch;

    return nodeIds.map((id) {
      final isAlive = _alive[id] ?? false;
      if (!isAlive) {
        return NodeStatus.unreachable(id, now);
      }
      final skew = _skewMs[id] ?? 0;
      final peersBlocked = _partitionedPeers[id] ?? const [];
      final isLeader = id == _leaderId && peersBlocked.length < 2;
      final role = isLeader
          ? 'leader'
          : (peersBlocked.length >= 2 ? 'candidate' : 'follower');
      final lag = id == _leaderId ? 0 : (peersBlocked.isNotEmpty ? 3 : 0);
      final commitIdx = max(1, _seq - lag);

      final phys = now + skew;
      final hlcPt = max(phys, _logs.isNotEmpty ? _logs.last.hlc.ptMs : phys);

      return NodeStatus(
        nodeId: id,
        reachable: true,
        observedAtWallMs: now,
        consensus: ConsensusStatus(
          role: role,
          term: _term,
          leaderId: _leaderId,
          commitIndex: commitIdx,
          lastApplied: commitIdx,
          lastHeartbeatAgeMs:
              isLeader ? 10 : (peersBlocked.isNotEmpty ? 420 : 25),
        ),
        time: TimeStatus(
          clockType: 'hlc',
          physicalMs: phys,
          configuredSkewMs: skew,
          hlcPtMs: hlcPt,
          hlcLogical: _seq % 8,
          clockSyncOffsetMs: skew.toDouble(),
          orderingConflictsDetected: _orderingConflicts,
        ),
        replication: ReplicationStatus(
          strategy: 'leader-quorum',
          consistency: 'linearizable-read',
          sectorStates: Map<String, String>.from(_sectorStates),
          partitionedPeers: List<String>.from(peersBlocked),
          duplicateWritesPrevented: _duplicateWritesPrevented,
          lostWritesCount: _lostWritesCount,
        ),
        faultState: FaultStateStatus(
          isolated: peersBlocked.isNotEmpty,
          paused: false,
          activeSkewMs: skew,
          lastFailoverMs: _lastFailoverMs,
          lastRecoveryMs: _lastRecoveryMs,
        ),
      );
    }).toList();
  }

  @override
  Future<List<LogEntry>> fetchLogs({int sinceSeq = 0, int limit = 200}) async {
    final filtered = _logs.where((e) => e.seq > sinceSeq).toList();
    if (filtered.length <= limit) return filtered;
    return filtered.sublist(filtered.length - limit);
  }

  @override
  Future<FaultResponse> injectFault(FaultCommand command) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final target = command.targetNodeId ?? 'node-1';

    switch (command.type) {
      case FaultType.killLeader:
        final victim = _alive[_leaderId] == true ? _leaderId : target;
        _alive[victim] = false;
        _leaderId = '';
        _appendEntry(
          clientId: 'fault-injector',
          requestId: 'req-flt-$_seq',
          kind: 'FAULT_INJECTED',
          sector: 'beamline-1',
          fromState: 'LEADER',
          toState: 'STOPPED',
          message: 'Killed leader $victim; awaiting quorum failover',
          conflictOutcome: 'APPLIED',
          committed: true,
        );
        return FaultResponse(
          accepted: true,
          faultId: 'flt-$_seq',
          type: command.type.wireValue,
          issuedAtWallMs: now,
          details: 'Stopped leader $victim',
        );

      case FaultType.partition:
        final groupA = ['node-1', 'node-2'];
        final groupB = ['node-3', 'node-4'];
        for (final a in groupA) {
          _partitionedPeers[a] = List<String>.from(groupB);
        }
        for (final b in groupB) {
          _partitionedPeers[b] = List<String>.from(groupA);
        }
        _appendEntry(
          clientId: 'fault-injector',
          requestId: 'req-flt-$_seq',
          kind: 'FAULT_INJECTED',
          sector: 'cryo-a',
          fromState: 'CONNECTED',
          toState: 'PARTITIONED',
          message: 'Split sim_net into [node-1,node-2] vs [node-3,node-4]',
          conflictOutcome: 'APPLIED',
          committed: true,
        );
        return FaultResponse(
          accepted: true,
          faultId: 'flt-$_seq',
          type: command.type.wireValue,
          issuedAtWallMs: now,
          details: 'Partitioned {node-1,node-2} from {node-3,node-4}',
        );

      case FaultType.healPartition:
        for (final id in nodeIds) {
          _partitionedPeers[id] = [];
        }
        _lastRecoveryMs = 190 + _rng.nextInt(140);
        _appendEntry(
          clientId: 'fault-injector',
          requestId: 'req-flt-$_seq',
          kind: 'FAULT_HEALED',
          sector: 'cryo-a',
          fromState: 'PARTITIONED',
          toState: 'CONNECTED',
          message: 'Healed sim_net partition and reconciled logs',
          conflictOutcome: 'APPLIED',
          committed: true,
        );
        return FaultResponse(
          accepted: true,
          faultId: 'flt-$_seq',
          type: command.type.wireValue,
          issuedAtWallMs: now,
          details: 'Healed partition across all nodes',
        );

      case FaultType.skewClock:
        final skew = command.skewMs ?? 6000;
        _skewMs[target] = skew;
        _orderingConflicts += 1;
        _appendEntry(
          clientId: 'client-2',
          requestId: 'req-skew-$_seq',
          kind: 'STATE_TRANSITION',
          sector: 'cryo-b',
          fromState: _sectorStates['cryo-b'] ?? 'STANDBY',
          toState: 'RAMP',
          message:
              'Write on $target with ${skew}ms clock skew (HLC preserves causal order)',
          conflictOutcome: 'HLC_ORDERED',
          committed: true,
          wallOverrideMs: now - 3500,
          hlcPtOverrideMs: now + skew,
        );
        _sectorStates['cryo-b'] = 'RAMP';
        return FaultResponse(
          accepted: true,
          faultId: 'flt-$_seq',
          type: command.type.wireValue,
          issuedAtWallMs: now,
          details: 'Set ${skew}ms clock skew on $target',
        );

      case FaultType.restartNode:
        final downNode = nodeIds.firstWhere(
          (id) => _alive[id] == false,
          orElse: () => target,
        );
        _alive[downNode] = true;
        _lastRecoveryMs = 240 + _rng.nextInt(180);
        _appendEntry(
          clientId: 'fault-injector',
          requestId: 'req-flt-$_seq',
          kind: 'NODE_RESTARTED',
          sector: 'beamline-1',
          fromState: 'STOPPED',
          toState: 'CATCH_UP',
          message:
              'Restarted $downNode; caught up to commit_index=$_seq in ${_lastRecoveryMs}ms',
          conflictOutcome: 'APPLIED',
          committed: true,
        );
        return FaultResponse(
          accepted: true,
          faultId: 'flt-$_seq',
          type: command.type.wireValue,
          issuedAtWallMs: now,
          details: 'Restarted $downNode (${_lastRecoveryMs}ms catch-up)',
        );

      case FaultType.concurrentConflict:
        const sector = 'beamline-1';
        final prev = _sectorStates[sector] ?? 'STANDBY';
        _sectorStates[sector] = 'TRIP';
        _duplicateWritesPrevented += 1;
        _appendEntry(
          clientId: 'client-1',
          requestId: 'req-c1-$_seq',
          kind: 'STATE_TRANSITION',
          sector: sector,
          fromState: prev,
          toState: 'BEAM_READY',
          message:
              'Concurrent write from client-1 ($prev -> BEAM_READY) superseded by TRIP',
          conflictOutcome: 'SUPERSEDED',
          committed: false,
        );
        _appendEntry(
          clientId: 'client-2',
          requestId: 'req-c2-$_seq',
          kind: 'STATE_TRANSITION',
          sector: sector,
          fromState: prev,
          toState: 'TRIP',
          message:
              'Concurrent conflicting write from client-2 ($prev -> TRIP) won by HLC/term',
          conflictOutcome: 'RESOLVED_WINNER',
          committed: true,
        );
        return FaultResponse(
          accepted: true,
          faultId: 'flt-$_seq',
          type: command.type.wireValue,
          issuedAtWallMs: now,
          details: 'Resolved concurrent conflict on $sector (winner: TRIP)',
        );

      case FaultType.resetCluster:
        for (final id in nodeIds) {
          _alive[id] = true;
          _skewMs[id] = 0;
          _partitionedPeers[id] = [];
        }
        _term = 1;
        _leaderId = 'node-1';
        _orderingConflicts = 0;
        _duplicateWritesPrevented = 0;
        _lostWritesCount = 0;
        _lastFailoverMs = 0;
        _lastRecoveryMs = 0;
        _sectorStates.updateAll((_, __) => 'STANDBY');
        _logs.clear();
        _seedInitialLogs();
        return FaultResponse(
          accepted: true,
          faultId: 'flt-reset',
          type: command.type.wireValue,
          issuedAtWallMs: now,
          details: 'Reset simulated cluster to baseline',
        );
    }
  }
}
