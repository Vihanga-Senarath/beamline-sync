import 'package:material_ui/material_ui.dart';
import 'data/mock_cluster_data_source.dart';
import 'screens/dashboard_screen.dart';
import 'state/cluster_controller.dart';
import 'theme/neumorphic_theme.dart';

void main() {
  final dataSource = MockClusterDataSource();
  final controller = ClusterController(dataSource: dataSource);
  runApp(BeamlineSyncApp(controller: controller));
}

class BeamlineSyncApp extends StatelessWidget {
  final ClusterController controller;

  const BeamlineSyncApp({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Beamline Sync',
      debugShowCheckedModeBanner: false,
      theme: NeumorphicTheme.lightTheme(),
      home: DashboardScreen(controller: controller),
    );
  }
}
