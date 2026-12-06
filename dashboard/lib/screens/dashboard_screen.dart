import 'package:beamline_sync_dashboard/widgets/space_time_timeline_panel.dart';
import 'package:material_ui/material_ui.dart';
import '../state/cluster_controller.dart';
import '../theme/neumorphic_theme.dart';
import '../widgets/fault_control_panel.dart';
import '../widgets/merged_timeline_panel.dart';
import '../widgets/node_grid_panel.dart';
import '../widgets/top_metrics_bar.dart';

class DashboardScreen extends StatelessWidget {
  final ClusterController controller;

  const DashboardScreen({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: NeumorphicPalette.canvas,
      appBar: AppBar(
        backgroundColor: NeumorphicPalette.canvas,
        foregroundColor: NeumorphicPalette.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: const BoxDecoration(
                color: NeumorphicPalette.primaryBlue,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'beamline-sync',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
            ),
          ],
        ),
      ),
      body: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TopMetricsBar(controller: controller),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 960;
                    if (wide) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            flex: 6,
                            child: NodeGridPanel(statuses: controller.statuses),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            flex: 4,
                            child: FaultControlPanel(controller: controller),
                          ),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        NodeGridPanel(statuses: controller.statuses),
                        const SizedBox(height: 16),
                        FaultControlPanel(controller: controller),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),
                SpaceTimeTimelinePanel(controller: controller),
                const SizedBox(height: 16),
                MergedTimelinePanel(controller: controller),
              ],
            ),
          );
        },
      ),
    );
  }
}
