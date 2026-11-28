import 'dart:async';

import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/di.dart';

/// الإقلاع لا ينتظر أي خدمة: الواجهة تُرسم أولًا، ثم تُهيّأ الخدمات
/// في خلفية غير حاجبة بعد الإطار الأول. لا يوجد await قبل runApp،
/// فلا يمكن لقاعدة بيانات أو شبكة أو إشعارات أو منطقة زمنية تأخير Splash.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const NoorApp());

  WidgetsBinding.instance.addPostFrameCallback((_) {
    // لا حاجة إلى preserve(): غيابه يسمح برسم الإطار الأول فورًا.
    // remove() هنا آمن حتى إن لم يُستدعَ preserve()؛ مجرد no-op في هذه الحالة.
    FlutterNativeSplash.remove();
    unawaited(_bootstrapAfterFirstFrame());
  });
}

Future<void> _bootstrapAfterFirstFrame() async {
  try {
    await initServices();
  } catch (_) {
    // كل خطوة محمية داخل initServices؛ هذا الدرع الإضافي يمنع أي استثناء
    // غير متوقع من الوصول إلى منطقة Async غير المعالجة بعد رسم الواجهة.
  }
}
