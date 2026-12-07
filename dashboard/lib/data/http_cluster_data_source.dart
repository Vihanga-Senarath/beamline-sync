import 'dart:convert';
import 'package:http/http.dart' as http;

import '../models/fault_command.dart';
import '../models/log_entry.dart';
import '../models/node_status.dart';
import 'cluster_data_source.dart';

class HttpClusterDataSource implements ClusterDataSource {
  final Map<String, String> nodeBaseUrls;
  final http.Client _client;
  List<NodeStatus> _lastStatuses = const [];

  HttpClusterDataSource({
    required this.nodeBaseUrls,
    http.Client? client,
  }) : _client = client ?? http.Client();

  @override
  Future<List<NodeStatus>> pollAllStatuses() async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final futures = nodeBaseUrls.entries.map((entry) async {
      try {
        final res = await _client
            .get(Uri.parse('${entry.value}/status'))
            .timeout(const Duration(milliseconds: 800));
        if (res.statusCode == 200) {
          return NodeStatus.fromJson(
            jsonDecode(res.body) as Map<String, dynamic>,
          );
        }
        return NodeStatus.unreachable(entry.key, now);
      } catch (_) {
        return NodeStatus.unreachable(entry.key, now);
      }
    });
    final statuses = await Future.wait(futures);
    _lastStatuses = statuses;
    return statuses;
  }

  String _resolveTargetUrl(FaultCommand command) {
    final explicitTarget = command.targetNodeId;
    if (explicitTarget != null && nodeBaseUrls.containsKey(explicitTarget)) {
      return nodeBaseUrls[explicitTarget]!;
    }

    for (final st in _lastStatuses) {
      if (st.reachable &&
          st.consensus.role.toLowerCase() == 'leader' &&
          nodeBaseUrls.containsKey(st.nodeId)) {
        return nodeBaseUrls[st.nodeId]!;
      }
    }

    for (final st in _lastStatuses) {
      final leaderId = st.consensus.leaderId;
      if (st.reachable &&
          leaderId.isNotEmpty &&
          nodeBaseUrls.containsKey(leaderId)) {
        return nodeBaseUrls[leaderId]!;
      }
    }

    return nodeBaseUrls.values.first;
  }

  @override
  Future<List<LogEntry>> fetchLogs({int sinceSeq = 0, int limit = 200}) async {
    for (final baseUrl in nodeBaseUrls.values) {
      try {
        final uri = Uri.parse('$baseUrl/logs?since_seq=$sinceSeq&limit=$limit');
        final res = await _client.get(uri).timeout(const Duration(seconds: 1));
        if (res.statusCode == 200) {
          final decoded = jsonDecode(res.body) as Map<String, dynamic>;
          final rawEntries = (decoded['entries'] as List<dynamic>?) ?? const [];
          return rawEntries
              .map((e) => LogEntry.fromJson(e as Map<String, dynamic>))
              .toList();
        }
      } catch (_) {
        // Try the next reachable node.
      }
    }
    return const [];
  }

  @override
  Future<FaultResponse> injectFault(FaultCommand command) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final targetUrl = _resolveTargetUrl(command);

    try {
      final res = await _client
          .post(
            Uri.parse('$targetUrl/fault'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(command.toJson()),
          )
          .timeout(const Duration(seconds: 2));

      if (res.statusCode == 200 || res.statusCode == 202) {
        return FaultResponse.fromJson(
          jsonDecode(res.body) as Map<String, dynamic>,
        );
      }
      return FaultResponse(
        accepted: false,
        faultId: '',
        type: command.type.wireValue,
        issuedAtWallMs: now,
        details: 'HTTP ${res.statusCode}: ${res.body}',
      );
    } catch (e) {
      return FaultResponse(
        accepted: false,
        faultId: '',
        type: command.type.wireValue,
        issuedAtWallMs: now,
        details: 'Request failed: $e',
      );
    }
  }
}
