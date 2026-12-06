class HlcTimestamp {
  final int ptMs;
  final int logical;

  const HlcTimestamp({required this.ptMs, required this.logical});

  int compareTo(HlcTimestamp other) {
    if (ptMs != other.ptMs) return ptMs.compareTo(other.ptMs);
    return logical.compareTo(other.logical);
  }

  String formatShort() => '$ptMs.$logical';

  factory HlcTimestamp.fromJson(Map<String, dynamic> json) => HlcTimestamp(
        ptMs: (json['pt_ms'] as num?)?.toInt() ?? 0,
        logical: (json['logical'] as num?)?.toInt() ?? 0,
      );
}

class LogEntry {
  final int seq;
  final int term;
  final String eventId;
  final String clientId;
  final String requestId;
  final String kind;
  final String sector;
  final String fromState;
  final String toState;
  final String message;
  final bool committed;
  final String conflictOutcome;
  final int wallMs;
  final HlcTimestamp hlc;
  final Map<String, int> vectorClock;
  final String sourceNode;
  final List<String> targetNodes;

  const LogEntry({
    required this.seq,
    required this.term,
    required this.eventId,
    required this.clientId,
    required this.requestId,
    required this.kind,
    required this.sector,
    required this.fromState,
    required this.toState,
    required this.message,
    required this.committed,
    required this.conflictOutcome,
    required this.wallMs,
    required this.hlc,
    required this.vectorClock,
    this.sourceNode = 'node-1',
    this.targetNodes = const [],
  });

  factory LogEntry.fromJson(Map<String, dynamic> json) {
    final vcRaw = (json['vector_clock'] as Map<String, dynamic>?) ?? {};
    final targetsRaw = (json['target_nodes'] as List<dynamic>?) ?? const [];
    return LogEntry(
      seq: (json['seq'] as num?)?.toInt() ?? 0,
      term: (json['term'] as num?)?.toInt() ?? 0,
      eventId: json['event_id'] as String? ?? '',
      clientId: json['client_id'] as String? ?? '',
      requestId: json['request_id'] as String? ?? '',
      kind: json['kind'] as String? ?? 'STATE_TRANSITION',
      sector: json['sector'] as String? ?? 'beamline-1',
      fromState: json['from_state'] as String? ?? '',
      toState: json['to_state'] as String? ?? '',
      message: json['message'] as String? ?? '',
      committed: json['committed'] as bool? ?? false,
      conflictOutcome: json['conflict_outcome'] as String? ?? 'APPLIED',
      wallMs: (json['wall_ms'] as num?)?.toInt() ?? 0,
      hlc: HlcTimestamp.fromJson(
        (json['hlc'] as Map<String, dynamic>?) ?? const {},
      ),
      vectorClock: vcRaw.map((k, v) => MapEntry(k, (v as num).toInt())),
      sourceNode: json['source_node'] as String? ?? 'node-1',
      targetNodes: targetsRaw.map((e) => e.toString()).toList(),
    );
  }
}
