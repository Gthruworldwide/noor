import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// قارئ نصوص ملفات assets — عقد واحد يستخدمه فهرس البحث وقارئ الأحاديث.
///
/// الإنتاج يقرأ من حزمة الأصول بلا شبكة، والاختبارات تقرأ نفس الملفات من
/// القرص حتى تتحقق من المحتوى الحقيقي بدل تزييفه. لا يُستدعى هذا الملف من
/// داخل عازل (isolate) لأن rootBundle يحتاج قناة المنصة؛ تُقرأ النصوص في
/// العازل الرئيسي وتُمرَّر كبيانات عادية إلى عازل البناء.
abstract interface class AssetTextReader {
  /// يقرأ ملف أصل نصيًا UTF-8، أو يرمي [AssetTextNotFoundException].
  Future<String> readString(String assetKey);
}

/// مفتاح أصل غير موجود في الحزمة أو على القرص.
final class AssetTextNotFoundException implements Exception {
  const AssetTextNotFoundException(this.assetKey);

  final String assetKey;

  @override
  String toString() => 'AssetTextNotFoundException: $assetKey';
}

/// قراءة من حزمة أصول Flutter (الإنتاج: ملفات مرفقة داخل التطبيق).
final class RootBundleAssetTextReader implements AssetTextReader {
  const RootBundleAssetTextReader([this._bundle]);

  final AssetBundle? _bundle;

  @override
  Future<String> readString(String assetKey) async {
    final AssetBundle bundle = _bundle ?? rootBundle;
    try {
      final data = await bundle.load(assetKey);
      return utf8.decode(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
    } on FlutterError {
      throw AssetTextNotFoundException(assetKey);
    }
  }
}

/// قراءة نفس مسارات assets من القرص؛ للاختبارات وسكربتات التحقق المحلية فقط.
final class DirectoryAssetTextReader implements AssetTextReader {
  DirectoryAssetTextReader({Directory? root})
    : _root = root ?? Directory.current;

  final Directory _root;

  @override
  Future<String> readString(String assetKey) async {
    final normalized = assetKey.replaceAll('/', Platform.pathSeparator);
    final file = File(_root.path + Platform.pathSeparator + normalized);
    if (!await file.exists()) throw AssetTextNotFoundException(assetKey);
    return file.readAsString();
  }
}
