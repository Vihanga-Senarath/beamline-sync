enum FaultType {
  killLeader('kill_leader', '1. Kill Leader'),
  partition('partition', '2. Partition'),
  healPartition('heal_partition', 'Heal Partition'),
  skewClock('skew_clock', '3. Skew Clock'),
  restartNode('restart_node', '4. Restart Node'),
  concurrentConflict('concurrent_conflict', '5. Concurrent Conflict'),
  resetCluster('reset_cluster', 'Reset Cluster');

  final String wireValue;
  final String label;
  const FaultType(this.wireValue, this.label);
}

class FaultCommand {
  final FaultType type;
  final String? targetNodeId;
  final int? skewMs;
  final String scenarioTag;

  const FaultCommand({
    required this.type,
    this.targetNodeId,
    this.skewMs,
    this.scenarioTag = '',
  });

  Map<String, dynamic> toJson() => {
        'type': type.wireValue,
        if (targetNodeId != null) 'target_node_id': targetNodeId,
        if (skewMs != null) 'skew_ms': skewMs,
        'scenario_tag': scenarioTag.isNotEmpty ? scenarioTag : type.wireValue,
      };
}

class FaultResponse {
  final bool accepted;
  final String faultId;
  final String type;
  final int issuedAtWallMs;
  final String details;

  const FaultResponse({
    required this.accepted,
    required this.faultId,
    required this.type,
    required this.issuedAtWallMs,
    required this.details,
  });

  factory FaultResponse.fromJson(Map<String, dynamic> json) => FaultResponse(
        accepted: json['accepted'] as bool? ?? false,
        faultId: json['fault_id'] as String? ?? '',
        type: json['type'] as String? ?? '',
        issuedAtWallMs: (json['issued_at_wall_ms'] as num?)?.toInt() ?? 0,
        details: json['details'] as String? ?? '',
      );
}
