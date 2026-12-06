import 'package:material_ui/material_ui.dart';
import '../models/fault_command.dart';
import '../state/cluster_controller.dart';
import '../theme/neumorphic_theme.dart';

class FaultControlPanel extends StatefulWidget {
  final ClusterController controller;

  const FaultControlPanel({super.key, required this.controller});

  @override
  State<FaultControlPanel> createState() => _FaultControlPanelState();
}

class _FaultControlPanelState extends State<FaultControlPanel> {
  String _selectedSkewTarget = 'node-3';
  int _skewMs = 6000;

  @override
  Widget build(BuildContext context) {
    return NeuContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Fault-Injection Scenarios',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: NeumorphicPalette.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              NeuButton(
                onPressed: () => widget.controller.sendFault(
                  const FaultCommand(
                    type: FaultType.killLeader,
                    scenarioTag: 'fault-1-kill-leader',
                  ),
                ),
                child: Text(FaultType.killLeader.label),
              ),
              NeuButton(
                onPressed: () => widget.controller.sendFault(
                  const FaultCommand(
                    type: FaultType.partition,
                    scenarioTag: 'fault-2-partition',
                  ),
                ),
                child: Text(FaultType.partition.label),
              ),
              NeuButton(
                onPressed: () => widget.controller.sendFault(
                  const FaultCommand(
                    type: FaultType.healPartition,
                    scenarioTag: 'fault-2-heal',
                  ),
                ),
                child: Text(FaultType.healPartition.label),
              ),
              NeuButton(
                onPressed: () => widget.controller.sendFault(
                  const FaultCommand(
                    type: FaultType.restartNode,
                    scenarioTag: 'fault-4-restart',
                  ),
                ),
                child: Text(FaultType.restartNode.label),
              ),
              NeuButton(
                onPressed: () => widget.controller.sendFault(
                  const FaultCommand(
                    type: FaultType.concurrentConflict,
                    scenarioTag: 'fault-5-conflict',
                  ),
                ),
                child: Text(FaultType.concurrentConflict.label),
              ),
              NeuButton(
                onPressed: () => widget.controller.sendFault(
                  const FaultCommand(
                    type: FaultType.resetCluster,
                    scenarioTag: 'reset',
                  ),
                ),
                child: Text(FaultType.resetCluster.label),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(color: NeumorphicPalette.borderLight, height: 1),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              NeuContainer(
                inset: true,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                borderRadius: BorderRadius.circular(12),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedSkewTarget,
                    dropdownColor: NeumorphicPalette.surface,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: NeumorphicPalette.textPrimary,
                    ),
                    items: ['node-1', 'node-2', 'node-3', 'node-4']
                        .map((id) =>
                            DropdownMenuItem(value: id, child: Text(id)))
                        .toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => _selectedSkewTarget = val);
                      }
                    },
                  ),
                ),
              ),
              NeuContainer(
                inset: true,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                borderRadius: BorderRadius.circular(12),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                    value: _skewMs,
                    dropdownColor: NeumorphicPalette.surface,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: NeumorphicPalette.textPrimary,
                    ),
                    items: const [
                      DropdownMenuItem(
                          value: 6000, child: Text('+6000ms skew')),
                      DropdownMenuItem(
                          value: -5000, child: Text('-5000ms skew')),
                      DropdownMenuItem(value: 0, child: Text('0ms (clear)')),
                    ],
                    onChanged: (val) {
                      if (val != null) setState(() => _skewMs = val);
                    },
                  ),
                ),
              ),
              NeuButton(
                primary: true,
                onPressed: () => widget.controller.sendFault(
                  FaultCommand(
                    type: FaultType.skewClock,
                    targetNodeId: _selectedSkewTarget,
                    skewMs: _skewMs,
                    scenarioTag: 'fault-3-clock-skew',
                  ),
                ),
                child: Text(FaultType.skewClock.label),
              ),
            ],
          ),
          const SizedBox(height: 14),
          NeuContainer(
            inset: true,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            borderRadius: BorderRadius.circular(12),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline,
                  size: 16,
                  color: NeumorphicPalette.primaryBlue,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.controller.lastBannerMessage,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: NeumorphicPalette.deepBlue,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
