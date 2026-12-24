import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:noor/features/home/home_dashboard_screen.dart';

Future<void> pumpDashboard(WidgetTester tester, Size size) async {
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

bool hasTwoExpandedColumns(WidgetTester tester) {
  for (final element in find.byType(Row).evaluate()) {
    final row = element.widget as Row;
    if (row.children.length == 2 &&
        row.children.every((child) => child is Expanded)) {
      return true;
    }
  }
  return false;
}

void main() {
  testWidgets('home dashboard is single column on phone (390x844)', (tester) async {
    await pumpDashboard(tester, const Size(390, 844));
    expect(find.byType(ListView), findsOneWidget);
    expect(hasTwoExpandedColumns(tester), isFalse);
  });

  testWidgets('home dashboard uses two columns on desktop (1366x768)', (
    tester,
  ) async {
    await pumpDashboard(tester, const Size(1366, 768));
    expect(find.byType(ListView), findsNothing);
    expect(hasTwoExpandedColumns(tester), isTrue);
  });

  // إزالة الشاشة يوقف مؤقّت العدّاد الدوري.
  testWidgets('teardown disposes the dashboard ticker', (tester) async {
    await pumpDashboard(tester, const Size(390, 844));
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
