import 'package:material_ui/material_ui.dart';
import '../models/node_status.dart';
import '../theme/neumorphic_theme.dart';

class NodeGridPanel extends StatelessWidget {
  final List<NodeStatus> statuses;

  const NodeGridPanel({super.key, required this.statuses});

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: statuses.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 14,
        crossAxisSpacing: 14,
        childAspectRatio: 1.5,
      ),
      itemBuilder: (context, index) => _NodeCard(status: statuses[index]),
    );
  }
}

class _NodeCard extends StatelessWidget {
  final NodeStatus status;

  const _NodeCard({required this.status});

  Color _statusColor() {
    if (!status.reachable) return NeumorphicPalette.danger;
    if (status.consensus.role == 'leader') return NeumorphicPalette.success;
    if (status.faultState.isolated || status.time.configuredSkewMs != 0) {
      return NeumorphicPalette.warning;
    }
    return NeumorphicPalette.primaryBlue;
  }

  @override
  Widget build(BuildContext context) {
    final badgeColor = _statusColor();
    final isLeader = status.reachable && status.consensus.role == 'leader';
    final skew = status.time.configuredSkewMs;

    return NeuContainer(
      highlightBorder: isLeader,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                status.nodeId,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: NeumorphicPalette.textPrimary,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: badgeColor.withValues(alpha: 0.4)),
                ),
                child: Text(
                  status.reachable
                      ? status.consensus.role.toUpperCase()
                      : 'DOWN',
                  style: TextStyle(
                    color: badgeColor,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            status.reachable
                ? 'Term ${status.consensus.term} · Commit ${status.consensus.commitIndex} · Skew ${skew >= 0 ? '+$skew' : '$skew'}ms'
                : 'Unreachable / Stopped',
            style: const TextStyle(
              fontSize: 12,
              color: NeumorphicPalette.textSecondary,
            ),
          ),
          if (status.reachable &&
              status.replication.partitionedPeers.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Isolated: ${status.replication.partitionedPeers.join(', ')}',
                style: const TextStyle(
                  color: NeumorphicPalette.warning,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          const Spacer(),
          if (status.reachable)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: status.replication.sectorStates.entries.map((e) {
                return NeuContainer(
                  inset: true,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  borderRadius: BorderRadius.circular(9),
                  child: Text(
                    '${e.key}: ${e.value}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: NeumorphicPalette.deepBlue,
                    ),
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }
}
