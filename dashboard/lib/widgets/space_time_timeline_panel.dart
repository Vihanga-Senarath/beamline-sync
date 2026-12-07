import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../models/timeline_event.dart';
import '../state/cluster_controller.dart';
import '../theme/neumorphic_theme.dart';

class SpaceTimeTimelinePanel extends StatefulWidget {
  final ClusterController controller;

  const SpaceTimeTimelinePanel({super.key, required this.controller});

  @override
  State<SpaceTimeTimelinePanel> createState() => _SpaceTimeTimelinePanelState();
}

class _SpaceTimeTimelinePanelState extends State<SpaceTimeTimelinePanel> {
  static const List<String> _nodes = ['node-1', 'node-2', 'node-3', 'node-4'];
  int? _selectedIndex;

  @override
  Widget build(BuildContext context) {
    final allEvents = widget.controller.mergedTimeline;
    final visibleEvents = allEvents.length > 10
        ? allEvents.sublist(allEvents.length - 10)
        : allEvents;

    final selectedEvent = (_selectedIndex != null &&
            _selectedIndex! >= 0 &&
            _selectedIndex! < visibleEvents.length)
        ? visibleEvents[_selectedIndex!]
        : (visibleEvents.isNotEmpty ? visibleEvents.last : null);

    const double labelColWidth = 76;
    const double stepWidth = 112;
    const double rowHeight = 62;
    final double canvasWidth =
        math.max(640, visibleEvents.length * stepWidth + 90);
    const double canvasHeight = rowHeight * 4 + 24;

    return NeuContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                'Per Node Space-Time Message Diagram',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: NeumorphicPalette.textPrimary,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  NeuButton(
                    active:
                        widget.controller.sortMode == TimelineSortMode.hlcOrder,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    onPressed: () => widget.controller
                        .setSortMode(TimelineSortMode.hlcOrder),
                    child:
                        const Text('HLC Order', style: TextStyle(fontSize: 12)),
                  ),
                  const SizedBox(width: 8),
                  NeuButton(
                    active: widget.controller.sortMode ==
                        TimelineSortMode.wallOrder,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    onPressed: () => widget.controller
                        .setSortMode(TimelineSortMode.wallOrder),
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
            padding: const EdgeInsets.all(12),
            borderRadius: BorderRadius.circular(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: labelColWidth,
                  height: canvasHeight,
                  child: Column(
                    children: _nodes.map((nodeId) {
                      return SizedBox(
                        height: rowHeight,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            nodeId,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: NeumorphicPalette.textPrimary,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: GestureDetector(
                      onTapUp: (details) {
                        final idx =
                            ((details.localPosition.dx - 44) / stepWidth)
                                .round();
                        if (idx >= 0 && idx < visibleEvents.length) {
                          setState(() => _selectedIndex = idx);
                        }
                      },
                      child: CustomPaint(
                        size: Size(canvasWidth, canvasHeight),
                        painter: _SpaceTimePainter(
                          nodes: _nodes,
                          events: visibleEvents,
                          selectedIndex: _selectedIndex ??
                              (visibleEvents.isNotEmpty
                                  ? visibleEvents.length - 1
                                  : null),
                          stepWidth: stepWidth,
                          rowHeight: rowHeight,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (selectedEvent != null) ...[
            const SizedBox(height: 10),
            NeuContainer(
              inset: true,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              borderRadius: BorderRadius.circular(12),
              child: Row(
                children: [
                  const Icon(
                    Icons.timeline,
                    size: 16,
                    color: NeumorphicPalette.primaryBlue,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'm${selectedEvent.entry.seq} (${selectedEvent.entry.sourceNode} → '
                      '${selectedEvent.entry.targetNodes.join(', ')}): '
                      '[${selectedEvent.entry.sector}] ${selectedEvent.entry.message} '
                      '· hlc=${selectedEvent.entry.hlc.formatShort()} · wall=${selectedEvent.entry.wallMs}',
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
        ],
      ),
    );
  }
}

class _SpaceTimePainter extends CustomPainter {
  final List<String> nodes;
  final List<TimelineEvent> events;
  final int? selectedIndex;
  final double stepWidth;
  final double rowHeight;

  _SpaceTimePainter({
    required this.nodes,
    required this.events,
    required this.selectedIndex,
    required this.stepWidth,
    required this.rowHeight,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final trackPaint = Paint()
      ..color = const Color(0xFF9EB9D6)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    for (int r = 0; r < nodes.length; r++) {
      final y = r * rowHeight + rowHeight / 2;
      final endX = size.width - 14;
      canvas.drawLine(Offset(8, y), Offset(endX, y), trackPaint);
      _drawArrowHead(canvas, Offset(endX, y), 0, trackPaint.color, 7);
    }
    for (int i = 0; i < events.length; i++) {
      final ev = events[i];
      final entry = ev.entry;
      final srcRow = nodes.indexOf(entry.sourceNode);
      if (srcRow < 0) continue;

      final srcX = 44.0 + i * stepWidth;
      final srcY = srcRow * rowHeight + rowHeight / 2;
      final isSelected = selectedIndex == i;

      final msgColor = ev.hasWallVsHlcMismatch || !entry.committed
          ? NeumorphicPalette.warning
          : const Color(
              0xFFD98A2B); // warm amber arrow like the reference diagram

      final arrowPaint = Paint()
        ..color = msgColor
        ..strokeWidth = isSelected ? 2.4 : 1.7
        ..style = PaintingStyle.stroke;

      for (final targetId in entry.targetNodes) {
        final dstRow = nodes.indexOf(targetId);
        if (dstRow < 0 || dstRow == srcRow) continue;

        final dstX = srcX + stepWidth * 0.42;
        final dstY = dstRow * rowHeight + rowHeight / 2;

        final start = Offset(srcX, srcY);
        final end = Offset(dstX, dstY);
        canvas.drawLine(start, end, arrowPaint);

        final angle = math.atan2(dstY - srcY, dstX - srcX);
        _drawArrowHead(canvas, end, angle, msgColor, 6.5);

        canvas.drawCircle(
          end,
          4.2,
          Paint()..color = NeumorphicPalette.primaryBlue,
        );
      }

      // Message label (m1, m2, ...) near the first outgoing arrow
      if (entry.targetNodes.isNotEmpty) {
        _drawLabel(
          canvas,
          'm${entry.seq}',
          Offset(srcX + 14, srcY + (srcRow < 2 ? 8 : -20)),
          NeumorphicPalette.textSecondary,
          italic: true,
        );
      }

      if (isSelected) {
        canvas.drawCircle(
          Offset(srcX, srcY),
          13,
          Paint()..color = NeumorphicPalette.accentBlue.withValues(alpha: 0.28),
        );
      }
      canvas.drawCircle(
        Offset(srcX, srcY),
        9.0,
        Paint()
          ..color = ev.hasWallVsHlcMismatch
              ? NeumorphicPalette.danger
              : NeumorphicPalette.textPrimary,
      );

      final shortTag = entry.toState.isNotEmpty
          ? 'e${entry.seq}·${entry.toState}'
          : 'e${entry.seq}';
      _drawLabel(
        canvas,
        shortTag,
        Offset(srcX - 20, srcY + 13),
        NeumorphicPalette.textPrimary,
        bold: true,
      );
    }
  }

  void _drawArrowHead(
    Canvas canvas,
    Offset tip,
    double angle,
    Color color,
    double size,
  ) {
    final path = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(
        tip.dx - size * math.cos(angle - math.pi / 6),
        tip.dy - size * math.sin(angle - math.pi / 6),
      )
      ..lineTo(
        tip.dx - size * math.cos(angle + math.pi / 6),
        tip.dy - size * math.sin(angle + math.pi / 6),
      )
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _drawLabel(
    Canvas canvas,
    String text,
    Offset offset,
    Color color, {
    bool bold = false,
    bool italic = false,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w600,
          fontStyle: italic ? FontStyle.italic : FontStyle.normal,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _SpaceTimePainter oldDelegate) => true;
}
