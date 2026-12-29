# ClipForge

ClipForge is an open-source video-editing project built with **Flutter/Dart** for
its application UI and **C++** for its native media engine. The Flutter layer
provides the editor experience and project management; the native engine uses
FFmpeg libraries for media probing, frame decoding, thumbnails, playback, and
export-related operations.

> **Project status:** ClipForge is under active development. Linux desktop is
the currently configured target for the Flutter app and native C++ engine.
Android has a Flutter/Gradle scaffold, but the C++ engine is not wired into
its build yet. Windows and macOS build configurations are not included yet.
Features and platform support may change as the project develops.

## What is in the repository

- Flutter/Dart application and editor UI in `lib/`
- C++ media-engine implementation and C-compatible FFI interface in `native/`
- Linux desktop runner and CMake configuration in `linux/`
- Android Flutter project scaffold in `android/`
- Unit/widget tests in `test/` and integration tests in `integration_test/`
- Design and implementation notes in `docs/`

The native engine is loaded through Dart FFI as `libclipforge_engine.so` on
Linux. Its Linux build currently links to the system FFmpeg development
libraries. The Android Gradle project declares Android Media3 dependencies, but
that does not yet provide the C++ FFI library required by the app.

## Requirements

For the currently configured Linux desktop build, install:

- Flutter SDK with Dart **3.11.5 or newer** (the version required by
  `pubspec.yaml`)
- A supported Linux desktop environment
- CMake, a C++ compiler, Ninja, and `pkg-config`
- GTK 3 development files
- FFmpeg development libraries: `libavformat`, `libavcodec`, `libavutil`,
  `libswscale`, `libswresample`, and `libavfilter`

On Debian/Ubuntu, the native build dependencies can be installed with:

```sh
sudo apt update
sudo apt install build-essential cmake ninja-build pkg-config libgtk-3-dev \
  libavformat-dev libavcodec-dev libavutil-dev libswscale-dev \
  libswresample-dev libavfilter-dev
```

Install Flutter using the
[official Flutter installation guide](https://docs.flutter.dev/get-started/install),
then check the local toolchain:

```sh
flutter doctor -v
flutter config --enable-linux-desktop
```

## Get started

Clone the repository and fetch the Dart/Flutter packages:

```sh
git clone https://github.com/khomzy/clipforge.git
cd clipforge
flutter pub get
```

Run the app on Linux in debug mode:

```sh
flutter run -d linux
```

Build a release bundle:

```sh
flutter build linux --release
```

The release bundle is created under:

```text
build/linux/x64/release/bundle/
```

Run `flutter devices` to see which Flutter targets are available on your
machine. Builds for platforms other than Linux may compile only after their
native engine integration is implemented; they are not currently documented as
supported app targets.

## Development and tests

Format Dart code and check for analyzer issues:

```sh
dart format .
flutter analyze
```

Run the unit and widget tests:

```sh
flutter test
```

Run the integration tests on an available target:

```sh
flutter test integration_test
```

The Linux C++ engine is compiled as part of the Linux Flutter build through
`linux/CMakeLists.txt`. When changing the C++/FFI boundary, keep the exported
declarations in `native/engine/clipforge_c_api.h` consistent with the Dart
bindings in `lib/core/engine/native/native_bridge.dart`.

## Project layout

```text
android/                 Android Flutter/Gradle scaffold
docs/                    Architecture and project notes
integration_test/        End-to-end Flutter tests
lib/                     Flutter/Dart app, UI, and FFI bindings
linux/                   Linux runner and CMake build
native/engine/           C++ media engine and C API
native/third_party/      Bundled third-party source
test/                    Flutter unit and widget tests
```

## Contributing

Contributions are welcome. Before opening a pull request:

1. Check existing issues and documentation, then open an issue for substantial
   changes or new features so the approach can be discussed.
2. Keep changes focused and follow the existing Dart, C++, and CMake patterns.
3. Run `dart format .`, `flutter analyze`, and the relevant tests.
4. Describe the change, how it was tested, and any platform limitations in the
   pull request.

If you change native dependencies or bundle third-party code, document the
dependency and preserve its license and attribution requirements.

## License

Except for third-party components, ClipForge's original source code is licensed
under the GNU Affero General Public License, version 3. See [LICENSE](LICENSE).
Third-party components retain their own licenses; for example,
`native/third_party/miniaudio.h` provides its applicable licensing choices.

For a separate commercial license, contact
[@khomzy](https://github.com/khomzy).
