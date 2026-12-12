import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CategoryMeta {
  final IconData icon;
  final Color color;

  const CategoryMeta({required this.icon, required this.color});
}

class CategoryIconHelper {
  CategoryIconHelper._();

  static const String _prefsKey = 'category_custom_icons_v1';
  static final Map<int, IconData> _customIcons = {};
  static final Map<int, Color> _customColors = {};

  static Future<void> loadCustomIcons(List<IconData> catalog) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      final byCodePoint = <int, IconData>{
        for (final icon in catalog) icon.codePoint: icon,
      };
      for (final entry in decoded.entries) {
        final catId = int.tryParse(entry.key.toString());
        final codePoint = entry.value is num
            ? (entry.value as num).toInt()
            : int.tryParse(entry.value.toString());
        if (catId == null || codePoint == null) continue;
        final icon = byCodePoint[codePoint];
        if (icon != null) {
          _customIcons[catId] = icon;
        }
      }
    } catch (_) {}
  }

  static void setCustomIcon(int catId, IconData icon, [Color? color]) {
    _customIcons[catId] = icon;
    if (color != null) _customColors[catId] = color;
    unawaited(_persistCustomIcons());
  }

  static Future<void> _persistCustomIcons() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = <String, int>{
        for (final entry in _customIcons.entries)
          entry.key.toString(): entry.value.codePoint,
      };
      await prefs.setString(_prefsKey, jsonEncode(payload));
    } catch (_) {}
  }

  /// Material glyph → closest Cupertino glyph (iOS look).
  /// Categories with no good Cupertino match keep their Material icon.
  static IconData? _cupertinoFor(IconData icon) {
    if (icon == Icons.shopping_bag_rounded) return CupertinoIcons.bag_fill;
    if (icon == Icons.receipt_long_rounded) return CupertinoIcons.doc_text;
    if (icon == Icons.directions_car_rounded) return CupertinoIcons.car_fill;
    if (icon == Icons.medical_services_rounded) return CupertinoIcons.bandage;
    if (icon == Icons.payments_rounded) {
      return CupertinoIcons.money_dollar_circle;
    }
    if (icon == Icons.school_rounded) return CupertinoIcons.book_fill;
    if (icon == Icons.sports_esports_rounded) {
      return CupertinoIcons.gamecontroller;
    }
    if (icon == Icons.local_grocery_store_rounded) {
      return CupertinoIcons.cart_fill;
    }
    if (icon == Icons.flight_takeoff_rounded) return CupertinoIcons.airplane;
    if (icon == Icons.subscriptions_rounded) {
      return CupertinoIcons.arrow_2_circlepath;
    }
    if (icon == Icons.trending_up_rounded) return CupertinoIcons.graph_square;
    if (icon == Icons.card_giftcard_rounded) return CupertinoIcons.gift_fill;
    if (icon == Icons.home_rounded) return CupertinoIcons.house_fill;
    if (icon == Icons.devices_rounded) return CupertinoIcons.device_laptop;
    if (icon == Icons.pets_rounded) return CupertinoIcons.paw;
    if (icon == Icons.work_rounded) return CupertinoIcons.briefcase;
    if (icon == Icons.category_rounded) return CupertinoIcons.tag;
    return null;
  }

  /// Resolves the category glyph for the current platform.
  static CategoryMeta getMeta(int? catId, String? name) {
    final meta = _materialMeta(catId, name);
    if (!Platform.isIOS) return meta;
    // Respect icons the user picked themselves.
    if (catId != null && _customIcons.containsKey(catId)) return meta;
    final cupertino = _cupertinoFor(meta.icon);
    if (cupertino == null) return meta;
    return CategoryMeta(icon: cupertino, color: meta.color);
  }

  static CategoryMeta _materialMeta(int? catId, String? name) {
    if (catId != null && _customIcons.containsKey(catId)) {
      return CategoryMeta(
        icon: _customIcons[catId]!,
        color: _customColors[catId] ?? const Color(0xFF6366F1),
      );
    }

    final lower = (name ?? '').toLowerCase().trim();

    // Food & Dining / مطاعم وأكل
    if (catId == 1 ||
        lower.contains('food') ||
        lower.contains('restaurant') ||
        lower.contains('dining') ||
        lower.contains('طعام') ||
        lower.contains('مطاعم') ||
        lower.contains('اكل') ||
        lower.contains('أكل')) {
      return const CategoryMeta(
        icon: Icons.restaurant_rounded,
        color: Color(0xFFF97316), // Orange
      );
    }

    // Shopping & Retail / تسوق ومشتريات
    if (catId == 2 ||
        lower.contains('shop') ||
        lower.contains('store') ||
        lower.contains('retail') ||
        lower.contains('تسوق') ||
        lower.contains('مستلزمات') ||
        lower.contains('شراء')) {
      return const CategoryMeta(
        icon: Icons.shopping_bag_rounded,
        color: Color(0xFFEC4899), // Pink
      );
    }

    // Bills & Utilities / فواتير ومرافق
    if (catId == 3 ||
        lower.contains('bill') ||
        lower.contains('utilit') ||
        lower.contains('electricity') ||
        lower.contains('water') ||
        lower.contains('فواتير') ||
        lower.contains('خدمات') ||
        lower.contains('كهرباء') ||
        lower.contains('مياه') ||
        lower.contains('غاز')) {
      return const CategoryMeta(
        icon: Icons.receipt_long_rounded,
        color: Color(0xFFEAB308), // Amber
      );
    }

    // Transportation & Car / مواصلات وسيارات
    if (lower.contains('trans') ||
        lower.contains('car') ||
        lower.contains('uber') ||
        lower.contains('taxi') ||
        lower.contains('gas') ||
        lower.contains('fuel') ||
        lower.contains('مواصلات') ||
        lower.contains('سيارة') ||
        lower.contains('بنزين')) {
      return const CategoryMeta(
        icon: Icons.directions_car_rounded,
        color: Color(0xFF3B82F6), // Blue
      );
    }

    // Health & Medical / صحة وطب وعلاج
    if (lower.contains('health') ||
        lower.contains('med') ||
        lower.contains('doctor') ||
        lower.contains('pharmacy') ||
        lower.contains('صحة') ||
        lower.contains('طبي') ||
        lower.contains('علاج') ||
        lower.contains('صيدلية')) {
      return const CategoryMeta(
        icon: Icons.medical_services_rounded,
        color: Color(0xFFEF4444), // Red
      );
    }

    // Salary / Income / راتب ودخل
    if (lower.contains('salary') ||
        lower.contains('income') ||
        lower.contains('wage') ||
        lower.contains('راتب') ||
        lower.contains('مرتب') ||
        lower.contains('دخل')) {
      return const CategoryMeta(
        icon: Icons.payments_rounded,
        color: Color(0xFF10B981), // Emerald
      );
    }

    // Education & Learning / تعليم ودراسة
    if (lower.contains('edu') ||
        lower.contains('school') ||
        lower.contains('course') ||
        lower.contains('book') ||
        lower.contains('تعليم') ||
        lower.contains('دراسة') ||
        lower.contains('كتب') ||
        lower.contains('جامعة')) {
      return const CategoryMeta(
        icon: Icons.school_rounded,
        color: Color(0xFF8B5CF6), // Purple
      );
    }

    // Entertainment & Fun / ترفيه وخروجات
    if (lower.contains('entertain') ||
        lower.contains('game') ||
        lower.contains('movie') ||
        lower.contains('cinema') ||
        lower.contains('ترفيه') ||
        lower.contains('سينما') ||
        lower.contains('ألعاب') ||
        lower.contains('خروجات')) {
      return const CategoryMeta(
        icon: Icons.sports_esports_rounded,
        color: Color(0xFFA855F7), // Purple / Magenta
      );
    }

    // Coffee & Cafes / قهوة وكافيهات
    if (lower.contains('coffee') ||
        lower.contains('cafe') ||
        lower.contains('قهوة') ||
        lower.contains('كافيه') ||
        lower.contains('مقهى') ||
        lower.contains('ستاربكس')) {
      return const CategoryMeta(
        icon: Icons.local_cafe_rounded,
        color: Color(0xFFB45309), // Brown / Amber
      );
    }

    // Groceries & Supermarket / بقالة وسوبرماركت
    if (lower.contains('grocer') ||
        lower.contains('market') ||
        lower.contains('supermarket') ||
        lower.contains('بقالة') ||
        lower.contains('سوبرماركت') ||
        lower.contains('تموين') ||
        lower.contains('خضار')) {
      return const CategoryMeta(
        icon: Icons.local_grocery_store_rounded,
        color: Color(0xFF16A34A), // Green
      );
    }

    // Sports & Fitness / جيم ورياضة
    if (lower.contains('gym') ||
        lower.contains('sport') ||
        lower.contains('fitness') ||
        lower.contains('جيم') ||
        lower.contains('رياضة') ||
        lower.contains('تمارين') ||
        lower.contains('نادي')) {
      return const CategoryMeta(
        icon: Icons.fitness_center_rounded,
        color: Color(0xFF0284C7), // Sky Blue
      );
    }

    // Travel & Flights / سفر وطيران وفنادق
    if (lower.contains('travel') ||
        lower.contains('trip') ||
        lower.contains('flight') ||
        lower.contains('hotel') ||
        lower.contains('سفر') ||
        lower.contains('رحلات') ||
        lower.contains('طيران') ||
        lower.contains('فندق')) {
      return const CategoryMeta(
        icon: Icons.flight_takeoff_rounded,
        color: Color(0xFF0D9488), // Teal
      );
    }

    // Subscriptions & Streaming / اشتراكات وباقات
    if (lower.contains('subscript') ||
        lower.contains('netflix') ||
        lower.contains('spotify') ||
        lower.contains('internet') ||
        lower.contains('اشتراك') ||
        lower.contains('اشتراكات') ||
        lower.contains('باقة') ||
        lower.contains('نت')) {
      return const CategoryMeta(
        icon: Icons.subscriptions_rounded,
        color: Color(0xFFE11D48), // Rose
      );
    }

    // Investments & Savings / استثمار وادخار
    if (lower.contains('invest') ||
        lower.contains('saving') ||
        lower.contains('gold') ||
        lower.contains('silver') ||
        lower.contains('certificate') ||
        lower.contains('stock') ||
        lower.contains('crypto') ||
        lower.contains('استثمار') ||
        lower.contains('ادخار') ||
        lower.contains('ذهب') ||
        lower.contains('فضة') ||
        lower.contains('فضه') ||
        lower.contains('شهادة') ||
        lower.contains('شهاده') ||
        lower.contains('وديعة') ||
        lower.contains('وديعه') ||
        lower.contains('أسهم')) {
      return const CategoryMeta(
        icon: Icons.trending_up_rounded,
        color: Color(0xFF059669), // Emerald
      );
    }

    // Gifts & Donations / هدايا وتبرعات
    if (lower.contains('gift') ||
        lower.contains('charity') ||
        lower.contains('donation') ||
        lower.contains('هدية') ||
        lower.contains('هدايا') ||
        lower.contains('تبرع') ||
        lower.contains('صدقة') ||
        lower.contains('زكاة')) {
      return const CategoryMeta(
        icon: Icons.card_giftcard_rounded,
        color: Color(0xFFD946EF), // Fuchsia
      );
    }

    // Home & Furniture / أثاث وديكور ومنزل
    if (lower.contains('home') ||
        lower.contains('furnitur') ||
        lower.contains('rent') ||
        lower.contains('منزل') ||
        lower.contains('بيت') ||
        lower.contains('إيجار') ||
        lower.contains('اثاث') ||
        lower.contains('أثاث')) {
      return const CategoryMeta(
        icon: Icons.home_rounded,
        color: Color(0xFF6366F1), // Indigo
      );
    }

    // Electronics & Tech / أجهزة وإلكترونيات
    if (lower.contains('tech') ||
        lower.contains('electronic') ||
        lower.contains('gadget') ||
        lower.contains('phone') ||
        lower.contains('laptop') ||
        lower.contains('إلكترونيات') ||
        lower.contains('أجهزة') ||
        lower.contains('موبايل') ||
        lower.contains('هاتف')) {
      return const CategoryMeta(
        icon: Icons.devices_rounded,
        color: Color(0xFF4F46E5), // Indigo
      );
    }

    // Pets / حيوانات أليفة
    if (lower.contains('pet') ||
        lower.contains('vet') ||
        lower.contains('cat') ||
        lower.contains('dog') ||
        lower.contains('حيوان') ||
        lower.contains('قطط') ||
        lower.contains('بيطري')) {
      return const CategoryMeta(
        icon: Icons.pets_rounded,
        color: Color(0xFFCA8A04), // Yellow-amber
      );
    }

    // Freelance / Work / عمل حر
    if (lower.contains('freelance') ||
        lower.contains('work') ||
        lower.contains('job') ||
        lower.contains('عمل') ||
        lower.contains('شغل') ||
        lower.contains('حر')) {
      return const CategoryMeta(
        icon: Icons.work_rounded,
        color: Color(0xFF06B6D4), // Cyan
      );
    }

    // Default Fallback
    return const CategoryMeta(
      icon: Icons.category_rounded,
      color: Color(0xFF64748B), // Slate
    );
  }

  static IconData getIcon(int? catId, String? name) =>
      getMeta(catId, name).icon;

  static Color getColor(int? catId, String? name) => getMeta(catId, name).color;
}
