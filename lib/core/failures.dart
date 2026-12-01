/// كل رسائل الخطأ بالعربية، وجاهزة للعرض مباشرة للمستخدم.
abstract class AppFailure {
  final String message;
  const AppFailure(this.message);

  @override
  String toString() => message;
}

class NetworkFailure extends AppFailure {
  const NetworkFailure()
    : super('لا يوجد إنترنت حاليًا. سيكمل التطبيق عند عودة الاتصال.');
}

/// الاتصال موجود فعليًا، لكن المصدر لم يرد أو ردّ بخطأ أو بيانات غير مفهومة.
/// لا يُعرض معه أيقونة انقطاع الشبكة.
class SourceUnavailableFailure extends AppFailure {
  const SourceUnavailableFailure() : super('المصدر لا يستجيب الآن');
}

class TimeoutFailure extends AppFailure {
  const TimeoutFailure() : super('استغرق الطلب وقتًا طويلًا. حاول مرة أخرى.');
}

class ServerFailure extends AppFailure {
  final int? code;
  const ServerFailure([this.code])
    : super(
        'تعذّر جلب البيانات من المصدر${code == null ? '' : ' ($code)'}. حاول لاحقًا.',
      );
}

class ParseFailure extends AppFailure {
  const ParseFailure()
    : super('البيانات القادمة من المصدر غير مفهومة. حاول تحديث البيانات.');
}

class StorageFailure extends AppFailure {
  const StorageFailure()
    : super(
        'المساحة المتاحة على الجهاز غير كافية. حرّر بعض التحميلات وحاول مجددًا.',
      );
}

class PermissionFailure extends AppFailure {
  const PermissionFailure({required String what})
    : super('يلزم السماح بالوصول إلى $what من إعدادات الجهاز.');
}

class NotFoundFailure extends AppFailure {
  const NotFoundFailure()
    : super('لم يتم العثور على البيانات المطلوبة على الجهاز.');
}

class MissingEndpointFailure extends AppFailure {
  const MissingEndpointFailure()
    : super(
        'لم يتم ضبط عنوان خدمة الذكاء الاصطناعي. افتح الإعدادات أو أضف NOOR_AI_ENDPOINT عند بناء التطبيق.',
      );
}

/// لا يوجد مزوّد ذكاء اصطناعي مُعدّ في الخادم أو في بناء التطبيق.
class AiNotConfiguredFailure extends AppFailure {
  const AiNotConfiguredFailure()
    : super(
        'خدمة الذكاء الاصطناعي غير مُعدّة. راجع إعدادات الخادم أو قيم بناء التطبيق.',
      );
}

/// تُعرض حرفيًا عندما تفشل كل المزوّدين أو تُرفض مخرجاتهم.
class AiUnavailableFailure extends AppFailure {
  const AiUnavailableFailure()
    : super('ميزة الذكاء الاصطناعي غير متاحة الآن، حاول لاحقًا');
}

class CancelledFailure extends AppFailure {
  const CancelledFailure() : super('تم إلغاء العملية.');
}

class MessageFailure extends AppFailure {
  const MessageFailure(super.message);
}

/// تحويل أي استثناء غير متوقّع إلى رسالة عربية آمنة.
AppFailure unexpectedFailure(Object error) {
  if (error is AppFailure) return error;
  return ServerFailure();
}
