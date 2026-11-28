import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/astronomy/data/egyptian_heritage_catalog.dart';
import 'package:noor/astronomy/models/sky_models.dart';
import 'package:noor/astronomy/presentation/birth_sky_share_card.dart';
import 'package:noor/astronomy/presentation/design/sky_numbers.dart';
import 'package:noor/astronomy/presentation/design/sky_painters.dart';
import 'package:noor/astronomy/presentation/egyptian_heritage_screen.dart';
import 'package:noor/core/theme.dart';

/// خزنة أصول ثابتة حتى لا يعتمد اختبار التراث على إدخال/إخراج الملفات داخل
/// منطقة [FakeAsync] الخاصة بـ `testWidgets`.
class _FixedBundle extends AssetBundle {
  _FixedBundle(this.raw);

  final String raw;

  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(utf8.encode(raw));
}

Widget _app(Widget child, {double textScale = 1, bool scrollChild = true}) =>
    MaterialApp(
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: AppTheme.build(Brightness.dark),
      builder: (context, widget) => Directionality(
        textDirection: TextDirection.rtl,
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            disableAnimations: true,
          ),
          child: widget ?? const SizedBox.shrink(),
        ),
      ),
      home: scrollChild
          ? Scaffold(body: SingleChildScrollView(child: child))
          : child,
    );

BirthSkyResult _result() => BirthSkyResult(
  input: BirthSkyInput(
    localDate: DateTime(2026, 6, 17),
    latitude: 30.0444,
    longitude: 31.2357,
    cityNameAr: 'القاهرة',
  ),
  positions: const [
    SkyPosition(
      id: 'sun',
      nameAr: 'الشمس',
      kind: SkyObjectKind.sun,
      raHours: 5.6,
      decDeg: 23.4,
    ),
    SkyPosition(
      id: 'moon',
      nameAr: 'القمر',
      kind: SkyObjectKind.moon,
      raHours: 6.1,
      decDeg: 24.1,
    ),
  ],
  moon: const MoonPhaseInfo(
    nameAr: 'هلال',
    illuminationPercent: 25,
    phaseAngleDeg: 120,
    elongationDeg: 35,
  ),
  eventsOnDate: const [],
  calculatedAtUtc: DateTime.utc(2026, 6, 17, 12),
);

void main() {
  setUp(() => SkyNumerals.arabicIndic.value = true);

  testWidgets('بطاقة الميلاد قابلة للالتقاط وذات وسوم وبدون صور خارجية', (
    tester,
  ) async {
    await tester.pumpWidget(_app(BirthSkyShareCard(result: _result())));
    await tester.pumpAndSettle();

    final boundary = find.byWidgetPredicate(
      (widget) =>
          widget is RepaintBoundary &&
          widget.key is GlobalKey &&
          widget.key.toString().contains(BirthSkyShareCard.boundaryDebugLabel),
    );
    expect(boundary, findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('بطاقة سماء الميلاد للمشاركة')),
      findsOneWidget,
    );
    expect(find.textContaining('الميلادي:'), findsOneWidget);
    expect(find.textContaining('الهجري (تقويمي تقريبي):'), findsOneWidget);
    expect(find.textContaining('القبطي:'), findsOneWidget);
    expect(find.text('فهرس IAU، لا دلالة تنجيمية'), findsNWidgets(2));
    expect(find.text(kAstronomyDisclaimer), findsOneWidget);
    expect(find.textContaining('المصدر:'), findsOneWidget);
    expect(find.byType(Image), findsNothing);

    final share = find.widgetWithText(FilledButton, 'مشاركة البطاقة');
    expect(tester.getSize(share).height, greaterThanOrEqualTo(48));
    expect(
      Directionality.of(tester.element(find.text('سماء الميلاد'))),
      TextDirection.rtl,
    );
  });

  testWidgets('البطاقة والتراث يتحملان تكبير الخط إلى ٢٠٠٪', (tester) async {
    await tester.pumpWidget(
      _app(BirthSkyShareCard(result: _result()), textScale: 2),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      tester
          .getSize(find.widgetWithText(FilledButton, 'مشاركة البطاقة'))
          .height,
      greaterThanOrEqualTo(48),
    );

    final raw = await tester.runAsync(
      () => File(EgyptianHeritageCatalog.assetPath).readAsString(),
    );
    await tester.pumpWidget(
      _app(
        EgyptianHeritageScreen(bundle: _FixedBundle(raw!)),
        textScale: 2,
        scrollChild: false,
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('شاشة التراث ترسم العجلة والشريط بوسوم بلا تنبؤ', (tester) async {
    final raw = await tester.runAsync(
      () => File(EgyptianHeritageCatalog.assetPath).readAsString(),
    );
    await tester.pumpWidget(
      _app(
        EgyptianHeritageScreen(bundle: _FixedBundle(raw!)),
        scrollChild: false,
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('التقويم القبطي — حساب محلي'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('عجلة التقويم القبطي')), findsWidgets);
    expect(find.bySemanticsLabel(RegExp('شريط الشعرى')), findsWidgets);
    expect(find.text(kAstronomyDisclaimer), findsOneWidget);

    final painters = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((widget) => widget.painter)
        .toList();
    expect(painters.whereType<SkyCalendarWheelPainter>(), hasLength(1));
    expect(painters.whereType<SkySiriusTimelinePainter>(), hasLength(1));
    expect(
      find.byWidgetPredicate((widget) => widget is RepaintBoundary),
      findsWidgets,
    );
  });
}
