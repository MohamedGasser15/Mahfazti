using System.Reflection;
using System.Text.Json;
using System.Text.RegularExpressions;
using Mahfazti.Core.DTOs.Wallet;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;
using Microsoft.Extensions.Logging;

namespace Mahfazti.Core.Services
{
    public class VoiceExpenseService : IVoiceExpenseService
    {
        private readonly IRepository<Category> _categoryRepository;
        private readonly ILogger<VoiceExpenseService> _logger;

        private sealed class VoiceKeywordLexicon
        {
            public Dictionary<string, decimal> ArabicNumbers { get; set; } = new();
            public Dictionary<string, decimal> EnglishNumbers { get; set; } = new();
            public Dictionary<string, string[]> CategoryNameAliases { get; set; } = new();
            public Dictionary<string, string[]> ArabicCategoryKeywords { get; set; } = new();
            public Dictionary<string, string[]> EnglishCategoryKeywords { get; set; } = new();
            public string[] EnglishIncomeKeywords { get; set; } = Array.Empty<string>();
            public string[] ArabicIncomeKeywords { get; set; } = Array.Empty<string>();
            public string[] EnglishNoiseWords { get; set; } = Array.Empty<string>();
            public string[] ArabicNoiseWords { get; set; } = Array.Empty<string>();
        }

        private sealed record CompiledKeywordRule(string Category, Regex Pattern, string DisplayKeyword);

        private static readonly VoiceKeywordLexicon Lexicon = LoadLexicon();
        private static readonly Dictionary<string, decimal> ArabicNumbers = Lexicon.ArabicNumbers;
        private static readonly Dictionary<string, decimal> EnglishNumbers = new(Lexicon.EnglishNumbers, StringComparer.OrdinalIgnoreCase);
        private static readonly Dictionary<string, string[]> CategoryNameAliases = new(Lexicon.CategoryNameAliases, StringComparer.OrdinalIgnoreCase);

        private static readonly Regex HasArabicRegex = new(@"[\u0600-\u06FF]", RegexOptions.Compiled);
        private static readonly Regex HasEnglishRegex = new(@"[a-zA-Z]", RegexOptions.Compiled);
        private static readonly Regex YesterdayRegex = new(@"(امبارح|أمس|امس|yesterday)", RegexOptions.IgnoreCase | RegexOptions.Compiled);
        private static readonly Regex TodayRegex = new(@"(النهارده|اليوم|today)", RegexOptions.IgnoreCase | RegexOptions.Compiled);
        private static readonly Regex NumericAmountRegex = new(@"\d+(\.\d+)?", RegexOptions.Compiled);
        private static readonly Regex CurrencyStripRegex = new(@"(جنيه|جنية|جنيهات|جنيها|جنيهًا|قرش|دولار|يورو|ريال|pound|pounds|dollar|dollars|euro|euros|egp|usd|eur|sar|aed)\w*", RegexOptions.IgnoreCase | RegexOptions.Compiled);
        private static readonly Regex MultiSpaceRegex = new(@"\s+", RegexOptions.Compiled);
        private static readonly Regex TashkeelRegex = new(@"[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]", RegexOptions.Compiled);
        private static readonly Regex RepeatCharRegex = new(@"(.)\1{2,}", RegexOptions.Compiled);
        private static readonly Regex WordTokenRegex = new(@"[\p{L}]{5,}", RegexOptions.Compiled);

        private static readonly (string Category, string NormalizedKeyword, string DisplayKeyword)[] ArabicFuzzyCategoryTokens = BuildFuzzyCategoryTokens(Lexicon.ArabicCategoryKeywords);
        private static readonly (string Category, string NormalizedKeyword, string DisplayKeyword)[] EnglishFuzzyCategoryTokens = BuildFuzzyCategoryTokens(Lexicon.EnglishCategoryKeywords);
        private static readonly (string NormalizedWord, decimal Value)[] ArabicFuzzyNumbers = ArabicNumbers
            .Where(k => NormalizeForMatching(k.Key).Length >= 5 && !k.Key.Contains(' '))
            .Select(k => (NormalizeForMatching(k.Key), k.Value))
            .DistinctBy(x => x.Item1)
            .ToArray();

        private static readonly Regex ArabicIncomeRegex = BuildBoundaryAltRegex(Lexicon.ArabicIncomeKeywords);
        private static readonly Regex EnglishIncomeRegex = BuildBoundaryAltRegex(Lexicon.EnglishIncomeKeywords, ignoreCase: true);

        private static readonly Regex ArabicSalaryRegex = new(@"(?<![\p{L}\p{N}])(راتب|راتبي|الراتب|غاتب|مرتب|مرتبي|المرتب|مغتب|قبض|قبضت|قبضتي|القبض|معاش|معاشي|المعاش|ماهية|ماهيه)(?![\p{L}\p{N}])", RegexOptions.Compiled);
        private static readonly Regex ArabicBonusRegex = new(@"(?<![\p{L}\p{N}])(بونص|بونوس|بونوص|مكافأة|مكافاة|مكافاه|علاوة|علاوه|العلاوة|حافز|حوافز|عمولة|عموله|إكرامية|اكرامية|بقشيش)(?![\p{L}\p{N}])", RegexOptions.Compiled);
        private static readonly Regex EnglishSalaryRegex = new(@"\b(salary|sallary|salery|wage|wages|paycheck|pay cheque|payday|pension|stipend|allowance)\b", RegexOptions.IgnoreCase | RegexOptions.Compiled);
        private static readonly Regex EnglishBonusRegex = new(@"\b(bonus|bonuss|commission|reward|cashback|cash back|reimbursement)\b", RegexOptions.IgnoreCase | RegexOptions.Compiled);

        private static readonly CompiledKeywordRule[] ArabicCategoryRules = BuildCategoryRules(Lexicon.ArabicCategoryKeywords, ignoreCase: false);
        private static readonly CompiledKeywordRule[] EnglishCategoryRules = BuildCategoryRules(Lexicon.EnglishCategoryKeywords, ignoreCase: true);

        private static readonly (Regex Pattern, decimal Value)[] ArabicNumberPatterns = ArabicNumbers
            .OrderByDescending(k => k.Key.Length)
            .Select(k => (new Regex($@"(?<![\p{{L}}\p{{N}}])(?:[وب])?{Regex.Escape(k.Key)}(?![\p{{L}}\p{{N}}])", RegexOptions.Compiled), k.Value))
            .ToArray();

        private static readonly (Regex Pattern, decimal Value)[] EnglishNumberPatterns = EnglishNumbers
            .OrderByDescending(k => k.Key.Length)
            .Select(k => (new Regex($@"\b{Regex.Escape(k.Key)}\b", RegexOptions.IgnoreCase | RegexOptions.Compiled), k.Value))
            .ToArray();

        private static readonly Regex ArabicTitleStripRegex = BuildBoundaryAltRegex(
            Lexicon.ArabicNoiseWords
                .Concat(Lexicon.ArabicIncomeKeywords)
                .Concat(ArabicNumbers.Keys)
                .Distinct(),
            allowArabicConjunctionPrefix: true);

        private static readonly Regex EnglishTitleStripRegex = BuildBoundaryAltRegex(
            Lexicon.EnglishNoiseWords
                .Concat(Lexicon.EnglishIncomeKeywords)
                .Concat(EnglishNumbers.Keys)
                .Distinct(),
            ignoreCase: true);

        private static VoiceKeywordLexicon LoadLexicon()
        {
            var assembly = Assembly.GetExecutingAssembly();
            const string resourceName = "Mahfazti.Core.Resources.voice_keywords.json";
            using var stream = assembly.GetManifestResourceStream(resourceName)
                ?? throw new InvalidOperationException($"Embedded resource '{resourceName}' not found.");
            return JsonSerializer.Deserialize<VoiceKeywordLexicon>(stream,
                new JsonSerializerOptions { PropertyNameCaseInsensitive = true })
                ?? throw new InvalidOperationException($"Failed to deserialize '{resourceName}'.");
        }

        private static Regex BuildBoundaryAltRegex(
            IEnumerable<string> words,
            bool ignoreCase = false,
            bool allowArabicConjunctionPrefix = false)
        {
            var ordered = words
                .Where(w => !string.IsNullOrWhiteSpace(w))
                .Select(w => w.Trim().ToLowerInvariant())
                .Distinct()
                .OrderByDescending(w => w.Length)
                .Select(Regex.Escape);
            var prefix = allowArabicConjunctionPrefix ? "(?:[وب])?" : string.Empty;
            var options = RegexOptions.Compiled | (ignoreCase ? RegexOptions.IgnoreCase : RegexOptions.None);
            return new Regex($@"(?<![\p{{L}}\p{{N}}]){prefix}(?:{string.Join("|", ordered)})(?![\p{{L}}\p{{N}}])", options);
        }

        private static CompiledKeywordRule[] BuildCategoryRules(Dictionary<string, string[]> map, bool ignoreCase)
        {
            var options = RegexOptions.Compiled | (ignoreCase ? RegexOptions.IgnoreCase : RegexOptions.None);
            var rules = new List<CompiledKeywordRule>();
            foreach (var (category, kws) in map)
            {
                foreach (var kw in kws.OrderByDescending(k => k.Length))
                {
                    var lowerKw = kw.ToLowerInvariant();
                    var pattern = new Regex($@"(?<![\p{{L}}\p{{N}}]){Regex.Escape(lowerKw)}(?![\p{{L}}\p{{N}}])", options);
                    rules.Add(new CompiledKeywordRule(category, pattern, kw));
                }
            }
            return rules.ToArray();
        }

        private static (string Category, string NormalizedKeyword, string DisplayKeyword)[] BuildFuzzyCategoryTokens(
            Dictionary<string, string[]> map)
        {
            var list = new List<(string, string, string)>();
            var seen = new HashSet<string>(StringComparer.Ordinal);
            foreach (var (category, kws) in map)
            {
                foreach (var kw in kws)
                {
                    if (kw.Contains(' ')) continue;
                    var norm = NormalizeForMatching(kw);
                    if (norm.Length < 5 || !seen.Add($"{category}|{norm}")) continue;
                    list.Add((category, norm, kw));
                }
            }
            return list.ToArray();
        }

        internal static string NormalizeForMatching(string input)
        {
            if (string.IsNullOrWhiteSpace(input)) return string.Empty;
            var s = TashkeelRegex.Replace(input.ToLowerInvariant(), "");
            s = s.Replace('أ', 'ا').Replace('إ', 'ا').Replace('آ', 'ا')
                 .Replace('ة', 'ه').Replace('ى', 'ي')
                 .Replace('ؤ', 'ء').Replace('ئ', 'ء');
            s = RepeatCharRegex.Replace(s, "$1");
            return s;
        }

        private static int LevenshteinDistance(string a, string b, int maxDistance)
        {
            if (Math.Abs(a.Length - b.Length) > maxDistance) return maxDistance + 1;
            var prev = new int[b.Length + 1];
            var curr = new int[b.Length + 1];
            for (var j = 0; j <= b.Length; j++) prev[j] = j;

            for (var i = 1; i <= a.Length; i++)
            {
                curr[0] = i;
                var rowMin = curr[0];
                for (var j = 1; j <= b.Length; j++)
                {
                    var cost = a[i - 1] == b[j - 1] ? 0 : 1;
                    curr[j] = Math.Min(Math.Min(curr[j - 1] + 1, prev[j] + 1), prev[j - 1] + cost);
                    if (curr[j] < rowMin) rowMin = curr[j];
                }
                if (rowMin > maxDistance) return maxDistance + 1;
                (prev, curr) = (curr, prev);
            }
            return prev[b.Length];
        }

        private static (string CategoryEn, string? MatchedKeyword) FuzzyMatchCategory(string text, string lang)
        {
            var normalized = NormalizeForMatching(text);
            var candidates = lang == "en" ? EnglishFuzzyCategoryTokens : ArabicFuzzyCategoryTokens;
            var bestScore = int.MaxValue;
            var isAmbiguous = false;
            (string Category, string? Keyword) best = ("Other", null);

            foreach (Match m in WordTokenRegex.Matches(normalized))
            {
                var token = m.Value;
                var maxDist = token.Length >= 7 ? 2 : 1;
                foreach (var (category, normKw, displayKw) in candidates)
                {
                    if (normKw[0] != token[0]) continue;
                    var dist = LevenshteinDistance(token, normKw, maxDist);
                    if (dist > maxDist) continue;
                    if (dist < bestScore)
                    {
                        bestScore = dist;
                        best = (category, displayKw);
                        isAmbiguous = false;
                    }
                    else if (dist == bestScore && !string.Equals(category, best.Category, StringComparison.OrdinalIgnoreCase))
                    {
                        isAmbiguous = true;
                    }
                }
            }
            return isAmbiguous ? ("Other", null) : best;
        }

        private static decimal? FuzzyMatchArabicNumber(string text)
        {
            var normalized = NormalizeForMatching(text);
            var bestScore = int.MaxValue;
            var isAmbiguous = false;
            decimal? bestValue = null;

            foreach (Match m in WordTokenRegex.Matches(normalized))
            {
                var token = m.Value;
                var maxDist = token.Length >= 7 ? 2 : 1;
                foreach (var (normWord, value) in ArabicFuzzyNumbers)
                {
                    if (normWord[0] != token[0]) continue;
                    var dist = LevenshteinDistance(token, normWord, maxDist);
                    if (dist > maxDist) continue;
                    if (dist < bestScore)
                    {
                        bestScore = dist;
                        bestValue = value;
                        isAmbiguous = false;
                    }
                    else if (dist == bestScore && value != bestValue)
                    {
                        isAmbiguous = true;
                    }
                }
            }
            return isAmbiguous ? null : bestValue;
        }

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
                var transactionDate = YesterdayRegex.IsMatch(normalizedText)
                    ? cairoToday.AddDays(-1)
                    : TodayRegex.IsMatch(normalizedText)
                        ? cairoToday : (DateTime?)null;

                var candidateNames = CategoryNameAliases.TryGetValue(categoryNameEn, out var aliases)
                    ? aliases
                    : new[] { categoryNameEn.ToLowerInvariant() };
                var category = await _categoryRepository.GetAsync(
                    c => c.IsActive && candidateNames.Contains(c.NameEn.ToLower()),
                    cancellationToken: cancellationToken
                );

                var note = ExtractCleanNote(normalizedText, detectedLang, matchedKeyword);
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
                _logger.LogError(ex, "Error parsing voice text locally");
                return new VoiceExpenseResultDto
                {
                    IsSuccess = false,
                    ErrorMessage = "حدث خطأ أثناء تحليل النص / Error parsing voice"
                };
            }
        }

        private string DetectLanguage(string text, string hintLanguage)
        {
            if (HasArabicRegex.IsMatch(text))
                return "ar";

            if (HasEnglishRegex.IsMatch(text))
                return "en";

            return hintLanguage ?? "ar";
        }

        private string DetectTransactionType(string text, string lang)
        {
            var regex = lang == "en" ? EnglishIncomeRegex : ArabicIncomeRegex;
            return regex.IsMatch(text) ? "Deposit" : "Withdrawal";
        }

        internal static IReadOnlyList<decimal> ExtractArabicSpokenAmounts(string text)
        {
            var matches = new List<(int Index, int Length, string MatchText, decimal Value)>();
            foreach (var (pattern, value) in ArabicNumberPatterns)
            {
                foreach (Match m in pattern.Matches(text))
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
            foreach (var (pattern, value) in EnglishNumberPatterns)
            {
                foreach (Match m in pattern.Matches(text))
                {
                    if (!matches.Any(existing => m.Index < existing.Index + existing.Length &&
                                                 m.Index + m.Length > existing.Index))
                    {
                        matches.Add((m.Index, m.Length, value));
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
            decimal total = 0;
            decimal current = 0;
            foreach (var val in values)
            {
                if (val == 100)
                {
                    current = (current == 0 ? 1 : current) * 100;
                }
                else if (val >= 1000)
                {
                    current = (current == 0 ? 1 : current) * val;
                    total += current;
                    current = 0;
                }
                else
                {
                    current += val;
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

            var numericMatch = NumericAmountRegex.Match(normalizedDigits);
            if (numericMatch.Success)
                return decimal.Parse(numericMatch.Value);

            var arabicSpoken = ExtractArabicSpokenAmounts(text);
            if (arabicSpoken.Count > 0)
                return arabicSpoken[0];

            var englishSpoken = ExtractEnglishSpokenAmounts(text);
            if (englishSpoken.Count > 0)
                return englishSpoken[0];

            return FuzzyMatchArabicNumber(text);
        }

        private (string CategoryEn, string? MatchedKeyword) DetectCategory(
            string text, string transactionType, string lang)
        {
            if (transactionType == "Deposit")
            {
                if (lang == "ar")
                {
                    if (ArabicSalaryRegex.IsMatch(text)) return ("Salary", "راتب");
                    if (ArabicBonusRegex.IsMatch(text)) return ("Bonus", "بونص");
                }
                else
                {
                    if (EnglishSalaryRegex.IsMatch(text)) return ("Salary", "salary");
                    if (EnglishBonusRegex.IsMatch(text)) return ("Bonus", "bonus");
                }
                return ("Income", null);
            }

            var rules = lang == "en" ? EnglishCategoryRules : ArabicCategoryRules;
            foreach (var rule in rules)
            {
                if (rule.Pattern.IsMatch(text))
                    return (rule.Category, rule.DisplayKeyword);
            }

            return FuzzyMatchCategory(text, lang);
        }

        private string? ExtractCleanNote(string text, string lang, string? matchedKeyword)
        {
            var working = NumericAmountRegex.Replace(
                text
                    .Replace('٠', '0').Replace('١', '1').Replace('٢', '2')
                    .Replace('٣', '3').Replace('٤', '4').Replace('٥', '5')
                    .Replace('٦', '6').Replace('٧', '7').Replace('٨', '8')
                    .Replace('٩', '9'),
                "");
            working = CurrencyStripRegex.Replace(working, "");

            var stripRegex = lang == "en" ? EnglishTitleStripRegex : ArabicTitleStripRegex;
            working = stripRegex.Replace(working, "");
            working = MultiSpaceRegex.Replace(working, " ").Trim();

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
            "Bonus" => "بونص",
            "Income" => "إيراد",
            _ => "مصروف"
        };
    }
}
