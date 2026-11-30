import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/l10n.dart';
import 'package:noor/features/audio/audio_screen.dart' show kUnknownSizeHint;
import 'package:noor/features/audio/labeled_dropdown.dart';
import 'package:noor/services/download_service.dart';
import 'package:noor/services/notification_service.dart';

void main() {
  group('رسائل التحميل', () {
    test('الحجم غير المعروف بعبارة عربية بسيطة', () {
      expect(kUnknownSizeHint, 'الحجم يتحدد أثناء التحميل');
      expect(kUnknownSizeHint.contains('Content-Length'), isFalse);
      expect(kUnknownSizeHint.contains('null'), isFalse);
    });

    test('أسباب الفشل عربية بسيطة بلا تفاصيل تقنية', () {
      expect(
        describeDownloadError(const SocketException('connection refused')),
        'انقطاع الإنترنت أو تعذّر الاتصال بالخادم',
      );
      expect(
        describeDownloadError(TimeoutException('late')),
        'انتهت مهلة الاتصال بالخادم',
      );
      expect(describeDownloadError(Object()), 'تعذّر التحميل');
      for (final message in [
        describeDownloadError(const SocketException('x')),
        describeDownloadError(TimeoutException('x')),
        describeDownloadError(Object()),
      ]) {
        expect(message.contains('HTTP'), isFalse);
        expect(message.contains('Exception'), isFalse);
      }
    });
  });

  group('الإشعارات الجماعية', () {
    test('إشعار تقدّم واحد وإشعار نهائي واحد بنصوص ثابتة', () {
      expect(downloadProgressTitle(37, 114), 'جارٍ تحميل المصحف: 37 من 114');
      expect(downloadSummaryTitle(6), 'تعذّر تحميل 6 سور');
      expect(downloadSummaryBody(108, 114), 'تم حفظ 108 من 114 سورة');
      expect(
        NotificationService.downloadProgressId,
        isNot(NotificationService.downloadSummaryId),
      );
      expect(NotificationService.retryAction, 'download_retry');
      expect(NotificationService.detailsAction, 'download_details');
      expect(kDownloadRetryActionLabel, 'إعادة المحاولة');
      expect(kDownloadDetailsActionLabel, 'التفاصيل');
    });
  });

  group('نصوص المنصات', () {
    final l10n = NoorL10n(const Locale('ar'));

    test('رسالة iOS لا تظهر على Android أو الويب', () {
      expect(
        l10n.platformDownloadHints(isIOS: true, isAndroid: false),
        <String>['أبقِ التطبيق مفتوحًا وثبّته على الشاشة الرئيسية'],
      );
      expect(
        l10n.platformDownloadHints(isIOS: false, isAndroid: true),
        isNot(contains(l10n.downloadKeepOpenIos)),
      );
      expect(
        l10n.platformDownloadHints(isIOS: true, isAndroid: true, isWeb: true),
        isEmpty,
      );
    });

    test('رسالة Android توضّح أن التنزيل يعمل أثناء فتح التطبيق فقط', () {
      final hints = l10n.platformDownloadHints(isIOS: false, isAndroid: true);
      expect(hints, hasLength(1));
      expect(hints.single, contains('فتح التطبيق'));
      expect(hints.single, isNot(contains('يعمل التحميل في الخلفية')));
      expect(hints.single, isNot(contains('اسمح للتطبيق بالعمل في الخلفية')));
      expect(l10n.downloadBatterySettings, 'إعدادات التطبيق');
    });
  });

  group('واجهة 320dp مع تكبير الخط 200%', () {
    testWidgets('القارئ Outside label ولا قصّ للعناصر الطويلة', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('ar'),
          home: SizedBox(
            width: 320,
            height: 640,
            child: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(2),
              ),
              child: Scaffold(
                body: Padding(
                  padding: const EdgeInsets.all(8),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 320),
                    child: LabeledDropdown<String>(
                      label: 'القارئ',
                      value: 'a',
                      options: const [
                        LabeledOption('a', 'محمود خليل الحصري — حفص عن عاصم'),
                        LabeledOption('b', 'محمد صديق المنشاوي'),
                      ],
                      onChanged: (_) {},
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('القارئ'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(InputDecorator),
          matching: find.text('القارئ'),
        ),
        findsNothing,
      );
      expect(
        tester.getSize(find.byType(LabeledDropdown<String>)).width,
        lessThanOrEqualTo(320),
      );
      expect(
        tester
            .getSize(
              find.byWidgetPredicate((w) => w is DropdownButtonFormField),
            )
            .height,
        greaterThanOrEqualTo(48),
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is Text && w.overflow == TextOverflow.ellipsis,
        ),
        findsWidgets,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
