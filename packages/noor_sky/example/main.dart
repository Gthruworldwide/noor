import 'package:noor_sky/noor_sky.dart';

void main() {
  final coptic = copticFromGregorian(DateTime.utc(2025, 9, 11));
  print('Coptic: $coptic (${coptic.seasonAr})');
  print('Back: ${gregorianFromCoptic(coptic).toIso8601String()}');

  final catalog = ConstellationCatalog.standard();
  print('IAU count: ${catalog.length}');
  print('Orion: ${catalog.displayNameAt(raDeg: 83, decDeg: 7)}');

  final rising = siriusHeliacalRising(
    year: 2026,
    latitudeDeg: cairoLatitudeDeg,
    criterion: HeliacalCriterion.gautschyLowerEgypt,
  );
  print('Sirius estimate: ${rising?.dateUtc.toIso8601String() ?? 'none'}');

  final detector = AspectDetector(
    bodyCount: 2,
    longitudeAt: (i, t) => i == 0 ? 0.0 : (t.hour * 15.0),
    elongationAt: (i, t) => (t.hour * 15.0).abs(),
    greatestElongationBodies: const [1],
  );
  print('Aspects: ${detector.findOnLocalDate(DateTime(2026, 6, 15)).length}');
}
