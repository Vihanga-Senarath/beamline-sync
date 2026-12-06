import 'package:material_ui/material_ui.dart';

import '../state/cluster_controller.dart';
import '../theme/neumorphic_theme.dart';

class TopMetricsBar extends StatelessWidget {
  final ClusterController controller;

  const TopMetricsBar({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return NeuContainer(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Wrap(
        spacing: 22,
        runSpacing: 12,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _MetricTile(
            label: 'ACTIVE LEADER',
            value: controller.activeLeaderId,
            accentColor: NeumorphicPalette.primaryBlue,
          ),
          _MetricTile(label: 'TERM', value: '${controller.currentTerm}'),
          _MetricTile(
              label: 'COMMIT IDX', value: '${controller.maxCommitIndex}'),
          _MetricTile(
            label: 'FAILOVER / RECOVERY',
            value:
                '${controller.latestFailoverMs}ms / ${controller.latestRecoveryMs}ms',
          ),
          _MetricTile(
            label: 'ORDER CONFLICTS',
            value: '${controller.totalOrderingConflicts}',
            accentColor: controller.totalOrderingConflicts > 0
                ? NeumorphicPalette.warning
                : NeumorphicPalette.textPrimary,
          ),
          _MetricTile(
            label: 'DUPES PREVENTED',
            value: '${controller.duplicateWritesPrevented}',
            accentColor: NeumorphicPalette.success,
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              NeuButton(
                active: !controller.pollingEnabled,
                onPressed: controller.togglePolling,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      controller.pollingEnabled
                          ? Icons.pause
                          : Icons.play_arrow,
                    ),
                    const SizedBox(width: 6),
                    Text(controller.pollingEnabled
                        ? 'Pause Poll'
                        : 'Resume Poll'),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              NeuButton(
                padding: const EdgeInsets.all(10),
                onPressed: controller.refreshNow,
                child: const Icon(Icons.refresh),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;
  final Color? accentColor;

  const _MetricTile({
    required this.label,
    required this.value,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    return NeuContainer(
      inset: true,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      borderRadius: BorderRadius.circular(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              color: NeumorphicPalette.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: accentColor ?? NeumorphicPalette.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
