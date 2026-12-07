import 'package:beamline_sync_dashboard/main.dart';
import 'package:beamline_sync_dashboard/data/mock_cluster_data_source.dart';
import 'package:beamline_sync_dashboard/state/cluster_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Dashboard renders beamline-sync title',
      (WidgetTester tester) async {
    final controller = ClusterController(
      dataSource: MockClusterDataSource(),
      pollInterval: const Duration(hours: 1),
    );
    addTearDown(controller.dispose);

    await tester.pumpWidget(BeamlineSyncApp(controller: controller));
    await tester.pump();

    expect(find.textContaining('beamline-sync'), findsWidgets);
    expect(find.byType(Scaffold), findsOneWidget);
  });
}
