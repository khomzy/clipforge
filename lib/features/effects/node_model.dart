import 'clip_effects.dart';

enum NodeKind {
  source,
  output,
  transform,
  resize,
  crop,
  roto,
  color,
  contrast,
  text,
  blur,
  flipH,
  flipV,
  tracker,
  mirror,
  rain,
  snow,
  flare,
  merge,
  timer,
  freeze,
  range,
  chromaKey,
  lumaKey,
  glow,
  timeRemap,
  noise,
  vignette,
  sharpen,
  sepia,
  pixelate,
}

class EffectNode {
  final String id;
  NodeKind kind;
  double x;
  double y;
  Map<String, dynamic> params;

  EffectNode(this.id, this.kind, this.x, this.y, this.params);

  String get title => kind.name;
}

class EffectEdge {
  final String from;
  final String to;
  EffectEdge(this.from, this.to);
}

class NodeGraph {
  final List<EffectNode> nodes = [];
  final List<EffectEdge> edges = [];

  static NodeGraph seed() {
    final g = NodeGraph();
    g.nodes.add(EffectNode('src', NodeKind.source, 40, 160, {}));
    g.nodes.add(EffectNode('out', NodeKind.output, 520, 160, {}));
    g.edges.add(EffectEdge('src', 'out'));
    return g;
  }

  EffectNode? nodeById(String? id) =>
      nodes.where((n) => n.id == id).isEmpty
          ? null
          : nodes.firstWhere((n) => n.id == id);

  void addNode(NodeKind kind, double x, double y) {
    final id = '${kind.name}_${DateTime.now().microsecondsSinceEpoch}';
    nodes.add(EffectNode(id, kind, x, y, defaultsFor(kind)));
  }

  static Map<String, dynamic> defaultsFor(NodeKind kind) {
    switch (kind) {
      case NodeKind.transform:
        return {'zoom': 1.0, 'rotate': 0.0};
      case NodeKind.resize:
        return {'w': 640.0, 'h': 360.0};
      case NodeKind.crop:
      case NodeKind.roto:
        return {'w': 320.0, 'h': 240.0, 'x': 0.0, 'y': 0.0};
      case NodeKind.color:
        return {'brightness': 0.0, 'contrast': 1.0, 'saturation': 1.0};
      case NodeKind.contrast:
        return {'contrast': 1.0};
      case NodeKind.text:
        return {
          'text': 'ClipForge',
          'size': 48.0,
          'color': 0.0,
          'pos': 0.0,
          'alpha': 1.0,
          'outline': 0.0,
        };
      case NodeKind.blur:
        return {'sigma': 4.0};
      case NodeKind.mirror:
        return {'v': 0.0};
      case NodeKind.rain:
        return {'density': 10.0, 'speed': 500.0};
      case NodeKind.snow:
        return {'density': 10.0, 'speed': 90.0};
      case NodeKind.flare:
        return {'size': 140.0, 'x': 70.0, 'y': 25.0};
      case NodeKind.timer:
        return {'size': 36.0, 'pos': 0.0};
      case NodeKind.freeze:
        return {'at': 0.0, 'hold': 1.0};
      case NodeKind.merge:
        return {'mode': 0.0, 'overlayAsset': '', 'topAsset': ''};
      case NodeKind.range:
        return {'low': 0.0, 'high': 1.0, 'softness': 0.1, 'invert': false};
      case NodeKind.chromaKey:
        return {'color': 0xFF00FF00, 'similarity': 0.5, 'smoothness': 0.1};
      case NodeKind.lumaKey:
        return {'threshold': 0.5, 'softness': 0.1};
      case NodeKind.glow:
        return {'threshold': 0.8, 'radius': 20.0, 'intensity': 0.5};
      case NodeKind.timeRemap:
        return {'speed': 1.0, 'reverse': false};
      case NodeKind.noise:
        return {'amount': 0.1, 'monochrome': true};
      case NodeKind.vignette:
        return {'intensity': 0.5, 'roundness': 0.5};
      case NodeKind.sharpen:
        return {'amount': 0.5};
      case NodeKind.sepia:
        return {'amount': 1.0};
      case NodeKind.pixelate:
        return {'size': 10.0};
      default:
        return {};
    }
  }
}

String _filterFor(EffectNode n) {
  final p = n.params;
  double d(String k) => (p[k] as num?)?.toDouble() ?? 0;
  String? font;
  try {
    font = findFont();
  } catch (_) {}
  final fp = font != null ? 'fontfile=$font' : 'font=Sans';

  switch (n.kind) {
    case NodeKind.transform:
      final parts = <String>[];
      final z = d('zoom');
      if ((z - 1).abs() > 0.001) {
        parts.add('scale=trunc(iw*$z/2)*2:trunc(ih*$z/2)*2');
      }
      final r = d('rotate');
      if (r.abs() > 0.001) {
        parts.add('rotate=${(r * 3.14159265 / 180).toStringAsFixed(4)}');
      }
      return parts.join(',');
    case NodeKind.resize:
      return 'scale=${_ev(d('w'))}:${_ev(d('h'))}';
    case NodeKind.crop:
    case NodeKind.roto:
      return 'crop=${_ev(d('w'))}:${_ev(d('h'))}:${d('x').round()}:${d('y').round()}';
    case NodeKind.color:
      return 'eq=brightness=${d('brightness').toStringAsFixed(3)}'
          ':contrast=${((p['contrast'] as num?)?.toDouble() ?? 1).toStringAsFixed(3)}'
          ':saturation=${((p['saturation'] as num?)?.toDouble() ?? 1).toStringAsFixed(3)}';
    case NodeKind.contrast:
      return 'eq=contrast=${d('contrast').toStringAsFixed(3)}';
    case NodeKind.text:
      return textOverlayDesc(p);
    case NodeKind.blur:
      return 'gblur=sigma=${d('sigma').toStringAsFixed(2)}';
    case NodeKind.flipH:
      return 'hflip';
    case NodeKind.flipV:
      return 'vflip';
    case NodeKind.mirror:
      return d('v') > 0.5 ? 'vflip' : 'hflip';
    case NodeKind.rain:
    case NodeKind.snow:
      final isRain = n.kind == NodeKind.rain;
      final count = d('density').round().clamp(2, 24);
      final speed = d('speed').clamp(30, 900);
      final sb = StringBuffer();
      for (int i = 0; i < count; i++) {
        final glyph = isRain ? '/' : '*';
        final fs = isRain ? 14 + (i % 3) * 4 : 10 + (i % 4) * 5;
        final al = isRain ? 0.30 : 0.80;
        final drift = isRain ? 0 : '+30*sin(t+${i})';
        sb.write(
            "drawtext=$fp:text='$glyph':fontcolor=white@$al:fontsize=$fs"
            ":x=mod(${i * 131}$drift,w-20):y=mod(t*${speed.toStringAsFixed(0)}+${i * 71},h)");
        if (i < count - 1) sb.write(',');
      }
      return sb.toString();
    case NodeKind.flare:
      final size = d('size').clamp(40, 400).round();
      final px = d('x').clamp(0, 100);
      final py = d('y').clamp(0, 100);
      return "drawtext=$fp:text='o':fontcolor=yellow@0.16:fontsize=$size"
          ":x=w*$px/100-text_w/2+20*sin(t*0.4):y=h*$py/100-text_h/2,"
          "drawtext=$fp:text='*':fontcolor=white@0.5:fontsize=${size ~/ 3}"
          ":x=w*$px/100-text_w/2:y=h*$py/100-text_h/2";
    case NodeKind.timer:
      final sz = d('size').clamp(12, 120).round();
      final tpos = d('pos').round();
      String xy;
      switch (tpos) {
        case 1:
          xy = 'x=w-tw-w*0.04:y=h*0.04';
          break;
        case 2:
          xy = 'x=w*0.04:y=h-th-h*0.04';
          break;
        default:
          xy = 'x=w-tw-w*0.04:y=h-th-h*0.04';
      }
      return "drawtext=$fp:text='%{pts\\:hms}':fontcolor=white@0.9:fontsize=$sz:$xy";
    case NodeKind.freeze:
      return '';
    case NodeKind.range:
      final low = d('low');
      final high = d('high');
      final soft = d('softness').clamp(0, 1);
      final invert = p['invert'] == true;
      return 'lut=luma=val<$low?0:val>$high?0:val';
    case NodeKind.chromaKey:
      final similarity = d('similarity').clamp(0, 1);
      return 'chromakey=color=0x00FF00:similarity=$similarity';
    case NodeKind.lumaKey:
      final threshold = d('threshold');
      return 'lut=luma=val<$threshold?0:255';
    case NodeKind.glow:
      final threshold = d('threshold');
      final radius = d('radius').clamp(1, 50).round();
      return 'boxblur=${radius}:1';
    case NodeKind.timeRemap:
      final speed = d('speed').clamp(0.1, 4.0);
      return "setpts=${(1/speed).toStringAsFixed(2)}*PTS";
    case NodeKind.noise:
      final amount = d('amount').clamp(0, 1);
      return 'noise=all=${amount.toStringAsFixed(2)}';
    case NodeKind.vignette:
      final intensity = d('intensity');
      return 'vignette=${intensity.toStringAsFixed(2)}';
    case NodeKind.sharpen:
      final amount = d('amount').clamp(0, 2);
      return 'unsharp=5:5:${amount.toStringAsFixed(2)}';
    case NodeKind.sepia:
      return 'colorchannelmixer=.393:.769:.189:0:.349:.686:.168:0:.272:.534:.131';
    case NodeKind.pixelate:
      final size = d('size').clamp(2, 50).round();
      return 'scale=iw/$size:ih/$size,scale=iw*${size}:ih*${size}:flags=neighbor';
    case NodeKind.merge:
      if ((p['overlayAsset'] as String? ?? '').isNotEmpty) return '';
      switch (d('mode').round().clamp(0, 3)) {
        case 1:
          return 'split[a][b];[a][b]hstack';
        case 2:
          return 'split[a][b];[a][b]blend=all_mode=screen';
        case 3:
          return 'split[a][b];[a][b]blend=all_mode=difference';
        default:
          return 'split[a][b];[b]scale=iw/5:ih/5[s];[a][s]overlay=x=w-tw-20:y=h-th-20';
      }
    default:
      return '';
  }
}

int _ev(double v) {
  final i = v.round();
  return i.isEven ? i : i + 1;
}

/// Walks the main chain source -> ... -> output.
String buildFilterDesc(NodeGraph g) {
  EffectNode? current = g.nodes.where((n) => n.kind == NodeKind.source).isEmpty
      ? null
      : g.nodes.firstWhere((n) => n.kind == NodeKind.source);
  final parts = <String>[];
  final visited = <String>{};
  while (current != null && visited.add(current.id)) {
    final f = _filterFor(current);
    if (f.isNotEmpty) parts.add(f);
    final next = g.edges
        .where((e) => e.from == current!.id)
        .map((e) => g.nodeById(e.to))
        .whereType<EffectNode>()
        .toList();
    current = next.isEmpty ? null : next.first;
  }
  return parts.join(',');
}

class GraphStore {
  static final NodeGraph graph = NodeGraph.seed();
  static final Map<String, NodeGraph> perClip = {};
  static String? selectedId;
  static String? activeClipId; // null = global (all clips)

  static NodeGraph get current => activeClipId == null
      ? graph
       : (perClip[activeClipId!] ??= NodeGraph.seed());

  static NodeGraph graphFor(String clipId) =>
      perClip[clipId] ??= NodeGraph.seed();
}
