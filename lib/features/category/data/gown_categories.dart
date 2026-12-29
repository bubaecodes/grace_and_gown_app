import 'package:flutter/material.dart';
import 'package:grace_and_gown_app/features/dashboard/data/sample_products.dart';
import 'package:grace_and_gown_app/features/shop/products/models/products.dart';

/// One browsable category of the shop.
///
/// [label] matches `Product.category` — the API's filter key. [all] is kept
/// as the offline fallback; the Category tab and home chips use live
/// `/categories` data when it is available.
class GownCategory {
  const GownCategory({
    required this.label,
    required this.title,
    required this.icon,
    required this.cover,
    this.count = 0,
  });

  factory GownCategory.fromJson(Map<String, dynamic> json) {
    final label = json['label'] as String? ?? '';
    final iconName = json['icon'] as String? ?? '';
    return GownCategory(
      label: label,
      title: json['title'] as String? ?? label,
      icon: _iconFor(iconName),
      cover: json['cover'] as String? ?? '',
      count: (json['count'] as num?)?.toInt() ?? _fallbackCount(label),
    );
  }

  /// The API sends Material icon *names*, not enum values. Map the five it
  /// currently uses; anything new degrades to a neutral wardrobe icon.
  static final Map<String, IconData> _icons = {
    'diamond_outlined': Icons.diamond_outlined,
    'account_balance_outlined': Icons.account_balance_outlined,
    'emoji_people_outlined': Icons.emoji_people_outlined,
    'watch_outlined': Icons.watch_outlined,
    'celebration_outlined': Icons.celebration_outlined,
  };

  static IconData _iconFor(String name) =>
      _icons[name] ?? Icons.checkroom_outlined;

  /// Matches `Product.category` — the key used to filter the catalogue.
  final String label;

  /// Display name for cards and screen titles ("White" → "White Gowns").
  final String title;

  /// Same icon the home-screen chip uses, so both entry points look related.
  final IconData icon;

  /// Representative photo for the category card. Live data is an absolute
  /// URL; [all] keeps bundled assets for deterministic tests.
  final String cover;

  /// Number of pieces in this category, straight from `/categories`.
  final int count;

  /// Fixture count, used when the server omits `count`.
  static int _fallbackCount(String label) =>
      SampleProducts.all.where((p) => p.category == label).length;

  /// Every product in this category — fixture data, only used by tests.
  List<Product> get products =>
      SampleProducts.all.where((p) => p.category == label).toList();

  Map<String, dynamic> toJson() => {
        'label': label,
        'title': title,
        'icon': _icons.entries
                .firstWhere(
                  (entry) => entry.value == icon,
                  orElse: () => const MapEntry<String, IconData>(
                      'checkroom_outlined', Icons.checkroom_outlined),
                )
                .key,
        'cover': cover,
        'count': count,
      };

  /// Ordered to match the home-screen chip row.
  static const List<GownCategory> all = [
    GownCategory(
      label: 'White',
      title: 'White Gowns',
      icon: Icons.diamond_outlined,
      cover: 'assets/images/category/gown_28.jpg',
      count: 18,
    ),
    GownCategory(
      label: 'Court',
      title: 'Court Gowns',
      icon: Icons.account_balance_outlined,
      cover: 'assets/images/category/gown_34.jpg',
      count: 13,
    ),
    GownCategory(
      label: 'Trad',
      title: 'Trad Gowns',
      icon: Icons.emoji_people_outlined,
      cover: 'assets/images/category/gown_31.jpg',
      count: 15,
    ),
    GownCategory(
      label: 'Accessories',
      title: 'Accessories',
      icon: Icons.watch_outlined,
      cover: 'assets/images/category/gown_39.jpg',
      count: 13,
    ),
    GownCategory(
      label: 'Reception',
      title: 'Reception Gowns',
      icon: Icons.celebration_outlined,
      cover: 'assets/images/category/gown_32.jpg',
      count: 15,
    ),
  ];

  /// Lookup for callers that only carry a [label] (e.g. saved product data).
  static GownCategory byLabel(String label) =>
      all.firstWhere((c) => c.label == label);
}
