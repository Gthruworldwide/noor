import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:noor/core/surah_names.dart';
import 'package:noor/features/home/home_dashboard_screen.dart';

Future<void> _pumpHome(
  WidgetTester tester, {
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  // التحميل يقرأ أصولًا حقيقية (القرآن وأرشيف الحديث) لذلك نحتاج زمنًا حقيقيًا.
  await tester.runAsync(() async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const Scaffold(body: HomeDashboardScreen()),
      ),
    );
    await Future<void>.delayed(const Duration(seconds: 3));
    await tester.pump();
  });
}

void main() {
  test('withSurahPrefix never duplicates the word surah', () {
    expect(withSurahPrefix('الفاتحة'), 'سورة الفاتحة');
    expect(withSurahPrefix('سُورَةُ ٱلْفَاتِحَةِ'), 'سُورَةُ ٱلْفَاتِحَةِ');
    expect(withSurahPrefix('سورة البقرة'), 'سورة البقرة');
    expect(withSurahPrefix('سُورَةُ البَقَرَةِ'), 'سُورَةُ البَقَرَةِ');

    // كل أسماء السور الـ114 تبدأ أصلًا بكلمة «سورة» فلا يُضاف لها بادئة ثانية.
    for (var n = 1; n <= 114; n++) {
      final name = surahNameAr(n);
      expect(
        withSurahPrefix(name),
        name,
        reason: 'surah $n must not be prefixed twice',
      );
    }
  });

  testWidgets('home dashboard renders search and the daily cards', (
    tester,
  ) async {
    await _pumpHome(tester);

    expect(find.text('ابحث في القرآن والحديث…'), findsOneWidget);
    expect(find.text('الصلاة القادمة'), findsOneWidget);
    expect(find.text('آية اليوم'), findsOneWidget);
    expect(find.text('حديث اليوم'), findsOneWidget);
    expect(find.text('متابعة القراءة والاستماع'), findsOneWidget);

    // لا يوجد صف أيقونات بحث/إعدادات مكرر داخل جسم الصفحة؛ البحث الموحد وحده.
    expect(find.byIcon(Icons.search), findsOneWidget);
    expect(find.byIcon(Icons.settings_outlined), findsNothing);
    expect(find.byIcon(Icons.settings), findsNothing);
    expect(find.byTooltip('الفهرس الشامل'), findsOneWidget);

    // إزالة الشاشة يوقف مؤقّت العدّاد الدوري.
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('continue listening card keeps the surah name unprefixed twice', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'last_recitation_surah': 1});
    await _pumpHome(tester, size: const Size(390, 1800));

    expect(find.text('متابعة الاستماع: ${surahNameAr(1)}'), findsOneWidget);
    expect(find.textContaining('سورة سُورَةُ'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
