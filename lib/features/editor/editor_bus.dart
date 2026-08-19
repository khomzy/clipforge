import 'package:flutter/foundation.dart';

/// Temporary lightweight bridge between editor panels.
/// Will be replaced by proper editor state (Riverpod/Bloc)
/// once the command system milestone lands.
class EditorBus {
  static String filterDesc = '';
  static final ValueNotifier<int> filtersVersion = ValueNotifier<int>(0);

  static final ValueNotifier<int> positionUs = ValueNotifier<int>(0);
  static final ValueNotifier<int> seekRequest = ValueNotifier<int>(-1);
  static final ValueNotifier<int> mediaVersion = ValueNotifier<int>(0);

  static void publishFilters(String desc) {
    filterDesc = desc;
    filtersVersion.value++;
  }

  static void publishPosition(int us) {
    positionUs.value = us;
  }

  static void requestSeek(int us) {
    seekRequest.value = us;
  }

  static void publishMedia() {
    mediaVersion.value++;
  }
}
