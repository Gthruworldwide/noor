import 'dart:convert';

import 'package:flutter/services.dart';

/// عنصر ذكر واحد. النصوص تُقرأ من أصول التطبيق كما وردت في المصدر.
class AthkarItem {
  const AthkarItem({
    required this.id,
    required this.text,
    required this.repeat,
    required this.reference,
    this.titleAr = '',
  });

  final String id;
  final String titleAr;
  final String text;
  final int repeat;
  final String reference;

  factory AthkarItem.fromJson(Map<String, dynamic> json) {
    return AthkarItem(
      id: json['id'] as String? ?? '',
      titleAr: json['titleAr'] as String? ?? '',
      text: json['text'] as String? ?? '',
      repeat: (json['repeat'] as num?)?.toInt() ?? 1,
      reference: json['reference'] as String? ?? '',
    );
  }
}

class AthkarCategoryData {
  const AthkarCategoryData({
    required this.id,
    required this.titleAr,
    required this.items,
  });

  final String id;
  final String titleAr;
  final List<AthkarItem> items;

  factory AthkarCategoryData.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as List<dynamic>? ?? const []);
    return AthkarCategoryData(
      id: json['id'] as String? ?? '',
      titleAr: json['titleAr'] as String? ?? '',
      items: [
        for (final raw in rawItems)
          AthkarItem.fromJson(raw as Map<String, dynamic>),
      ],
    );
  }
}

/// يحمّل ملفات الأذكار المرفقة مع التطبيق. لا شبكة ولا ذكاء اصطناعي.
class AthkarRepository {
  const AthkarRepository();

  static const List<String> assetPaths = [
    'assets/data/adhkar/morning_evening.json',
    'assets/data/adhkar/after_prayer.json',
    'assets/data/adhkar/sleep_waking.json',
    'assets/data/adhkar/duas.json',
    'assets/data/adhkar/ruqyah.json',
  ];

  static const List<String> displayOrder = [
    'morning',
    'evening',
    'afterPrayer',
    'sleep',
    'waking',
    'duas',
    'ruqyah',
  ];

  Future<List<AthkarCategoryData>> load() async {
    final categories = <AthkarCategoryData>[];
    for (final path in assetPaths) {
      final raw = await rootBundle.loadString(path);
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final list = decoded['categories'] as List<dynamic>? ?? const [];
      for (final item in list) {
        categories.add(
          AthkarCategoryData.fromJson(item as Map<String, dynamic>),
        );
      }
    }
    categories.sort((a, b) {
      final ai = displayOrder.indexOf(a.id);
      final bi = displayOrder.indexOf(b.id);
      return (ai < 0 ? 999 : ai).compareTo(bi < 0 ? 999 : bi);
    });
    return categories;
  }
}
