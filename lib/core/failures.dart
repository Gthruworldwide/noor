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

/// عنوان Worker مُعدّ لكنه غير صالح: ليس HTTPS كاملًا، أو يحوي بيانات دخول
/// أو معاملات استعلام أو مقطعًا غير مسموح.
class InvalidAiEndpointFailure extends AppFailure {
  const InvalidAiEndpointFailure()
    : super(
        'عنوان خدمة الذكاء الاصطناعي غير صالح. أدخل رابط HTTPS كاملًا دون بيانات دخول أو معاملات إضافية.',
      );
}

/// المسار غير موجود أو أن إصدار Worker المنشور لا يدعم العملية المطلوبة.
class AiEndpointNotFoundFailure extends AppFailure {
  const AiEndpointNotFoundFailure()
    : super(
        'تعذر العثور على مسار خدمة الذكاء الاصطناعي أو أن إصدار Worker لا يدعمه. تحقق من نشر Worker وعنوان الخدمة.',
      );
}

/// سياسة الوصول أو المصادقة على Worker رفضت الطلب.
class AiAccessDeniedFailure extends AppFailure {
  const AiAccessDeniedFailure()
    : super(
        'رفض الخادم الوسيط الوصول إلى الطلب. راجع سياسات الوصول وإعدادات Worker.',
      );
}

/// لا يوجد مزوّد مهيأ على Worker، أو أن قيم بناء Firebase ناقصة.
/// يبقى النص محايدًا لأن المسارين يستخدمون هذا النوع.
class AiNotConfiguredFailure extends AppFailure {
  const AiNotConfiguredFailure()
    : super(
        'خدمة الذكاء الاصطناعي غير مُعدّة. راجع إعدادات الخادم أو قيم بناء التطبيق.',
      );
}

/// تعذّر مخزن حدود الاستخدام أو Cloudflare Rate Limiting؛ مشكلة بنية تحتية
/// وليست عطلًا في مزوّد النموذج.
class AiRateLimitServiceFailure extends AppFailure {
  const AiRateLimitServiceFailure()
    : super(
        'خدمة الحماية من كثرة الطلبات لا تستجيب الآن. حاول مرة أخرى لاحقًا.',
      );
}

/// طُلب وضع الفلك دون أن تكون مكتبة المراجع مهيأة على Worker.
class AiReferencesNotConfiguredFailure extends AppFailure {
  const AiReferencesNotConfiguredFailure()
    : super('خدمة المراجع الفلكية غير مُعدّة على الخادم حاليًا.');
}

/// تجاوز حد الطلبات (لكل جهاز أو عالمي أو لكل IP).
class AiRateLimitedFailure extends AppFailure {
  const AiRateLimitedFailure()
    : super('وصلت إلى الحد المسموح من الطلبات. انتظر قليلًا ثم حاول مجددًا.');
}

/// فشل غير متوقع في بوابة Worker نحو مزوّد النموذج.
class AiGatewayFailure extends AppFailure {
  const AiGatewayFailure()
    : super(
        'تعذّر على الخادم الوسيط إكمال الطلب إلى مزوّد الذكاء الاصطناعي. حاول لاحقًا.',
      );
}

/// Worker نفسه لا يستجيب أو أعاد 503 بلا رمز معروف.
class AiServiceUnavailableFailure extends AppFailure {
  const AiServiceUnavailableFailure()
    : super(
        'خدمة الذكاء الاصطناعي لا تستجيب حاليًا. تحقق من حالة Worker وحاول لاحقًا.',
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
