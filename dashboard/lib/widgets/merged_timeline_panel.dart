import 'package:material_ui/material_ui.dart';

import '../state/cluster_controller.dart';
import '../theme/neumorphic_theme.dart';

class MergedTimelinePanel extends StatelessWidget {
  final ClusterController controller;

  const MergedTimelinePanel({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final events = controller.mergedTimeline;

    return NeuContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                'State Transition Timeline (${events.length})',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: NeumorphicPalette.textPrimary,
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  NeuContainer(
                    inset: true,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                    borderRadius: BorderRadius.circular(12),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String?>(
                        value: controller.selectedSectorFilter,
                        hint: const Text(
                          'All Sectors',
                          style: TextStyle(
                            fontSize: 12,
                            color: NeumorphicPalette.textSecondary,
                          ),
                        ),
                        dropdownColor: NeumorphicPalette.surface,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: NeumorphicPalette.textPrimary,
                        ),
                        items: const [
                          DropdownMenuItem(
                              value: null, child: Text('All Sectors')),
                          DropdownMenuItem(
                              value: 'cryo-a', child: Text('Cryo A')),
                          DropdownMenuItem(
                              value: 'cryo-b', child: Text('Cryo B')),
                          DropdownMenuItem(
                              value: 'beamline-1', child: Text('Beamline 1')),
                        ],
                        onChanged: controller.setSectorFilter,
                      ),
                    ),
                  ),
                  NeuButton(
                    active: controller.sortMode == TimelineSortMode.hlcOrder,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    onPressed: () =>
                        controller.setSortMode(TimelineSortMode.hlcOrder),
                    child:
                        const Text('HLC Order', style: TextStyle(fontSize: 12)),
                  ),
                  NeuButton(
                    active: controller.sortMode == TimelineSortMode.wallOrder,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    onPressed: () =>
                        controller.setSortMode(TimelineSortMode.wallOrder),
                    child: const Text('Wall Order',
                        style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          NeuContainer(
            inset: true,
            padding: const EdgeInsets.symmetric(vertical: 6),
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              height: 300,
              child: ListView.separated(
                itemCount: events.length,
                separatorBuilder: (_, __) => const Divider(
                  height: 1,
                  color: NeumorphicPalette.borderLight,
                ),
                itemBuilder: (context, idx) {
                  final ev = events[idx];
                  final e = ev.entry;
                  return ListTile(
                    dense: true,
                    leading: Container(
                      width: 28,
                      height: 28,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: NeumorphicPalette.primaryBlue
                            .withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        '${e.seq}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: NeumorphicPalette.deepBlue,
                        ),
                      ),
                    ),
                    title: Text(
                      '[${e.sector}] ${e.message}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: NeumorphicPalette.textPrimary,
                      ),
                    ),
                    subtitle: Text(
                      'term=${e.term} · ${e.conflictOutcome} · wall=${e.wallMs} · hlc=${e.hlc.formatShort()}',
                      style: const TextStyle(
                        fontSize: 11,
                        color: NeumorphicPalette.textSecondary,
                      ),
                    ),
                    trailing: ev.hasWallVsHlcMismatch
                        ? Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: NeumorphicPalette.warning
                                  .withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'SKEW DELTA',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: NeumorphicPalette.warning,
                              ),
                            ),
                          )
                        : Text(
                            e.committed ? 'COMMITTED' : 'UNCOMMITTED',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: e.committed
                                  ? NeumorphicPalette.success
                                  : NeumorphicPalette.textSecondary,
                            ),
                          ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
