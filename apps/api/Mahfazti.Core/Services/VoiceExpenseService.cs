using Microsoft.Extensions.Logging;
using Mahfazti.Core.DTOs.Wallet;
using Mahfazti.Core.Interfaces;
using Mahfazti.Core.Entities;
using System.Text.RegularExpressions;

namespace Mahfazti.Core.Services
{
    public class VoiceExpenseService : IVoiceExpenseService
    {
        private readonly IRepository<Category> _categoryRepository;
        private readonly ILogger<VoiceExpenseService> _logger;

        private static readonly Dictionary<string, decimal> ArabicNumbers = new()
        {
            {"واحد", 1}, {"اتنين", 2}, {"اثنين", 2}, {"تلاتة", 3}, {"ثلاثة", 3}, {"تلات", 3},
            {"اربعة", 4}, {"أربعة", 4}, {"اربع", 4}, {"خمسة", 5}, {"خمس", 5},
            {"ستة", 6}, {"ست", 6}, {"سبعة", 7}, {"سبع", 7}, {"تمانية", 8}, {"ثمانية", 8}, {"تمن", 8},
            {"تسعة", 9}, {"تسع", 9}, {"عشرة", 10},
            {"احداشر", 11}, {"اتناشر", 12}, {"تلتاشر", 13}, {"اربعتاشر", 14}, {"خمستاشر", 15},
            {"ستاشر", 16}, {"سبعتاشر", 17}, {"تمنتاشر", 18}, {"تسعتاشر", 19},
            {"عشرين", 20}, {"تلاتين", 30}, {"ثلاثين", 30}, {"اربعين", 40}, {"أربعين", 40},
            {"خمسين", 50}, {"ستين", 60}, {"سبعين", 70}, {"تمانين", 80}, {"ثمانين", 80}, {"تسعين", 90},
            {"مية", 100}, {"ميه", 100}, {"مئة", 100},
            {"متين", 200}, {"ميتين", 200}, {"مئتين", 200},
            {"تلتمية", 300}, {"ثلاثمائة", 300}, {"اربعمية", 400}, {"أربعمائة", 400},
            {"خمسمية", 500}, {"خمسمائة", 500}, {"ستمية", 600}, {"ستمائة", 600},
            {"سبعمية", 700}, {"سبعمائة", 700}, {"تمنمية", 800}, {"ثمانمائة", 800},
            {"تسعمية", 900}, {"تسعمائة", 900},
            {"الف", 1000}, {"ألف", 1000}, {"الاف", 1000}, {"آلاف", 1000},
            {"الفين", 2000}, {"ألفين", 2000},
            {"مليون", 1000000}
        };

        private static readonly Dictionary<string, decimal> EnglishNumbers = new(StringComparer.OrdinalIgnoreCase)
        {
            {"zero", 0}, {"one", 1}, {"two", 2}, {"three", 3}, {"four", 4},
            {"five", 5}, {"six", 6}, {"seven", 7}, {"eight", 8}, {"nine", 9},
            {"ten", 10}, {"eleven", 11}, {"twelve", 12}, {"thirteen", 13}, {"fourteen", 14},
            {"fifteen", 15}, {"sixteen", 16}, {"seventeen", 17}, {"eighteen", 18}, {"nineteen", 19},
            {"twenty", 20}, {"thirty", 30}, {"forty", 40}, {"fifty", 50},
            {"sixty", 60}, {"seventy", 70}, {"eighty", 80}, {"ninety", 90},
            {"hundred", 100}, {"thousand", 1000}, {"million", 1000000}
        };

        private static readonly Dictionary<string, string[]> ArabicCategoryKeywords = new()
        {
            { "Food",          new[] { "أكل", "اكل", "طعام", "فطار", "غدا", "عشا", "مطعم", "كافيه", "قهوة", "شاي", "عصير", "ساندوتش", "فول", "طعمية", "كشري", "بيتزا", "برجر" } },
            { "Transport",     new[] { "تاكسي", "اوبر", "كريم", "مترو", "باص", "عربية", "بنزين", "مواصلات", "توك توك", "ميكروباص" } },
            { "Shopping",      new[] { "ملابس", "هدوم", "موبايل", "لاب توب", "جهاز", "غرض" } },
            { "Entertainment", new[] { "سينما", "لعبة", "فرفشة", "نزهة", "تذكرة", "مول", "كافيه", "قعدة" } },
            { "Health",        new[] { "دكتور", "دواء", "صيدلية", "مستشفى", "علاج", "كشف", "عيادة", "تحاليل" } },
            { "Bills",         new[] { "فاتورة", "كهرباء", "مياه", "انترنت", "تليفون", "ايجار", "غاز", "نت" } },
            { "Education",     new[] { "كورس", "كتاب", "مدرسة", "جامعة", "دروس", "كلية", "محاضرة" } },
        };

        private static readonly Dictionary<string, string[]> EnglishCategoryKeywords = new()
        {
            { "Food",          new[] { "food", "eat", "eating", "lunch", "dinner", "breakfast", "restaurant", "cafe", "coffee", "tea", "juice", "pizza", "burger", "sandwich", "meal" } },
            { "Transport",     new[] { "taxi", "uber", "careem", "metro", "bus", "car", "petrol", "fuel", "transport", "ride", "lyft" } },
            { "Shopping",      new[] { "shopping", "clothes", "shirt", "phone", "laptop", "device" } },
            { "Entertainment", new[] { "cinema", "movie", "game", "fun", "trip", "ticket", "mall", "outing", "netflix", "spotify" } },
            { "Health",        new[] { "doctor", "medicine", "pharmacy", "hospital", "clinic", "treatment", "checkup", "lab", "pills" } },
            { "Bills",         new[] { "bill", "electricity", "water", "internet", "phone bill", "rent", "gas", "subscription" } },
            { "Education",     new[] { "course", "book", "school", "university", "college", "lesson", "class", "tuition" } },
        };

        private static readonly string[] EnglishIncomeKeywords = new[]
        {
    "received", "receive",
    "earned", "earn",
    "got paid", "got",
    "income",
    "salary",
    "bonus",
    "wage", "wages",
    "payment",
    "profit",
    "revenue",
    "refund",
    "reward",
    "gift",
    "deposit",
    "added",
    "credited",
    "transferred to",
    "paid me",
    "sent me",
};

        private static readonly string[] ArabicIncomeKeywords = new[]
        {
    "استلمت", "استلم",
    "اخدت", "اخد", "أخدت",
    "حصلت", "حصل",
    "راتب", "مرتب",
    "بونص", "بونوس",
    "هدية", "هديه",
    "دخل",
    "ربح",
    "عائد",
    "مكافأة", "مكافاة",
    "حولتلي", "حولت لي",
    "ضافت", "ضاف",
    "جالي", "جالى",
    "فلوس جت", "فلوس اجت",
    "اتحول", "اتحولت",
    "استردت", "استرداد",
};

        private static readonly string[] EnglishNoiseWords = new[]
        {
    "spent", "paid", "bought", "purchased", "spend",
    // حروف جر
    "for", "on", "at", "with", "from", "into",
    // أدوات
    "the", "a", "an", "some", "my", "our",
    // ضمائر
    "i", "we",
};

        private static readonly string[] ArabicNoiseWords = new[]
        {
    "اشتريت", "اشترت", "دفعت", "دفع", "سحبت", "سحب", "صرفت", "صرف",
    "استلمت", "اخدت", "حصلت", "حولت",
    "انا", "أنا", "احنا", "هو", "هي",
    "عايز", "بقا", "دلوقتي", "كده", "يعني", "بقى", "ده", "دي",
    "جنيه", "جنيهات", "جنيهًا", "قرش", "دولار", "يورو", "ريال",
    "من", "في", "على", "عن", "مع", "لـ", "ب",
};

        public VoiceExpenseService(
            IRepository<Category> categoryRepository,
            ILogger<VoiceExpenseService> logger)
        {
            _categoryRepository = categoryRepository;
            _logger = logger;
        }

        public async Task<VoiceExpenseResultDto> ParseVoiceTextAsync(
            string text, string language, CancellationToken cancellationToken = default)
        {
            try
            {
                _logger.LogInformation("Parsing voice transaction locally; language hint: {Lang}", language);

                var normalizedText = text.Trim().ToLower();

                var detectedLang = DetectLanguage(normalizedText, language);
                _logger.LogInformation("Detected language: {Lang}", detectedLang);

                var transactionType = DetectTransactionType(normalizedText, detectedLang);
                _logger.LogInformation("Transaction type: {Type}", transactionType);

                var amount = ExtractAmount(normalizedText);
                if (amount == null)
                    return new VoiceExpenseResultDto
                    {
                        IsSuccess = false,
                        ErrorMessage = detectedLang == "ar"
                            ? "لم أستطع تحديد المبلغ من الجملة"
                            : "Could not detect the amount from your speech"
                    };

                var (categoryNameEn, matchedKeyword) = DetectCategory(normalizedText, transactionType, detectedLang);
                var cairoToday = TimeZoneInfo.ConvertTimeFromUtc(DateTime.UtcNow,
                    TimeZoneInfo.FindSystemTimeZoneById("Africa/Cairo")).Date;
                var transactionDate = Regex.IsMatch(normalizedText, @"(امبارح|أمس|امس|yesterday)", RegexOptions.IgnoreCase)
                    ? cairoToday.AddDays(-1)
                    : Regex.IsMatch(normalizedText, @"(النهارده|اليوم|today)", RegexOptions.IgnoreCase)
                        ? cairoToday : (DateTime?)null;

                var category = await _categoryRepository.GetAsync(
                    c => c.NameEn.ToLower() == categoryNameEn.ToLower(),
                    cancellationToken: cancellationToken
                );

                var note = ExtractCleanNote(normalizedText, amount.Value, matchedKeyword, detectedLang);
                var title = BuildTitle(note, matchedKeyword, categoryNameEn, transactionType, detectedLang);

                return new VoiceExpenseResultDto
                {
                    Amount = amount,
                    TransactionType = transactionType,
                    CategoryId = category?.Id,
                    CategoryNameAr = category?.NameAr,
                    CategoryNameEn = category?.NameEn,
                    Note = note,
                    Title = title,
                    IsSuccess = true,
                    HasCategoryEvidence = matchedKeyword != null,
                    TransactionDate = transactionDate
                };
            }
            catch (Exception ex)
            {
                _logger.LogError(ex, "Error parsing voice text");
                return new VoiceExpenseResultDto
                {
                    IsSuccess = false,
                    ErrorMessage = "حدث خطأ أثناء تحليل النص / Error parsing voice"
                };
            }
        }
        private string DetectLanguage(string text, string hintLanguage)
        {
            if (Regex.IsMatch(text, @"[\u0600-\u06FF]"))
                return "ar";

            if (Regex.IsMatch(text, @"[a-zA-Z]"))
                return "en";

            return hintLanguage ?? "ar";
        }

        private string DetectTransactionType(string text, string lang)
        {
            var keywords = lang == "en" ? EnglishIncomeKeywords : ArabicIncomeKeywords;

            foreach (var keyword in keywords.OrderByDescending(k => k.Length))
            {
                if (keyword.Contains(" "))
                {
                    if (text.Contains(keyword.ToLower()))
                        return "Deposit";
                }
                else
                {
                    var pattern = lang == "en"
                        ? $@"\b{Regex.Escape(keyword.ToLower())}\b"
                        : Regex.Escape(keyword.ToLower());

                    if (Regex.IsMatch(text, pattern))
                        return "Deposit";
                }
            }

            return "Withdrawal";
        }

        internal static IReadOnlyList<decimal> ExtractArabicSpokenAmounts(string text)
        {
            var matches = new List<(int Index, int Length, string MatchText, decimal Value)>();
            foreach (var (word, value) in ArabicNumbers.OrderByDescending(k => k.Key.Length))
            {
                var pattern = $@"(?<![\p{{L}}\p{{N}}])(?:[وب])?{Regex.Escape(word)}(?![\p{{L}}\p{{N}}])";
                foreach (Match m in Regex.Matches(text, pattern))
                {
                    if (!matches.Any(existing => m.Index < existing.Index + existing.Length &&
                                                 m.Index + m.Length > existing.Index))
                    {
                        matches.Add((m.Index, m.Length, m.Value, value));
                    }
                }
            }
            if (matches.Count == 0) return Array.Empty<decimal>();

            matches.Sort((a, b) => a.Index.CompareTo(b.Index));

            var groups = new List<List<decimal>>();
            var currentGroup = new List<decimal> { matches[0].Value };
            for (var i = 1; i < matches.Count; i++)
            {
                var prev = matches[i - 1];
                var curr = matches[i];
                var between = text.Substring(prev.Index + prev.Length, curr.Index - (prev.Index + prev.Length)).Trim();
                // Compound Arabic number words connect only via whitespace or "و" (never "ب" or other words).
                var canJoin = (between.Length == 0 || between == "و") && !curr.MatchText.StartsWith('ب');
                if (canJoin)
                {
                    currentGroup.Add(curr.Value);
                }
                else
                {
                    groups.Add(currentGroup);
                    currentGroup = new List<decimal> { curr.Value };
                }
            }
            groups.Add(currentGroup);

            return groups.Select(EvaluateCompoundNumberGroup).ToList();
        }

        internal static IReadOnlyList<decimal> ExtractEnglishSpokenAmounts(string text)
        {
            var matches = new List<(int Index, int Length, decimal Value)>();
            foreach (var (word, value) in EnglishNumbers)
            {
                var pattern = $@"\b{Regex.Escape(word)}\b";
                foreach (Match m in Regex.Matches(text, pattern, RegexOptions.IgnoreCase))
                {
                    matches.Add((m.Index, m.Length, value));
                }
            }
            if (matches.Count == 0) return Array.Empty<decimal>();

            matches.Sort((a, b) => a.Index.CompareTo(b.Index));

            var groups = new List<List<decimal>>();
            var currentGroup = new List<decimal> { matches[0].Value };
            for (var i = 1; i < matches.Count; i++)
            {
                var prev = matches[i - 1];
                var curr = matches[i];
                var between = text.Substring(prev.Index + prev.Length, curr.Index - (prev.Index + prev.Length)).Trim();
                // Compound English numbers connect with whitespace, '-', or 'and'.
                var canJoin = between.Length == 0 || between == "-" ||
                    string.Equals(between, "and", StringComparison.OrdinalIgnoreCase);
                if (canJoin)
                {
                    currentGroup.Add(curr.Value);
                }
                else
                {
                    groups.Add(currentGroup);
                    currentGroup = new List<decimal> { curr.Value };
                }
            }
            groups.Add(currentGroup);

            return groups.Select(EvaluateCompoundNumberGroup).ToList();
        }

        private static decimal EvaluateCompoundNumberGroup(List<decimal> values)
        {
            decimal total = 0m;
            decimal current = 0m;
            foreach (var value in values)
            {
                if (value >= 1000m)
                {
                    total += (current == 0m ? 1m : current) * value;
                    current = 0m;
                }
                else if (value == 100m)
                {
                    current = (current == 0m ? 1m : current) * 100m;
                }
                else
                {
                    current += value;
                }
            }
            return total + current;
        }

        private decimal? ExtractAmount(string text)
        {
            var normalizedDigits = text
                .Replace('٠', '0').Replace('١', '1').Replace('٢', '2')
                .Replace('٣', '3').Replace('٤', '4').Replace('٥', '5')
                .Replace('٦', '6').Replace('٧', '7').Replace('٨', '8')
                .Replace('٩', '9');

            var numericMatch = Regex.Match(normalizedDigits, @"\d+(\.\d+)?");
            if (numericMatch.Success)
                return decimal.Parse(numericMatch.Value);

            var arabicSpoken = ExtractArabicSpokenAmounts(text);
            if (arabicSpoken.Count > 0)
                return arabicSpoken[0];

            var englishSpoken = ExtractEnglishSpokenAmounts(text);
            return englishSpoken.Count > 0 ? englishSpoken[0] : null;
        }

        private (string CategoryEn, string? MatchedKeyword) DetectCategory(
            string text, string transactionType, string lang)
        {
            if (transactionType == "Deposit")
            {
                if (lang == "ar")
                {
                    if (text.Contains("راتب") || text.Contains("مرتب")) return ("Salary", "راتب");
                    if (text.Contains("بونص") || text.Contains("مكافأة")) return ("Bonus", "بونص");
                }
                else
                {
                    if (text.Contains("salary") || text.Contains("wage")) return ("Salary", "salary");
                    if (text.Contains("bonus")) return ("Bonus", "bonus");
                }
                return ("Income", null);
            }

            var keywords = lang == "en" ? EnglishCategoryKeywords : ArabicCategoryKeywords;
            foreach (var (category, kws) in keywords)
            {
                foreach (var kw in kws)
                {
                    if (text.Contains(kw.ToLower()))
                        return (category, kw);
                }
            }

            return ("Other", null);
        }

        private string? ExtractCleanNote(string text, decimal amount, string? matchedKeyword, string lang)
        {
            var working = text;

            working = Regex.Replace(working, @"\d+(\.\d+)?", "");
            working = Regex.Replace(working, @"(جنيه|جنيهات|قرش|دولار|يورو|ريال|pound|dollar|euro|egp|usd|eur|sar|aed)\w*", "", RegexOptions.IgnoreCase);

            var noiseWords = lang == "en" ? EnglishNoiseWords : ArabicNoiseWords;
            foreach (var noise in noiseWords)
            {
                working = Regex.Replace(working, $@"\b{Regex.Escape(noise)}\b", "", RegexOptions.IgnoreCase);
            }

            working = Regex.Replace(working, @"\s+", " ").Trim();

            if (!string.IsNullOrWhiteSpace(working) && working.Length >= 3)
            {
                if (lang == "en" && working.Length > 0)
                    working = char.ToUpper(working[0]) + working[1..];

                return working;
            }

            return matchedKeyword;
        }

        private string BuildTitle(string? note, string? matchedKeyword, string categoryEn, string transactionType, string lang)
        {
            if (!string.IsNullOrWhiteSpace(note) && note.Length >= 2)
                return note;

            if (!string.IsNullOrWhiteSpace(matchedKeyword))
            {
                if (lang == "en")
                    return char.ToUpper(matchedKeyword[0]) + matchedKeyword[1..];
                return matchedKeyword;
            }

            return lang == "en"
                ? (transactionType == "Deposit" ? "Income" : categoryEn)
                : (transactionType == "Deposit" ? "إيراد" : GetArabicCategoryName(categoryEn));
        }

        private string GetArabicCategoryName(string nameEn) => nameEn switch
        {
            "Food" => "طعام",
            "Transport" => "مواصلات",
            "Shopping" => "تسوق",
            "Entertainment" => "ترفيه",
            "Health" => "صحة",
            "Bills" => "فواتير",
            "Education" => "تعليم",
            "Salary" => "راتب",
            "Bonus" => "مكافأة",
            "Income" => "إيراد",
            _ => "مصروف"
        };
    }
}
