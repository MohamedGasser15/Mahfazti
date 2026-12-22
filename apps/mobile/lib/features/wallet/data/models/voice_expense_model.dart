class VoiceExpenseResult {
  final double? amount;
  final String transactionType; // ✅ جديد
  final int? categoryId;
  final String? categoryNameAr;
  final String? categoryNameEn;
  final String? note;
  final String? title;
  final bool isSuccess;
  final String? errorMessage;
  final int? suggestedAccountId;
  final int? analysisId;
  final String? parseSource;
  final DateTime? transactionDate;

  VoiceExpenseResult({
    this.amount,
    this.transactionType = 'Withdrawal', // ✅
    this.categoryId,
    this.categoryNameAr,
    this.categoryNameEn,
    this.note,
    this.title,
    required this.isSuccess,
    this.errorMessage,
    this.suggestedAccountId,
    this.analysisId,
    this.parseSource,
    this.transactionDate,
  });

  factory VoiceExpenseResult.fromJson(Map<String, dynamic> json) {
    return VoiceExpenseResult(
      amount: json['amount'] != null
          ? (json['amount'] as num).toDouble()
          : null,
      transactionType: json['transactionType'] ?? 'Withdrawal', // ✅
      categoryId: json['categoryId'],
      categoryNameAr: json['categoryNameAr'] ?? json['categoryName'],
      categoryNameEn: json['categoryNameEn'],
      note: json['note'],
      title: json['title'],
      isSuccess: json['isSuccess'] ?? false,
      errorMessage: json['errorMessage'],
      suggestedAccountId: json['suggestedAccountId'] as int?,
      analysisId: json['analysisId'] as int?,
      parseSource: json['parseSource'] as String?,
      transactionDate: DateTime.tryParse(json['transactionDate']?.toString() ?? ''),
    );
  }
}
