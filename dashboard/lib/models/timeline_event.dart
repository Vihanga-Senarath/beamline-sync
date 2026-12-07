import 'log_entry.dart';

class TimelineEvent {
  final LogEntry entry;
  final List<String> seenOnNodes;
  final bool hasWallVsHlcMismatch;

  const TimelineEvent({
    required this.entry,
    required this.seenOnNodes,
    required this.hasWallVsHlcMismatch,
  });
}
