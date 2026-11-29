/// إدارة التوجيه الحي للقبة عبر مستشعرات الهاتف (البوصلة والميل).
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_compass/flutter_compass.dart';

/// حالة مستشعر التوجيه.
enum CompassState { unavailable, denied, active }

/// أصغر تغيير في الاتجاه يُمرَّر إلى الرسام (بالدرجات).
/// القيم الأصغر ضجيج مستشعر ولا تغيّر المشهد بصريًا.
const double kMinHeadingDeltaDeg = 0.5;

double _angularDelta(double a, double b) {
  final diff = (a - b).abs() % 360.0;
  return diff > 180.0 ? 360.0 - diff : diff;
}

/// يدير استقبال اتجاه الهاتف (Heading) ويُمرّره للرسام.
/// إذا تعطل المستشعر، تُبلغ الحالة ويُترك التحكم اليدوي سائدًا.
class OrientationManager {
  OrientationManager();
  StreamSubscription<CompassEvent>? _subscription;
  double? _lastHeading;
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
        final next = event.heading;
        if (next == null) {
          _lastHeading = null;
          heading.value = null;
          if (state.value != CompassState.unavailable) {
            state.value = CompassState.unavailable;
          }
          return;
        }
        // تجاهل ضجيج الحسّاس: لا نُعيد رسم القبة من أجل أجزاء الدرجة.
        if (_lastHeading != null &&
            _angularDelta(next, _lastHeading!) < kMinHeadingDeltaDeg) {
          return;
        }
        _lastHeading = next;
        heading.value = next;
        if (state.value != CompassState.active) {
          state.value = CompassState.active;
        }
      },
      onError: (_) {
        _lastHeading = null;
        heading.value = null;
        state.value = CompassState.denied;
      },
      cancelOnError: false,
    );
  }

  /// يوقف الاستماع ويُطلق الموارد.
  void stop() {
    _subscription?.cancel();
    _subscription = null;
    _lastHeading = null;
    heading.value = null;
    state.value = CompassState.unavailable;
  }

  void dispose() {
    stop();
    heading.dispose();
    state.dispose();
  }
}
