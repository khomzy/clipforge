import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'node_model.dart';

/// Professional node styles matching Natron/DaVinci Resolve/Nuke aesthetics
class NodeStyle {
  final Color headerColor;
  final Color bodyColor;
  final Color borderColor;
  final Color selectedBorderColor;
  final Color portColor;
  final Color textColor;
  final double cornerRadius;
  final double borderWidth;
  final double headerHeight;
  
  const NodeStyle({
    required this.headerColor,
    required this.bodyColor,
    required this.borderColor,
    required this.selectedBorderColor,
    required this.portColor,
    required this.textColor,
    this.cornerRadius = 6.0,
    this.borderWidth = 1.5,
    this.headerHeight = 28.0,
  });
  
  // Node category styles
  static const source = NodeStyle(
    headerColor: Color(0xFF2E7D32),
    bodyColor: Color(0xFF1A2F23),
    borderColor: Color(0xFF388E3C),
    selectedBorderColor: Color(0xFF69F0AE),
    portColor: Color(0xFF81C784),
    textColor: Colors.white,
  );
  
  static const output = NodeStyle(
    headerColor: Color(0xFFB71C1C),
    bodyColor: Color(0xFF2F1B1B),
    borderColor: Color(0xFFC62828),
    selectedBorderColor: Color(0xFFFF5252),
    portColor: Color(0xFFE57373),
    textColor: Colors.white,
  );
  
  static const transform = NodeStyle(
    headerColor: Color(0xFFE65100),
    bodyColor: Color(0xFF2F2015),
    borderColor: Color(0xFFF57C00),
    selectedBorderColor: Color(0xFFFFB74D),
    portColor: Color(0xFFFFB74D),
    textColor: Colors.white,
  );
  
  static const color = NodeStyle(
    headerColor: Color(0xFF6A1B9A),
    bodyColor: Color(0xFF23152F),
    borderColor: Color(0xFF8E24AA),
    selectedBorderColor: Color(0xFFBA68C8),
    portColor: Color(0xFFCE93D8),
    textColor: Colors.white,
  );
  
  static const blur = NodeStyle(
    headerColor: Color(0xFF1565C0),
    bodyColor: Color(0xFF15202F),
    borderColor: Color(0xFF1976D2),
    selectedBorderColor: Color(0xFF64B5F6),
    portColor: Color(0xFF90CAF9),
    textColor: Colors.white,
  );
  
  static const keyer = NodeStyle(
    headerColor: Color(0xFF00838F),
    bodyColor: Color(0xFF15252F),
    borderColor: Color(0xFF0097A7),
    selectedBorderColor: Color(0xFF4DD0E1),
    portColor: Color(0xFF80DEEA),
    textColor: Colors.white,
  );
  
  static const roto = NodeStyle(
    headerColor: Color(0xFF8D6E63),
    bodyColor: Color(0xFF2F2520),
    borderColor: Color(0xFFA1887F),
    selectedBorderColor: Color(0xFFD7CCC8),
    portColor: Color(0xFFBCAAA4),
    textColor: Colors.white,
  );
  
  static const tracker = NodeStyle(
    headerColor: Color(0xFF5C6BC0),
    bodyColor: Color(0xFF1F232F),
    borderColor: Color(0xFF7986CB),
    selectedBorderColor: Color(0xFF9FA8DA),
    portColor: Color(0xFFC5CAE9),
    textColor: Colors.white,
  );
  
  static const merge = NodeStyle(
    headerColor: Color(0xFF7B1FA2),
    bodyColor: Color(0xFF25152F),
    borderColor: Color(0xFF9C27B0),
    selectedBorderColor: Color(0xFFBA68C8),
    portColor: Color(0xFFE1BEE7),
    textColor: Colors.white,
  );
  
  static const effect = NodeStyle(
    headerColor: Color(0xFF1976D2),
    bodyColor: Color(0xFF15202F),
    borderColor: Color(0xFF1E88E5),
    selectedBorderColor: Color(0xFF64B5F6),
    portColor: Color(0xFF90CAF9),
    textColor: Colors.white,
  );
  
  static NodeStyle forKind(NodeKind kind) {
    switch (kind) {
      case NodeKind.source:
        return source;
      case NodeKind.output:
        return output;
      case NodeKind.transform:
      case NodeKind.resize:
      case NodeKind.crop:
      case NodeKind.flipH:
      case NodeKind.flipV:
      case NodeKind.mirror:
        return transform;
      case NodeKind.color:
      case NodeKind.contrast:
        return color;
      case NodeKind.blur:
        return blur;
      case NodeKind.roto:
        return roto;
      case NodeKind.tracker:
        return tracker;
      case NodeKind.merge:
        return merge;
      case NodeKind.text:
      case NodeKind.timer:
      case NodeKind.freeze:
        return effect;
      case NodeKind.rain:
      case NodeKind.snow:
      case NodeKind.flare:
        return effect;
      default:
        return effect;
    }
  }
}

/// Port definition for node connections
class NodePort {
  final String id;
  final String label;
  final PortType type;
  final ChannelMask acceptedChannels;
  final Offset position;
  
  const NodePort({
    required this.id,
    required this.label,
    required this.type,
    this.acceptedChannels = ChannelMask.all,
    required this.position,
  });
}

enum PortType { input, output }

/// Channel mask for alpha/RGB channel routing
class ChannelMask {
  final bool red;
  final bool green;
  final bool blue;
  final bool alpha;
  
  const ChannelMask({
    this.red = true,
    this.green = true,
    this.blue = true,
    this.alpha = true,
  });
  
  static const all = ChannelMask();
  static const rgb = ChannelMask(alpha: false);
  static const alphaOnly = ChannelMask(red: false, green: false, blue: false);
  static const redOnly = ChannelMask(green: false, blue: false, alpha: false);
  static const greenOnly = ChannelMask(red: false, blue: false, alpha: false);
  static const blueOnly = ChannelMask(red: false, green: false, alpha: false);
  
  ChannelMask operator &(ChannelMask other) => ChannelMask(
    red: red && other.red,
    green: green && other.green,
    blue: blue && other.blue,
    alpha: alpha && other.alpha,
  );
  
  ChannelMask operator |(ChannelMask other) => ChannelMask(
    red: red || other.red,
    green: green || other.green,
    blue: blue || other.blue,
    alpha: alpha || other.alpha,
  );
}

/// Enhanced node with professional appearance
class ProfessionalNode extends EffectNode {
  bool isCollapsed;
  bool showPreview;
  ChannelMask activeChannels;
  List<NodePort> inputPorts;
  List<NodePort> outputPorts;
  String? note;
  Color? customColor;
  
  ProfessionalNode(
    super.id,
    super.kind,
    super.x,
    super.y,
    super.params, {
    this.isCollapsed = false,
    this.showPreview = false,
    this.activeChannels = ChannelMask.all,
    List<NodePort>? inputPorts,
    List<NodePort>? outputPorts,
    this.note,
    this.customColor,
  })  : inputPorts = inputPorts ?? _defaultInputPorts(kind),
        outputPorts = outputPorts ?? _defaultOutputPorts(kind);
  
  @override
  String get title => _displayName(kind);
  
  NodeStyle get style => customColor != null 
      ? NodeStyle(
          headerColor: customColor!,
          bodyColor: customColor!.withOpacity(0.3),
          borderColor: customColor!.withOpacity(0.6),
          selectedBorderColor: Colors.white,
          portColor: Colors.white70,
          textColor: Colors.white,
        )
      : NodeStyle.forKind(kind);
  
  static String _displayName(NodeKind kind) {
    switch (kind) {
      case NodeKind.source:
        return 'Read';
      case NodeKind.output:
        return 'Write';
      case NodeKind.transform:
        return 'Transform';
      case NodeKind.resize:
        return 'Resize';
      case NodeKind.crop:
        return 'Crop';
      case NodeKind.roto:
        return 'Roto';
      case NodeKind.color:
        return 'ColorCorrect';
      case NodeKind.contrast:
        return 'Contrast';
      case NodeKind.text:
        return 'Text';
      case NodeKind.blur:
        return 'Blur';
      case NodeKind.flipH:
        return 'FlipH';
      case NodeKind.flipV:
        return 'FlipV';
      case NodeKind.tracker:
        return 'Tracker';
      case NodeKind.mirror:
        return 'Mirror';
      case NodeKind.rain:
        return 'Rain';
      case NodeKind.snow:
        return 'Snow';
      case NodeKind.flare:
        return 'Flare';
      case NodeKind.merge:
        return 'Merge';
      case NodeKind.timer:
        return 'Timer';
      case NodeKind.freeze:
        return 'FreezeFrame';
      default:
        return kind.name;
    }
  }
  
  static List<NodePort> _defaultInputPorts(NodeKind kind) {
    switch (kind) {
      case NodeKind.source:
        return [];
      case NodeKind.merge:
        return [
          const NodePort(id: 'fg', label: 'FG', type: PortType.input, position: Offset(-10, 0.5)),
          const NodePort(id: 'bg', label: 'BG', type: PortType.input, position: Offset(-10, 0.75)),
          const NodePort(id: 'mask', label: 'Mask', type: PortType.input, position: Offset(0.5, -10)),
        ];
      case NodeKind.roto:
        return [
          const NodePort(id: 'in', label: 'In', type: PortType.input, position: Offset(-10, 0.5)),
        ];
      default:
        return [
          const NodePort(id: 'in', label: 'In', type: PortType.input, position: Offset(-10, 0.5)),
        ];
    }
  }
  
  static List<NodePort> _defaultOutputPorts(NodeKind kind) {
    if (kind == NodeKind.output) return [];
    return [
      const NodePort(id: 'out', label: 'Out', type: PortType.output, position: Offset(1, 0.5)),
    ];
  }
}

/// Color wheel widget for professional color grading
class ColorWheel extends StatefulWidget {
  final double hue;
  final double saturation;
  final double lightness;
  final ValueChanged<Color> onColorChanged;
  
  const ColorWheel({
    super.key,
    required this.hue,
    required this.saturation,
    required this.lightness,
    required this.onColorChanged,
  });
  
  @override
  State<ColorWheel> createState() => _ColorWheelState();
}

class _ColorWheelState extends State<ColorWheel> {
  bool _draggingHue = false;
  bool _draggingSL = false;
  
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      child: Column(
        children: [
          // Hue wheel
          SizedBox(
            width: 120,
            height: 120,
            child: GestureDetector(
              onPanStart: (_) => setState(() => _draggingHue = true),
              onPanEnd: (_) => setState(() => _draggingHue = false),
              onPanUpdate: (details) {
                if (!_draggingHue) return;
                final center = Offset(60, 60);
                final delta = details.localPosition - center;
                var angle = delta.direction * 180 / math.pi;
                if (angle < 0) angle += 360;
                widget.onColorChanged(_hslToColor(angle, widget.saturation, widget.lightness));
              },
              child: CustomPaint(
                size: const Size(120, 120),
                painter: _HueWheelPainter(hue: widget.hue),
              ),
            ),
          ),
          const SizedBox(height: 8),
          // SL triangle
          SizedBox(
            width: 120,
            height: 100,
            child: GestureDetector(
              onPanStart: (_) => setState(() => _draggingSL = true),
              onPanEnd: (_) => setState(() => _draggingSL = false),
              onPanUpdate: (details) {
                if (!_draggingSL) return;
                final sl = _pointToSL(details.localPosition);
                widget.onColorChanged(_hslToColor(widget.hue, sl.dx, sl.dy));
              },
              child: CustomPaint(
                size: const Size(120, 100),
                painter: _SLTrianglePainter(
                  hue: widget.hue,
                  saturation: widget.saturation,
                  lightness: widget.lightness,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
  
  Offset _pointToSL(Offset point) {
    // Convert point in triangle to saturation/lightness values
    final x = (point.dx / 120).clamp(0.0, 1.0);
    final y = (1.0 - point.dy / 100).clamp(0.0, 1.0);
    return Offset(x, y);
  }
  
  Color _hslToColor(double h, double s, double l) {
    return HSLColor.fromAHSL(1.0, h, s, l).toColor();
  }
}

class _HueWheelPainter extends CustomPainter {
  final double hue;
  
  _HueWheelPainter({required this.hue});
  
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    
    // Draw hue wheel
    for (var i = 0; i < 360; i++) {
      final startAngle = (i - 90) * math.pi / 180;
      final endAngle = (i + 1 - 90) * math.pi / 180;
      final paint = Paint()
        ..color = HSLColor.fromAHSL(1.0, i.toDouble(), 1.0, 0.5).toColor()
        ..style = PaintingStyle.fill;
      
      final path = Path();
      path.moveTo(center.dx, center.dy);
      path.arcTo(Rect.fromCircle(center: center, radius: radius), startAngle, endAngle - startAngle, false);
      path.close();
      canvas.drawPath(path, paint);
    }
    
    // Draw indicator
    final indicatorAngle = (hue - 90) * math.pi / 180;
    final indicatorPos = Offset(
      center.dx + (radius - 5) * math.cos(indicatorAngle),
      center.dy + (radius - 5) * math.sin(indicatorAngle),
    );
    canvas.drawCircle(indicatorPos, 6, Paint()..color = Colors.white);
    canvas.drawCircle(indicatorPos, 4, Paint()..color = Colors.black);
  }
  
  @override
  bool shouldRepaint(covariant _HueWheelPainter oldDelegate) => oldDelegate.hue != hue;
}

class _SLTrianglePainter extends CustomPainter {
  final double hue;
  final double saturation;
  final double lightness;
  
  _SLTrianglePainter({
    required this.hue,
    required this.saturation,
    required this.lightness,
  });
  
  @override
  void paint(Canvas canvas, Size size) {
    final p1 = Offset(0, size.height);
    final p2 = Offset(size.width, size.height);
    final p3 = Offset(size.width / 2, 0);
    
    // Draw gradient background
    final rect = Rect.fromPoints(p1, p2);
    final gradient = LinearGradient(
      colors: [
        _hslToColor(hue, 0.0, lightness),
        _hslToColor(hue, 1.0, lightness),
      ],
    );
    canvas.drawRect(rect, Paint()..shader = gradient.createShader(rect));
    
    // Draw black to white gradient
    final gradient2 = LinearGradient(
      begin: Alignment.bottomCenter,
      end: Alignment.topCenter,
      colors: [Colors.transparent, Colors.black],
    );
    canvas.drawRect(rect, Paint()..shader = gradient2.createShader(rect));
    
    // Draw indicator
    final indicatorX = saturation * size.width;
    final indicatorY = (1.0 - lightness) * size.height;
    canvas.drawCircle(Offset(indicatorX, indicatorY), 6, Paint()..color = Colors.white);
    canvas.drawCircle(Offset(indicatorX, indicatorY), 4, Paint()..color = Colors.black);
  }
  
  @override
  bool shouldRepaint(covariant _SLTrianglePainter oldDelegate) =>
      oldDelegate.hue != hue ||
      oldDelegate.saturation != saturation ||
      oldDelegate.lightness != lightness;
  
  Color _hslToColor(double h, double s, double l) {
    return HSLColor.fromAHSL(1.0, h, s, l).toColor();
  }
}

/// Curves editor widget for professional color curves
class CurvesEditor extends StatefulWidget {
  final List<Offset> points;
  final ValueChanged<List<Offset>> onChanged;
  final String label;
  
  const CurvesEditor({
    super.key,
    required this.points,
    required this.onChanged,
    required this.label,
  });
  
  @override
  State<CurvesEditor> createState() => _CurvesEditorState();
}

class _CurvesEditorState extends State<CurvesEditor> {
  Offset? _dragPoint;
  
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 200,
      height: 200,
      decoration: BoxDecoration(
        border: Border.all(color: Colors.white24),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Stack(
        children: [
          CustomPaint(
            size: const Size(200, 200),
            painter: _CurvesPainter(points: widget.points),
          ),
          GestureDetector(
            onPanUpdate: (details) {
              setState(() {
                widget.points[widget.points.length - 1] = Offset(
                  (details.localPosition.dx / 200).clamp(0.0, 1.0),
                  1.0 - (details.localPosition.dy / 200).clamp(0.0, 1.0),
                );
                widget.onChanged(widget.points);
              });
            },
            onTapDown: (details) {
              setState(() {
                widget.points.add(Offset(
                  (details.localPosition.dx / 200).clamp(0.0, 1.0),
                  1.0 - (details.localPosition.dy / 200).clamp(0.0, 1.0),
                ));
                widget.onChanged(widget.points);
              });
            },
          ),
        ],
      ),
    );
  }
}

class _CurvesPainter extends CustomPainter {
  final List<Offset> points;
  
  _CurvesPainter({required this.points});
  
  @override
  void paint(Canvas canvas, Size size) {
    // Draw grid
    final gridPaint = Paint()..color = Colors.white12;
    for (var i = 0; i <= 4; i++) {
      final pos = i * size.width / 4;
      canvas.drawLine(Offset(pos, 0), Offset(pos, size.height), gridPaint);
      canvas.drawLine(Offset(0, pos), Offset(size.width, pos), gridPaint);
    }
    
    // Draw diagonal line
    final diagPaint = Paint()
      ..color = Colors.white24
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, size.height), Offset(size.width, 0), diagPaint);
    
    // Draw curve
    if (points.length > 1) {
      final sorted = List<Offset>.from(points)..sort((a, b) => a.dx.compareTo(b.dx));
      final path = Path();
      path.moveTo(sorted.first.dx * size.width, (1.0 - sorted.first.dy) * size.height);
      
      for (var i = 1; i < sorted.length; i++) {
        final p = sorted[i];
        path.lineTo(p.dx * size.width, (1.0 - p.dy) * size.height);
      }
      
      canvas.drawPath(path, Paint()
        ..color = const Color(0xFF2584FF)
        ..strokeWidth = 2
        ..style = PaintingStyle.stroke);
      
      // Draw control points
      for (final p in sorted) {
        canvas.drawCircle(
          Offset(p.dx * size.width, (1.0 - p.dy) * size.height),
          5,
          Paint()..color = const Color(0xFF2584FF),
        );
      }
    }
  }
  
  @override
  bool shouldRepaint(covariant _CurvesPainter oldDelegate) =>
      !listEquals(oldDelegate.points, points);
}
