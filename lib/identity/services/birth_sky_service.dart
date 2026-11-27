/// خدمة سماء الميلاد التفصيلية. لا تُجمَع البيانات إلا بعد تفعيل صريح،
/// ولا تُستخدم لأي تفسير شخصي أو تنبؤ. الحساب محلي بالكامل.
library;

import '../../astronomy/data/astronomy_repository.dart';
import '../../astronomy/models/sky_models.dart';
import '../models/birth_profile.dart';

class BirthSkyCalculation {
  const BirthSkyCalculation({
    required this.profile,
    required this.result,
    required this.accuracyAr,
    required this.limitationsAr,
    required this.timeNoteAr,
  });

  final BirthProfile profile;
  final BirthSkyResult result;
  final String accuracyAr;
  final List<String> limitationsAr;
  final String timeNoteAr;

  bool get canDrawChart => result.positions.isNotEmpty;

  String get sourceAr => result.sourceLabel;
  String get disclaimerAr => result.disclaimerAr;
}

/// يحوّل ملف الميلاد المُدخل إلى حساب فلكي موثّق بلا أي استنتاج غير علمي.
class BirthSkyService {
  const BirthSkyService(this._repository);

  final AstronomyRepository _repository;

  Future<BirthSkyCalculation> calculate(BirthProfile profile) async {
    final errors = BirthProfileValidator().validate(profile);
    if (errors.isNotEmpty) {
      throw ArgumentError(errors.join('\n'));
    }
    final moment = profile.localMoment();
    final result = await _repository.birthSky(
      BirthSkyInput(
        localDate: moment,
        latitude: profile.latitude,
        longitude: profile.longitude,
        cityNameAr: profile.cityNameAr,
      ),
    );
    final limitations = <String>[
      'الحساب تقريبي ضمن حدود الخوارزمية، ولا يُعدّ رصدًا فعليًا من مكان الولادة.',
      if (profile.certainty == BirthTimeCertainty.unknown) 'استُخدم بداية اليوم كمرجع حسابي فقط لأن الوقت غير معروف؛ لا يُعدّ ذلك وقت ميلاد.',
      if (profile.certainty == BirthTimeCertainty.estimated)
        'الوقت تقديري أدخله المستخدم؛ دقة المواضع تعتمد على دقة هذا التقدير.',
      if (!profile.hasCoordinates) 'لم تُدخل إحداثيات؛ لذلك لا تُحسب الارتفاع والسمت، وتُعرض الإحداثيات الاستوائية فقط.',
      if (result.eventsOnDate.isEmpty)
        'لا يوجد حدث موثّق في كتالوج ناسا لهذا اليوم؛ لا يُضاف حدث تخميني.',
    ];
    return BirthSkyCalculation(
      profile: profile,
      result: result,
      accuracyAr:
          profile.certainty == BirthTimeCertainty.known &&
              profile.hasCoordinates
          ? 'حساب محلي بالوقت المُدخل والإحداثيات — أدقّ حالة متاحة في التطبيق'
          : 'حساب محلي بمعلومات ناقصة؛ تُعرض القيود صراحةً',
      limitationsAr: limitations,
      timeNoteAr: profile.certainty == BirthTimeCertainty.unknown
          ? 'وقت غير معروف — لا توجد ساعة ميلاد.'
          : '${birthTimeCertaintyAr(profile.certainty)}: '
                '${_two(profile.hour ?? 0)}:${_two(profile.minute ?? 0)} '
                '(حسب المنطقة الزمنية المُدخلة).',
    );
  }

  static String _two(int value) => value.toString().padLeft(2, '0');
}
