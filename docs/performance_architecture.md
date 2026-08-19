# ClipForge Performance & Rendering Architecture

## Current Technology Stack

### Core Rendering Engine
- **Native C/C++ Engine**: `libclipforge_engine` (FFmpeg-based)
  - Video decoding via FFmpeg libavcodec
  - Hardware acceleration: VideoToolbox (macOS/iOS), NVDEC (NVIDIA), VAAPI (Linux)
  - Real-time filter graph processing
  - Multi-threaded frame extraction

- **Flutter Frontend**: 
  - Skia GPU renderer (default)
  - Impeller engine (optional on iOS/Android for better performance)
  - CustomPainter for UI elements (waveforms, nodes, color wheels)

### Data Flow
```
[Native C++ Engine] 
    ↓ (FFI - Foreign Function Interface)
[Dart Native Bridge] 
    ↓ (RGBA pixel buffers)
[Flutter ui.Image] 
    ↓ (Skia GPU)
[Screen Display]
```

---

## Performance Bottlenecks & Solutions

### 🔴 CRITICAL Issues

#### 1. **Frame Decoding Latency**
**Problem**: Each frame request goes through FFI → decode → pixel transfer → Dart → Flutter
**Solution**: 
- Implement **frame pre-fetching** with ring buffer
- Use **zero-copy texture sharing** where possible
- Add **GPU texture cache** in native layer

#### 2. **UI Thread Blocking**
**Problem**: Heavy CustomPainter operations block render thread
**Solution**:
- Move waveform rendering to **isolates**
- Cache rendered waveforms as images
- Use **Layer** compositing for node graph

#### 3. **Memory Pressure**
**Problem**: Multiple ui.Image instances cause GC pressure
**Solution**:
- Implement **frame pool** with reference counting
- Use **dispose patterns** aggressively
- Limit cache size with LRU eviction

---

## 🚀 Optimization Roadmap

### Phase 1: Immediate Wins (1-2 weeks)

#### A. Enable Impeller Engine
```yaml
# android/app/src/main/AndroidManifest.xml
<manifest>
  <application>
    <meta-data
      android:name="io.flutter.embedded_views_preview"
      android:value="true" />
    <meta-data
      android:name="flutter.impeller.enabled"
      android:value="true" />
  </application>
</manifest>
```

```swift
// ios/Runner/Info.plist
<key>FLTEnableImpeller</key>
<true/>
```

**Impact**: 30-50% smoother UI rendering, especially on iOS

#### B. Add Isolate-Based Waveform Generation
```dart
// lib/engine/waveform_isolate.dart
import 'dart:isolate';

class WaveformIsolate {
  static Future<Uint8List> generateWaveform(
    String audioPath, 
    int width, 
    int height
  ) async {
    final receivePort = ReceivePort();
    await Isolate.spawn(_generateTask, {
      'path': audioPath,
      'width': width,
      'height': height,
      'sendPort': receivePort.sendPort,
    });
    
    final result = await receivePort.first;
    return result as Uint8List;
  }
}
```

**Impact**: No UI stutter during waveform rendering

#### C. Frame Cache with LRU Eviction
```dart
// lib/engine/frame_cache.dart
class FrameCache {
  final Map<String, ui.Image> _cache = {};
  final List<String> _accessOrder = [];
  final int maxSize;
  
  FrameCache({this.maxSize = 100});
  
  void put(String key, ui.Image image) {
    if (_cache.length >= maxSize) {
      final oldestKey = _accessOrder.removeAt(0);
      _cache[oldestKey]?.dispose();
      _cache.remove(oldestKey);
    }
    _cache[key] = image;
    _accessOrder.remove(key);
    _accessOrder.add(key);
  }
  
  ui.Image? get(String key) {
    if (!_cache.containsKey(key)) return null;
    _accessOrder.remove(key);
    _accessOrder.add(key);
    return _cache[key];
  }
}
```

**Impact**: 60-80% reduction in decode calls during scrubbing

---

### Phase 2: Advanced Optimizations (2-4 weeks)

#### D. Zero-Copy Texture Sharing (Platform-Specific)

**iOS/macOS (CVPixelBuffer + Metal)**
```cpp
// In native engine
CVPixelBufferRef CreatePixelBuffer(int width, int height) {
  CVPixelBufferRef pixelBuffer;
  CVPixelBufferCreate(
    kCFAllocatorDefault,
    width, height,
    kCVPixelFormatType_32BGRA,
    NULL,
    &pixelBuffer
  );
  return pixelBuffer;
}

// Share with Flutter via TextureRegistry
// Flutter displays via Texture widget (zero-copy)
```

**Android (SurfaceTexture + OpenGL)**
```cpp
// Use ANativeWindow + AHardwareBuffer
// Direct GPU texture sharing with Flutter
```

**Impact**: 90% reduction in frame copy overhead

#### E. FFmpeg Filter Graph Optimization
```cpp
// Build hardware-accelerated filter chains
// Example: tonemapping + scale + format conversion in single pass
avfilter_graph_parse2(
  filter_graph,
  "hwupload,scale_cuda=1920:1080,tonemap_cuda=format=nv12",
  &inputs, &outputs
);
```

**Impact**: 3-5x faster effect processing with GPU

#### F. Timeline Virtualization
```dart
// Only render visible clips + padding
class VirtualizedTimeline extends StatefulWidget {
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final visibleRange = _calculateVisibleRange(constraints);
        return ClipRect(
          child: CustomPaint(
            painter: TimelinePainter(
              clips: _clipsInRange(visibleRange),
            ),
          ),
        );
      },
    );
  }
}
```

**Impact**: Smooth timeline with 1000+ clips

---

### Phase 3: World-Class Features (1-2 months)

#### G. Real-Time Proxy Workflow
```dart
class ProxyManager {
  Future<void> generateProxies(List<String> mediaPaths) async {
    // Generate low-res H.264 proxies (720p, 10 Mbps)
    // Store in project/.proxies/
    // Auto-switch proxy/original based on zoom level
  }
}
```

**Impact**: Smooth editing of 8K footage on any hardware

#### H. Multi-Threaded Rendering Pipeline
```cpp
// Native engine threading model
class RenderPipeline {
  std::vector<std::thread> decodeThreads;
  std::vector<std::thread> filterThreads;
  std::queue<FrameTask> taskQueue;
  
  void processFrame(FrameTask task) {
    // Parallel decode + filter + composite
  }
};
```

**Impact**: Utilize all CPU cores for maximum throughput

#### I. GPU-Accelerated Node Compositing
```cpp
// Use OpenGL/Vulkan/Metal for node graph rendering
// All effects processed on GPU in single shader pass
void renderNodeGraph(Node* root, Framebuffer& output) {
  // Bind all textures
  // Execute compute shader for entire graph
  // Single GPU submission
}
```

**Impact**: Real-time playback with 50+ effect nodes

---

## Recommended Dependencies

Add to `pubspec.yaml`:

```yaml
dependencies:
  flutter:
    sdk: flutter
  
  # Native interop
  ffi: ^2.1.2
  ffigen: ^11.0.0  # Auto-generate FFI bindings
  
  # Performance
  isolate: ^2.1.1
  quiver: ^3.2.2  # LRU cache utilities
  
  # Media
  video_player: ^2.8.2  # Fallback player
  audio_session: ^0.1.18
  
  # GPU compute (experimental)
  flutter_gpu: ^0.1.0  # Direct GPU access
  
dev_dependencies:
  flutter_test:
    sdk: flutter
  benchmark_harness: ^2.2.2  # Performance testing
```

---

## Build Configuration for Maximum Performance

### Android (`android/app/build.gradle`)
```gradle
android {
  compileSdkVersion 34
  
  defaultConfig {
    ndk {
      abiFilters 'armeabi-v7a', 'arm64-v8a', 'x86_64'
    }
  }
  
  buildTypes {
    release {
      minifyEnabled true
      shrinkResources true
      ndk {
        debugSymbolLevel 'FULL'
      }
    }
  }
  
  // Enable hardware acceleration
  aaptOptions {
    cruncherEnabled false
  }
}

// Enable R8 full mode
android.enableR8.fullMode=true
```

### iOS (`ios/Runner.xcodeproj/project.pbxproj`)
```
OTHER_LDFLAGS = (
  "-framework", "Metal",
  "-framework", "VideoToolbox",
  "-framework", "CoreMedia"
);

GCC_OPTIMIZATION_LEVEL = "-O3";
CLANG_ENABLE_OBJC_ARC = YES;
ENABLE_NS_ASSERTIONS = NO;
```

### Linux/Windows/Mac (CMake)
```cmake
set(CMAKE_BUILD_TYPE Release)
set(CMAKE_CXX_FLAGS_RELEASE "-O3 -march=native -mtune=native")

# Enable SIMD
set(CMAKE_CXX_FLAGS "${CMAKE_CXX_FLAGS} -msse4.2 -mavx2")

# Link optimized libraries
find_package(FFmpeg REQUIRED COMPONENTS avcodec avformat avutil swscale)
find_package(nv-codec-headers)  # NVIDIA hardware encoding
```

---

## Performance Benchmarks (Target)

| Operation | Current | Optimized | Target |
|-----------|---------|-----------|--------|
| 4K Frame Decode | 45ms | 15ms | 8ms |
| Timeline Scrub Latency | 200ms | 50ms | 16ms (1 frame) |
| Waveform Generation | 2s | 200ms | 50ms |
| Effect Chain (10 nodes) | 500ms | 100ms | 33ms (30fps) |
| Export Speed (H.264) | 0.5x realtime | 2x realtime | 4x realtime |
| Memory Usage (1hr project) | 2GB | 800MB | 400MB |

---

## Monitoring & Profiling Tools

### Flutter DevTools
```bash
flutter pub global activate devtools
flutter pub global run devtools
```

**Metrics to Track**:
- Frame raster time (< 16ms for 60fps)
- Memory allocation rate
- Garbage collection pauses
- GPU memory usage

### Native Profiling
- **Android**: Systrace, Perfetto
- **iOS**: Instruments (Time Profiler, Allocations)
- **Linux**: perf, valgrind
- **Windows**: Windows Performance Analyzer

### Custom Metrics Dashboard
```dart
class PerformanceMonitor {
  static final _metrics = <String, List<double>>{};
  
  static void record(String metric, double valueMs) {
    _metrics.putIfAbsent(metric, () => []).add(valueMs);
    if (_metrics[metric]!.length > 1000) {
      _metrics[metric]!.removeAt(0);
    }
  }
  
  static double average(String metric) {
    final values = _metrics[metric] ?? [];
    return values.isEmpty ? 0 : values.reduce((a, b) => a + b) / values.length;
  }
}
```

---

## Quick Win Checklist

- [ ] Enable Impeller engine on iOS/Android
- [ ] Add frame cache with LRU eviction
- [ ] Move waveform generation to isolates
- [ ] Implement timeline virtualization
- [ ] Add proxy workflow for 4K+ footage
- [ ] Optimize FFI calls (batch operations)
- [ ] Reduce image dispose/create cycles
- [ ] Add performance monitoring dashboard
- [ ] Configure release builds with max optimizations
- [ ] Profile and fix top 3 bottlenecks

---

## Conclusion

ClipForge has a solid foundation with its native C++ engine + Flutter frontend architecture. The key to world-class performance is:

1. **Minimize data copying** between native and Dart layers
2. **Leverage GPU** for all heavy operations
3. **Parallelize** decode, filter, and composite operations
4. **Cache aggressively** but intelligently (LRU, size-limited)
5. **Profile continuously** and optimize hot paths

With these optimizations, ClipForge can achieve **real-time 4K playback**, **instant timeline scrubbing**, and **professional-grade export speeds** that rival DaVinci Resolve and Adobe Premiere.
