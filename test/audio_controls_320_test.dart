import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:noor/features/audio/labeled_dropdown.dart';
import 'package:noor/features/audio/download_controls.dart';

void main() {
  testWidgets('download controls and dropdown fit 320dp at 200% text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(2),
          ),
          child: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  LabeledDropdown<String>(
                    label: 'المصحف / الرواية',
                    value: 'hafs',
                    options: const [
                      LabeledOption(
                        'hafs',
                        'حفص عن عاصم — رواية طويلة جدًا للاختبار',
                      ),
                    ],
                    onChanged: (_) {},
                  ),
                  const SizedBox(height: 8),
                  DownloadAllButton(onPressed: () {}),
                  const SizedBox(height: 8),
                  DownloadsButton(count: 114, onPressed: () {}),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    expect(
      tester.getSize(find.byType(DownloadAllButton)).width,
      lessThanOrEqualTo(320),
    );
    expect(tester.getSize(find.byType(DownloadAllButton)).height, 56);
    expect(
      tester.getSize(find.byType(DownloadsButton)).height,
      greaterThanOrEqualTo(48),
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is DropdownButton<String> && w.isExpanded,
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Text && w.maxLines == 1 && w.overflow == TextOverflow.ellipsis,
      ),
      findsWidgets,
    );
    expect(tester.takeException(), isNull);
  });
}
