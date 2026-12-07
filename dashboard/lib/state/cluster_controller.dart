import 'dart:async';
import 'package:flutter/foundation.dart';
import '../data/cluster_data_source.dart';
import '../models/fault_command.dart';
import '../models/node_status.dart';
import '../models/timeline_event.dart';
import '../models/log_entry.dart';

enum TimelineSortMode { hlcOrder, wallOrder }

class ClusterController extends ChangeNotifier {
  final ClusterDataSource dataSource;
  final Duration pollInterval;

  Timer? _timer;
  bool pollingEnabled = true;
  String? selectedNodeFilter;
  String? selectedSectorFilter;
  TimelineSortMode sortMode = TimelineSortMode.hlcOrder;

  List<NodeStatus> statuses = const [];
  List<LogEntry> rawLogs = const [];
  String lastBannerMessage = 'Mock cluster initialized (healthy baseline)';

  ClusterController({
    required this.dataSource,
    this.pollInterval = const Duration(milliseconds: 900),
  }) {
    refreshNow();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(pollInterval, (_) {
      if (pollingEnabled) {
        refreshNow();
      }
    });
  }

  Future<void> refreshNow() async {
    final nextStatuses = await dataSource.pollAllStatuses();
    final nextLogs = await dataSource.fetchLogs(sinceSeq: 0, limit: 200);
    statuses = nextStatuses;
    rawLogs = nextLogs;
    notifyListeners();
  }

  Future<void> sendFault(FaultCommand command) async {
    final resp = await dataSource.injectFault(command);
    lastBannerMessage = resp.accepted
        ? '[${resp.type}] ${resp.details}'
        : 'Fault rejected: ${resp.details}';
    await refreshNow();
  }

  void togglePolling() {
    pollingEnabled = !pollingEnabled;
    notifyListeners();
  }

  void setNodeFilter(String? nodeId) {
    selectedNodeFilter = nodeId;
    notifyListeners();
  }

  void setSectorFilter(String? sector) {
    selectedSectorFilter = sector;
    notifyListeners();
  }

  void setSortMode(TimelineSortMode mode) {
    sortMode = mode;
    notifyListeners();
  }

  String get activeLeaderId {
    for (final s in statuses) {
      if (s.reachable && s.consensus.role == 'leader') return s.nodeId;
    }
    return 'NONE (FAILOVER / QUORUM)';
  }

  int get currentTerm {
    var maxTerm = 0;
    for (final s in statuses) {
      if (s.reachable && s.consensus.term > maxTerm) {
        maxTerm = s.consensus.term;
      }
    }
    return maxTerm;
  }

  int get maxCommitIndex {
    var maxCommit = 0;
    for (final s in statuses) {
      if (s.reachable && s.consensus.commitIndex > maxCommit) {
        maxCommit = s.consensus.commitIndex;
      }
    }
    return maxCommit;
  }

  int get totalOrderingConflicts {
    var total = 0;
    for (final s in statuses) {
      if (s.reachable) {
        total = total > s.time.orderingConflictsDetected
            ? total
            : s.time.orderingConflictsDetected;
      }
    }
    return total;
  }

  int get duplicateWritesPrevented {
    var total = 0;
    for (final s in statuses) {
      if (s.reachable && s.replication.duplicateWritesPrevented > total) {
        total = s.replication.duplicateWritesPrevented;
      }
    }
    return total;
  }

  int get latestFailoverMs {
    var val = 0;
    for (final s in statuses) {
      if (s.reachable && s.faultState.lastFailoverMs > val) {
        val = s.faultState.lastFailoverMs;
      }
    }
    return val;
  }

  int get latestRecoveryMs {
    var val = 0;
    for (final s in statuses) {
      if (s.reachable && s.faultState.lastRecoveryMs > val) {
        val = s.faultState.lastRecoveryMs;
      }
    }
    return val;
  }

  List<TimelineEvent> get mergedTimeline {
    final byEventId = <String, LogEntry>{};
    for (final entry in rawLogs) {
      final key = entry.eventId.isNotEmpty ? entry.eventId : 'seq-${entry.seq}';
      byEventId[key] = entry;
    }

    final entries = byEventId.values.where((e) {
      if (selectedSectorFilter != null && e.sector != selectedSectorFilter) {
        return false;
      }
      if (selectedNodeFilter != null) {
        final vcCount = e.vectorClock[selectedNodeFilter] ?? 0;
        if (vcCount == 0 && e.clientId != selectedNodeFilter) {
          return false;
        }
      }
      return true;
    }).toList();

    entries.sort((a, b) {
      if (sortMode == TimelineSortMode.wallOrder) {
        final w = a.wallMs.compareTo(b.wallMs);
        return w != 0 ? w : a.seq.compareTo(b.seq);
      }
      final h = a.hlc.compareTo(b.hlc);
      return h != 0 ? h : a.seq.compareTo(b.seq);
    });

    final reachableIds =
        statuses.where((s) => s.reachable).map((s) => s.nodeId).toList();

    return entries.map((e) {
      final mismatch = (e.hlc.ptMs - e.wallMs).abs() > 1500;
      return TimelineEvent(
        entry: e,
        seenOnNodes: reachableIds,
        hasWallVsHlcMismatch: mismatch,
      );
    }).toList();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
