class Category {
  final int id;
  final String nameAr;
  final String nameEn;
  final String icon;
  final int transactionCount;
  final bool isActive;
  final String? keywords;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Category({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    this.icon = 'tag',
    this.transactionCount = 0,
    this.isActive = true,
    this.keywords,
    this.createdAt,
    this.updatedAt,
  });

  factory Category.fromJson(Map<String, dynamic> json) {
    return Category(
      id: json['id'] as int,
      nameAr: json['nameAr'] as String? ?? '',
      nameEn: json['nameEn'] as String? ?? '',
      icon: json['icon'] as String? ?? 'tag',
      transactionCount: json['transactionCount'] as int? ?? 0,
      isActive: json['isActive'] as bool? ?? true,
      keywords: json['keywords'] as String?,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'] as String)
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'] as String)
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'nameAr': nameAr,
    'nameEn': nameEn,
    'icon': icon,
    'transactionCount': transactionCount,
    'isActive': isActive,
    if (keywords != null) 'keywords': keywords,
    if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
    if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
  };
}
