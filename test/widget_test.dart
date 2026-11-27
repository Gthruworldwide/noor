import 'package:flutter_test/flutter_test.dart';
import 'package:noor/core/arabic.dart';

void main() {
  test('normalizes Arabic for search without changing original', () {
    expect(ArabicText.normalize('الصَّلَاةِ'), 'الصلاه');
    expect(ArabicText.normalize('الصلاه'), 'الصلاه');
    expect(
      'الصَّلَاةِ'.length,
      ArabicText.normalizeWithMap('الصَّلَاةِ').indices.length + 4,
    );
  });

  test('normalization treats tatweel, hamza forms and ta marbuta together', () {
    expect(ArabicText.normalize('أَآإِٱ'), 'اااا');
    expect(ArabicText.normalize('المدرسـة'), 'المدرسه');
    expect(ArabicText.normalize('المدرسة'), 'المدرسه');
    expect(ArabicText.normalize('مُوسَى'), 'موسي');
  });
}
