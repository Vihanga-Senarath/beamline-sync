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
              'beamline-sync · 6-Node Cryo & Beamline Observer',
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
                NodeGridPanel(statuses: controller.statuses),
                const SizedBox(height: 16),
                MergedTimelinePanel(controller: controller),
                const SizedBox(height: 16),
                Theme(
                  data: Theme.of(context).copyWith(
                    dividerColor: Colors.transparent,
                  ),
                  child: NeuContainer(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: ExpansionTile(
                      initiallyExpanded: false,
                      title: const Text(
                        'Fault-Injection Controls (Secondary)',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: NeumorphicPalette.textSecondary,
                        ),
                      ),
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                          child: FaultControlPanel(controller: controller),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
