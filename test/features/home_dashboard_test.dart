import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:noor/features/home/home_dashboard_screen.dart';

void main() {
  testWidgets('home dashboard renders search and the daily cards', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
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

    expect(find.text('ابحث في القرآن والحديث…'), findsOneWidget);
    expect(find.text('الصلاة القادمة'), findsOneWidget);
    expect(find.text('آية اليوم'), findsOneWidget);
    expect(find.text('حديث اليوم'), findsOneWidget);
    expect(find.text('متابعة القراءة والاستماع'), findsOneWidget);

    // إزالة الشاشة يوقف مؤقّت العدّاد الدوري.
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
