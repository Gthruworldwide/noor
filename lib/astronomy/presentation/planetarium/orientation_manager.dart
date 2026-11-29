/// إدارة التوجيه الحي للقبة عبر مستشعرات الهاتف (البوصلة والميل).
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_compass/flutter_compass.dart';

/// حالة مستشعر التوجيه.
enum CompassState { unavailable, denied, active }

/// يدير استقبال اتجاه الهاتف (Heading) ويupplyه للرسام.
/// إذا تعطل المستشعر، تُبلغ الحالة ويُترك التحكم اليدوي سائدًا.
class OrientationManager {
  OrientationManager();
  StreamSubscription<CompassEvent>? _subscription;
  final ValueNotifier<double?> heading = ValueNotifier<double?>(null);
  final ValueNotifier<CompassState> state = ValueNotifier<CompassState>(
    CompassState.unavailable,
  );

  /// يبدأ الاستماع إلى البوصلة. آمن للاستدعاء المتكرر.
  void start() {
    stop();
    final events = FlutterCompass.events;
    if (events == null) {
      state.value = CompassState.unavailable;
      return;
    }
    _subscription = events.listen(
      (event) {
        if (event.heading == null) return;
        heading.value = event.heading!;
        if (state.value != CompassState.active) {
          state.value = CompassState.active;
        }
      },
      onError: (_) {
        state.value = CompassState.denied;
      },
      cancelOnError: false,
    );
  }

  /// يوقف الاستماع ويُطلق الموارد.
  void stop() {
    _subscription?.cancel();
    _subscription = null;
    heading.value = null;
    state.value = CompassState.unavailable;
  }

  void dispose() {
    stop();
    heading.dispose();
    state.dispose();
  }
}
