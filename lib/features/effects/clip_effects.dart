import 'dart:io';

const fontCandidates = [
  '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
  '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',
  '/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf',
  '/usr/share/fonts/truetype/ubuntu/Ubuntu-R.ttf',
  '/usr/share/fonts/truetype/freefont/FreeSans.ttf',
  '/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf',
  '/usr/share/fonts/TTF/DejaVuSans.ttf',
];

const textColors = ['white', 'yellow', 'cyan', 'red', 'green', 'orange'];

String? findFont() {
  for (final f in fontCandidates) {
    if (File(f).existsSync()) return f;
  }
  return null;
}

int _even(double v) {
  final i = v.round();
  return i.isEven ? i : i + 1;
}

String clipFilterDesc(
  Map<String, dynamic> fx, {
  double inSec = 0,
  double durSec = 0,
}) {
  double d(String k, [double def = 0]) => (fx[k] as num?)?.toDouble() ?? def;
  final parts = <String>[];

  final z = d('zoom', 1);
  if ((z - 1).abs() > 0.001) {
    parts.add('scale=trunc(iw*$z/2)*2:trunc(ih*$z/2)*2');
  }
  final r = d('rotate');
  if (r.abs() > 0.001) {
    parts.add('rotate=${(r * 3.14159265 / 180).toStringAsFixed(4)}');
  }
  final cw = d('cropW');
  final ch = d('cropH');
  if (cw > 0 && ch > 0) {
    parts.add(
        'crop=${_even(cw)}:${_even(ch)}:${d('cropX').round()}:${d('cropY').round()}');
  }
  final b = d('brightness');
  final c = d('contrast', 1);
  final s = d('saturation', 1);
  if (b.abs() > 0.001 || (c - 1).abs() > 0.001 || (s - 1).abs() > 0.001) {
    parts.add('eq=brightness=${b.toStringAsFixed(3)}'
        ':contrast=${c.toStringAsFixed(3)}'
        ':saturation=${s.toStringAsFixed(3)}');
  }
  final bl = d('blur');
  if (bl > 0.001) parts.add('gblur=sigma=${bl.toStringAsFixed(2)}');
  final fi = d('fadeIn');
  if (fi > 0.001) {
    parts.add(
        'fade=t=in:st=${inSec.toStringAsFixed(3)}:d=${fi.toStringAsFixed(3)}');
  }
  final fo = d('fadeOut');
  if (fo > 0.001) {
    final st = inSec + durSec - fo;
    parts.add(
        'fade=t=out:st=${st.toStringAsFixed(3)}:d=${fo.toStringAsFixed(3)}');
  }
  if ((fx['vignette'] as num? ?? 0) > 0) parts.add('vignette=PI/5');
  if ((fx['border'] as num? ?? 0) > 0) {
    parts.add('drawbox=x=0:y=0:w=iw:h=ih:color=white@0.85:t=8');
  }
  if ((fx['watermark'] as num? ?? 0) > 0) {
    final font = findFont();
    final fp = font != null ? 'fontfile=$font' : 'font=Sans';
    parts.add("drawtext=$fp:text='ClipForge'"
        ":fontcolor=white@0.6:fontsize=28:x=w-tw-16:y=h-th-16");
  }
  return parts.join(',');
}

/// Rich drawtext with color / position / alpha / outline.
String textOverlayDesc(Map<String, dynamic> fx) {
  final font = findFont();
  final fp = font != null ? 'fontfile=$font' : 'font=Sans';
  final raw = (fx['text'] as String? ?? 'ClipForge');
  final safe = raw.replaceAll(RegExp(r"['\\:,%|]"), ' ');
  final size = (fx['size'] as num?)?.toInt() ?? 48;
  final ci = ((fx['color'] as num?)?.toInt() ?? 0) % textColors.length;
  final color = textColors[ci];
  final alpha = ((fx['alpha'] as num?)?.toDouble() ?? 1).clamp(0.05, 1);
  final pos = (fx['pos'] as num?)?.toInt() ?? 0;
  final outline = (fx['outline'] as num? ?? 0) > 0;

  String xy;
  switch (pos) {
    case 1: xy = 'x=(w-text_w)/2:y=h*0.06'; break;
    case 2: xy = 'x=(w-text_w)/2:y=h-th-h*0.06'; break;
    case 3: xy = 'x=w*0.04:y=(h-text_h)/2'; break;
    case 4: xy = 'x=w-tw-w*0.04:y=(h-text_h)/2'; break;
    default: xy = 'x=(w-text_w)/2:y=(h-text_h)/2';
  }
  final border = outline ? ':borderw=3:bordercolor=black' : '';
  return "drawtext=$fp:text='$safe':fontcolor=$color@$alpha"
      ":fontsize=$size:$xy$border";
}

String sanitizeDesc(String d) => d.replaceAll('|', ' ').replaceAll('\n', ' ');
