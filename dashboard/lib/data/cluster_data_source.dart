import '../models/fault_command.dart';
import '../models/log_entry.dart';
import '../models/node_status.dart';

abstract class ClusterDataSource {
  Future<List<NodeStatus>> pollAllStatuses();
  Future<List<LogEntry>> fetchLogs({int sinceSeq = 0, int limit = 200});
  Future<FaultResponse> injectFault(FaultCommand command);
}
