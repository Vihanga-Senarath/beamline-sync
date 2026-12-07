class ConsensusStatus {
  final String role; // leader | follower | candidate | unknown
  final int term;
  final String leaderId;
  final int commitIndex;
  final int lastApplied;
  final int lastHeartbeatAgeMs;

  const ConsensusStatus({
    required this.role,
    required this.term,
    required this.leaderId,
    required this.commitIndex,
    required this.lastApplied,
    required this.lastHeartbeatAgeMs,
  });

  factory ConsensusStatus.fromJson(Map<String, dynamic> json) =>
      ConsensusStatus(
        role: json['role'] as String? ?? 'unknown',
        term: (json['term'] as num?)?.toInt() ?? 0,
        leaderId: json['leader_id'] as String? ?? '',
        commitIndex: (json['commit_index'] as num?)?.toInt() ?? 0,
        lastApplied: (json['last_applied'] as num?)?.toInt() ?? 0,
        lastHeartbeatAgeMs:
            (json['last_heartbeat_age_ms'] as num?)?.toInt() ?? 0,
      );
}

class TimeStatus {
  final String clockType;
  final int physicalMs;
  final int configuredSkewMs;
  final int hlcPtMs;
  final int hlcLogical;
  final double clockSyncOffsetMs;
  final int orderingConflictsDetected;

  const TimeStatus({
    required this.clockType,
    required this.physicalMs,
    required this.configuredSkewMs,
    required this.hlcPtMs,
    required this.hlcLogical,
    required this.clockSyncOffsetMs,
    required this.orderingConflictsDetected,
  });

  factory TimeStatus.fromJson(Map<String, dynamic> json) => TimeStatus(
        clockType: json['clock_type'] as String? ?? 'hlc',
        physicalMs: (json['physical_ms'] as num?)?.toInt() ?? 0,
        configuredSkewMs: (json['configured_skew_ms'] as num?)?.toInt() ?? 0,
        hlcPtMs: (json['hlc_pt_ms'] as num?)?.toInt() ?? 0,
        hlcLogical: (json['hlc_logical'] as num?)?.toInt() ?? 0,
        clockSyncOffsetMs:
            (json['clock_sync_offset_ms'] as num?)?.toDouble() ?? 0.0,
        orderingConflictsDetected:
            (json['ordering_conflicts_detected'] as num?)?.toInt() ?? 0,
      );
}

class ReplicationStatus {
  final String strategy;
  final String consistency;
  final Map<String, String> sectorStates;
  final List<String> partitionedPeers;
  final int duplicateWritesPrevented;
  final int lostWritesCount;

  const ReplicationStatus({
    required this.strategy,
    required this.consistency,
    required this.sectorStates,
    required this.partitionedPeers,
    required this.duplicateWritesPrevented,
    required this.lostWritesCount,
  });

  factory ReplicationStatus.fromJson(Map<String, dynamic> json) {
    final sectorsRaw = (json['sector_states'] as Map<String, dynamic>?) ?? {};
    final peersRaw = (json['partitioned_peers'] as List<dynamic>?) ?? const [];
    return ReplicationStatus(
      strategy: json['strategy'] as String? ?? 'leader-quorum',
      consistency: json['consistency'] as String? ?? 'linearizable-read',
      sectorStates: sectorsRaw.map((k, v) => MapEntry(k, v.toString())),
      partitionedPeers: peersRaw.map((e) => e.toString()).toList(),
      duplicateWritesPrevented:
          (json['duplicate_writes_prevented'] as num?)?.toInt() ?? 0,
      lostWritesCount: (json['lost_writes_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class FaultStateStatus {
  final bool isolated;
  final bool paused;
  final int activeSkewMs;
  final int lastFailoverMs;
  final int lastRecoveryMs;

  const FaultStateStatus({
    required this.isolated,
    required this.paused,
    required this.activeSkewMs,
    required this.lastFailoverMs,
    required this.lastRecoveryMs,
  });

  factory FaultStateStatus.fromJson(Map<String, dynamic> json) =>
      FaultStateStatus(
        isolated: json['isolated'] as bool? ?? false,
        paused: json['paused'] as bool? ?? false,
        activeSkewMs: (json['active_skew_ms'] as num?)?.toInt() ?? 0,
        lastFailoverMs: (json['last_failover_ms'] as num?)?.toInt() ?? 0,
        lastRecoveryMs: (json['last_recovery_ms'] as num?)?.toInt() ?? 0,
      );
}

class NodeStatus {
  final String nodeId;
  final bool reachable;
  final int observedAtWallMs;
  final ConsensusStatus consensus;
  final TimeStatus time;
  final ReplicationStatus replication;
  final FaultStateStatus faultState;

  const NodeStatus({
    required this.nodeId,
    required this.reachable,
    required this.observedAtWallMs,
    required this.consensus,
    required this.time,
    required this.replication,
    required this.faultState,
  });

  factory NodeStatus.unreachable(String nodeId, int wallMs) => NodeStatus(
        nodeId: nodeId,
        reachable: false,
        observedAtWallMs: wallMs,
        consensus: const ConsensusStatus(
          role: 'unknown',
          term: 0,
          leaderId: '',
          commitIndex: 0,
          lastApplied: 0,
          lastHeartbeatAgeMs: 0,
        ),
        time: TimeStatus(
          clockType: 'hlc',
          physicalMs: wallMs,
          configuredSkewMs: 0,
          hlcPtMs: wallMs,
          hlcLogical: 0,
          clockSyncOffsetMs: 0,
          orderingConflictsDetected: 0,
        ),
        replication: const ReplicationStatus(
          strategy: 'leader-quorum',
          consistency: 'linearizable-read',
          sectorStates: {},
          partitionedPeers: [],
          duplicateWritesPrevented: 0,
          lostWritesCount: 0,
        ),
        faultState: const FaultStateStatus(
          isolated: false,
          paused: true,
          activeSkewMs: 0,
          lastFailoverMs: 0,
          lastRecoveryMs: 0,
        ),
      );

  factory NodeStatus.fromJson(Map<String, dynamic> json) => NodeStatus(
        nodeId: json['node_id'] as String? ?? 'unknown',
        reachable: json['reachable'] as bool? ?? true,
        observedAtWallMs: (json['observed_at_wall_ms'] as num?)?.toInt() ?? 0,
        consensus: ConsensusStatus.fromJson(
          (json['consensus'] as Map<String, dynamic>?) ?? const {},
        ),
        time: TimeStatus.fromJson(
          (json['time'] as Map<String, dynamic>?) ?? const {},
        ),
        replication: ReplicationStatus.fromJson(
          (json['replication'] as Map<String, dynamic>?) ?? const {},
        ),
        faultState: FaultStateStatus.fromJson(
          (json['fault_state'] as Map<String, dynamic>?) ?? const {},
        ),
      );
}
