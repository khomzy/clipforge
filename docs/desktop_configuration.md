# 🖥️ ClipForge Desktop Platform Configuration

## Current Desktop Status

### ✅ Supported Platforms
- **Linux** (GTK) - Fully configured with native C++ engine integration
- **Windows** - Not yet enabled
- **macOS** - Not yet enabled

### 🏗️ Native Engine Architecture

The app uses a **hybrid architecture**:
```
Flutter (Dart UI) 
    ↓ FFI (Foreign Function Interface)
Native C++ Bridge (libclipforge_engine.so)
    ↓ FFmpeg + Custom C++
Hardware Acceleration (VA-API, NVDEC, VideoToolbox)
```

## Linux Configuration (Current)

### Build System: CMake
- **File**: `/workspace/linux/CMakeLists.txt`
- **Engine**: `libclipforge_engine.so` (shared library)
- **Dependencies**: FFmpeg (libavformat, libavcodec, libavutil, libswscale, libswresample, libavfilter)
- **Renderer**: Skia (default GTK backend)

### Native Source Files
Located in `/workspace/native/engine/`:
- `clipforge_c_api.cpp/h` - C API bridge for FFI
- `decoder.cpp` - Hardware-accelerated video decoding
- `export.cpp` - Rendering and encoding pipeline
- `playback.cpp` - Real-time playback engine
- `waveform.cpp` - Audio waveform generation
- `thumbnail.cpp` - Frame extraction for thumbnails
- `media_probe.cpp` - Media file analysis

### Performance Features Already Implemented
1. **Hardware Decoding**: VA-API (Linux), NVDEC (NVIDIA), VAAPI (Intel)
2. **Multi-threaded Processing**: Parallel frame decoding
3. **GPU-Accelerated Filters**: FFmpeg filter graphs
4. **Zero-Copy Buffers**: Direct memory sharing between C++ and Dart

## Windows Configuration (To Be Added)

### Required Steps
1. Enable Windows desktop support:
```bash
flutter config --enable-windows-desktop
flutter create --platforms=windows .
```

2. Update `windows/CMakeLists.txt` to include:
```cmake
add_library(clipforge_engine SHARED
  ../native/engine/clipforge_c_api.cpp
  ../native/engine/decoder.cpp
  ../native/engine/export.cpp
  # ... other files
)

target_link_libraries(clipforge_engine PRIVATE
  avformat avcodec avutil swscale swresample
  d3d11 dxgi  # For DirectX hardware acceleration
)
```

3. Install FFmpeg for Windows:
```bash
# Use vcpkg or download pre-built binaries
vcpkg install ffmpeg:x64-windows
```

### Windows-Specific Optimizations
- **DirectX 11/12**: GPU acceleration via D3D11VA
- **NVENC**: NVIDIA hardware encoding
- **QuickSync**: Intel hardware encoding
- **Media Foundation**: Windows native codec support

## macOS Configuration (To Be Added)

### Required Steps
1. Enable macOS desktop support:
```bash
flutter config --enable-macos-desktop
flutter create --platforms=macos .
```

2. Update `macos/Podfile` to include native engine:
```ruby
target 'Runner' do
  # Add C++ engine compilation
end
```

3. Create `macos/ClipForge-Engine.xcodeproj` for native C++ build

### macOS-Specific Optimizations
- **VideoToolbox**: Apple hardware decoding/encoding
- **Metal**: GPU acceleration via Metal framework
- **Core Image**: Built-in filter pipeline
- **ProRes**: Native ProRes encoding support

## Renderer Options

### Current: Skia (Default)
- Cross-platform GPU renderer
- OpenGL/Vulkan/Metal backends
- Good performance, mature ecosystem

### Optional: Impeller (Recommended for Mobile, Experimental for Desktop)
- Flutter's new renderer
- Better performance on iOS/Android
- Limited desktop support (currently iOS/Android only)

Enable Impeller (if supported):
```dart
// main.dart
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Impeller not yet available for desktop
  runApp(const ClipForgeApp());
}
```

## Performance Optimization Checklist

### ✅ Already Implemented (Linux)
- [x] Native C++ engine with FFI
- [x] FFmpeg hardware acceleration (VA-API)
- [x] Multi-threaded decoding
- [x] Zero-copy pixel buffers
- [x] CMake build system integration

### ⏳ To Implement
- [ ] Windows platform support
- [ ] macOS platform support
- [ ] DirectX 11/12 acceleration (Windows)
- [ ] VideoToolbox acceleration (macOS)
- [ ] Proxy workflow for 8K footage
- [ ] Frame cache with LRU eviction
- [ ] Isolate-based waveform generation
- [ ] Timeline virtualization for 1000+ clips

## Building for Desktop

### Linux
```bash
# Debug build
flutter build linux

# Release build (optimized)
flutter build linux --release

# The binary will be at: build/linux/x64/release/bundle/clipforge
```

### Windows (After Setup)
```bash
flutter build windows --release
```

### macOS (After Setup)
```bash
flutter build macos --release
```

## Distribution

### Linux
- **AppImage**: Universal Linux package
- **DEB**: Debian/Ubuntu packages
- **RPM**: Fedora/RHEL packages
- **Flatpak**: Sandbox distribution

### Windows
- **MSI Installer**: Professional installer
- **Portable EXE**: No-install version
- **Microsoft Store**: App store distribution

### macOS
- **DMG**: Disk image distribution
- **PKG**: Installer package
- **Mac App Store**: App store distribution
- **Notarization**: Required for macOS Catalina+

## System Requirements

### Minimum
- **OS**: Ubuntu 20.04+ / Windows 10 / macOS 11+
- **CPU**: Quad-core 2.0 GHz
- **RAM**: 8 GB
- **GPU**: Integrated graphics (Intel HD 5000+)
- **Storage**: 500 MB free space

### Recommended
- **OS**: Ubuntu 22.04+ / Windows 11 / macOS 12+
- **CPU**: 8-core 3.0 GHz+ (AMD Ryzen 7 / Intel i7)
- **RAM**: 16-32 GB
- **GPU**: Dedicated (NVIDIA GTX 1660+ / AMD RX 5600+)
- **Storage**: SSD with 2+ GB free space

### Professional Workstations
- **CPU**: AMD Threadripper / Intel Xeon
- **RAM**: 64-128 GB
- **GPU**: NVIDIA RTX 3080+ / AMD RX 6900 XT
- **Storage**: NVMe SSD RAID array

## Troubleshooting

### Common Issues

**FFmpeg not found (Linux)**:
```bash
sudo apt-get install libavformat-dev libavcodec-dev libavutil-dev \
                     libswscale-dev libswresample-dev libavfilter-dev
```

**Hardware acceleration not working**:
```bash
# Check VA-API status
vainfo

# Install Intel drivers
sudo apt-get install intel-media-driver

# Install NVIDIA drivers
sudo apt-get install nvidia-driver-525
```

**Build fails on Windows**:
```bash
# Install Visual Studio Build Tools
# Install vcpkg and FFmpeg
vcpkg install ffmpeg:x64-windows
```

**Performance issues**:
1. Enable hardware acceleration in settings
2. Reduce playback resolution to 1/2 or 1/4
3. Use proxy workflow for 4K+ footage
4. Close other GPU-intensive applications

## Next Steps

1. **Immediate**: Test current Linux build performance
2. **Short-term**: Add Windows platform support
3. **Medium-term**: Add macOS platform support
4. **Long-term**: Implement advanced optimizations (proxy workflow, frame caching)

## Resources

- [Flutter Desktop Documentation](https://docs.flutter.dev/desktop)
- [FFmpeg LibavCoder Documentation](https://ffmpeg.org/documentation.html)
- [VA-API Programming Guide](https://www.intel.com/content/www/us/en/develop/documentation/va-api-programming-guide.html)
- [Flutter FFI Documentation](https://dart.dev/guides/libraries/c-interop)
