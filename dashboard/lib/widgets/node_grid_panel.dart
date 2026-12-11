import 'package:material_ui/material_ui.dart';
import '../models/node_status.dart';
import '../theme/neumorphic_theme.dart';

class NodeGridPanel extends StatelessWidget {
  final List<NodeStatus> statuses;

  const NodeGridPanel({super.key, required this.statuses});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1020
            ? 3
            : constraints.maxWidth >= 620
                ? 2
                : 1;
        final aspectRatio = columns == 3
            ? 3.7
            : columns == 2
                ? 3.4
                : 3.8;

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: statuses.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: aspectRatio,
          ),
          itemBuilder: (context, index) =>
              _CompactNodeTile(status: statuses[index]),
        );
      },
    );
  }
}

class _CompactNodeTile extends StatelessWidget {
  final NodeStatus status;

  const _CompactNodeTile({required this.status});

  String _nodeNumber() {
    final match = RegExp(r'(\d+)$').firstMatch(status.nodeId);
    return match != null ? match.group(1)! : status.nodeId.toUpperCase();
  }

  Color _roleColor() {
    if (!status.reachable) return NeumorphicPalette.danger;
    if (status.consensus.role == 'leader') return NeumorphicPalette.success;
    if (status.faultState.isolated || status.time.configuredSkewMs != 0) {
      return NeumorphicPalette.warning;
    }
    return NeumorphicPalette.primaryBlue;
  }

  Color _stateDotColor(String state) {
    switch (state.toUpperCase()) {
      case 'BEAM_READY':
        return NeumorphicPalette.success;
      case 'RAMP':
        return NeumorphicPalette.warning;
      case 'TRIP':
        return NeumorphicPalette.danger;
      case 'STANDBY':
      default:
        return NeumorphicPalette.primaryBlue;
    }
  }

  @override
  Widget build(BuildContext context) {
    final badgeColor = _roleColor();
    final isLeader = status.reachable && status.consensus.role == 'leader';
    final skew = status.time.configuredSkewMs;

    return NeuContainer(
      highlightBorder: isLeader,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      borderRadius: BorderRadius.circular(14),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Row 1: Large node number + state badge on left, time/consensus on right
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                _nodeNumber(),
                style: TextStyle(
                  fontSize: 22,
                  height: 1.0,
                  fontWeight: FontWeight.w800,
                  color: status.reachable
                      ? NeumorphicPalette.textPrimary
                      : NeumorphicPalette.danger,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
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
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    status.reachable
                        ? 'Skew ${skew >= 0 ? '+$skew' : '$skew'}ms'
                        : 'OFFLINE',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: !status.reachable
                          ? NeumorphicPalette.danger
                          : skew != 0
                              ? NeumorphicPalette.warning
                              : NeumorphicPalette.textPrimary,
                    ),
                  ),
                  if (status.reachable)
                    Text(
                      'T${status.consensus.term} · C${status.consensus.commitIndex}',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: NeumorphicPalette.textSecondary,
                      ),
                    ),
                ],
              ),
            ],
          ),

          // Row 2: Cryo & beamline sector states
          if (!status.reachable)
            const Text(
              'No cryo telemetry available',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: NeumorphicPalette.textSecondary,
              ),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: status.replication.sectorStates.entries.map((e) {
                  final dotColor = _stateDotColor(e.value);
                  final shortKey = e.key
                      .replaceFirst('cryo-', 'cryo-')
                      .replaceFirst('beamline-', 'beam-');
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: NeuContainer(
                      inset: true,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      borderRadius: BorderRadius.circular(8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: dotColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '$shortKey: ${e.value}',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: NeumorphicPalette.deepBlue,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }
}
