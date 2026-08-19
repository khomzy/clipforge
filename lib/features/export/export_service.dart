import '../../core/models/project.dart';
import '../effects/clip_effects.dart';
import '../effects/node_model.dart';

/// Converts the typed timeline into the C++ render-plan protocol:
///   V|path|in_us|dur_us|desc   video span
///   G|dur_us|desc              black gap (may carry text overlays)
///   A|path|in_us|dur_us        audio span
///   S|dur_us                   silence
class ExportPlan {
  static String build(ClipForgeProject p) {
    final lines = <String>[];
    final total = p.timeline.durationUs;
    if (total <= 0) return '';

    final videoClips = <TimelineClip>[];
    final textClips = <TimelineClip>[];
    final audioClips = <TimelineClip>[];
    for (final t in p.timeline.tracks) {
      for (final c in t.clips) {
        if (t.type == 'video') {
          videoClips.add(c);
        } else if (t.type == 'text') {
          textClips.add(c);
        } else if (t.type == 'audio') {
          audioClips.add(c);
        }
      }
    }
    videoClips.sort((a, b) => a.startUs.compareTo(b.startUs));
    audioClips.sort((a, b) => a.startUs.compareTo(b.startUs));

    // Split the video domain at every video/text boundary so each
    // span has a constant source + constant filter description.
    final bounds = <int>{0, total};
    for (final c in [...videoClips, ...textClips]) {
      if (c.startUs >= 0 && c.startUs <= total) bounds.add(c.startUs);
      if (c.endUs >= 0 && c.endUs <= total) bounds.add(c.endUs);
    }
    final sorted = bounds.toList()..sort();

    for (int i = 0; i < sorted.length - 1; i++) {
      final a = sorted[i];
      final b = sorted[i + 1];
      if (b - a < 1000) continue;

      TimelineClip? vc;
      for (final c in videoClips) {
        if (a >= c.startUs && a < c.endUs) {
          vc = c;
          break;
        }
      }

      final desc = StringBuffer();
      if (vc != null) {
        final fx = clipFilterDesc(vc.effects,
            inSec: vc.inUs / 1000000,
            durSec: vc.durationUs / 1000000);
        if (fx.isNotEmpty) desc.write(fx);
      }
      for (final tc in textClips) {
        if (a >= tc.startUs && a < tc.endUs) {
          final td = textOverlayDesc(tc.effects);
          if (td.isNotEmpty) {
            if (desc.isNotEmpty) desc.write(',');
            desc.write(td);
          }
        }
      }
      final d = sanitizeDesc(desc.toString());

      if (vc != null) {
        final asset = p.assetById(vc.assetId);
        if (asset != null) {
          lines.add(
              'V|${asset.originalPath}|${vc.inUs + (a - vc.startUs)}|${b - a}|$d');
          continue;
        }
      }
      lines.add('G|${b - a}|$d');
    }

    // Audio domain: sequential clips with silence gaps.
    int cursor = 0;
    for (final c in audioClips) {
      if (c.startUs > cursor) lines.add('S|${c.startUs - cursor}');
      final asset = p.assetById(c.assetId);
      if (asset != null) {
        lines.add('A|${asset.originalPath}|${c.inUs}|${c.durationUs}');
      } else {
        lines.add('S|${c.durationUs}');
      }
      cursor = c.endUs;
    }
    if (cursor < total) lines.add('S|${total - cursor}');

    return lines.join('\n');
  }
}
