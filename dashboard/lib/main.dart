import 'package:beamline_sync_dashboard/data/cluster_data_source.dart';
import 'package:beamline_sync_dashboard/data/http_cluster_data_source.dart';
import 'package:material_ui/material_ui.dart';
import 'data/mock_cluster_data_source.dart';
import 'screens/dashboard_screen.dart';
import 'state/cluster_controller.dart';
import 'theme/neumorphic_theme.dart';

void main() {
  const useMock = bool.fromEnvironment('USE_MOCK', defaultValue: false);

  final ClusterDataSource dataSource = useMock
      ? MockClusterDataSource()
      : HttpClusterDataSource(
          nodeBaseUrls: const {
            'node-1': 'http://localhost:8081',
            'node-2': 'http://localhost:8082',
            'node-3': 'http://localhost:8083',
            'node-4': 'http://localhost:8084',
            'node-5': 'http://localhost:8085',
            'node-6': 'http://localhost:8086',
          },
        );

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
