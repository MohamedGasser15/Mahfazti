using System;
using System.Collections.Generic;
using System.Linq;
using System.Net.Http;
using System.Net.Http.Json;
using System.Text;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Threading.Tasks;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging;
using Mahfazti.Core.DTOs.Ai;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;

namespace Mahfazti.Core.Services
{
    public class AiFinancialService : IAiFinancialService
    {
        private readonly HttpClient _httpClient;
        private readonly IRepository<AiConversation> _convRepo;
        private readonly IRepository<AiMessage> _msgRepo;
        private readonly IRepository<Account> _accountRepo;
        private readonly IRepository<WalletTransaction> _transactionRepo;
        private readonly IRepository<Category> _categoryRepo;
        private readonly IRepository<UserBudget> _budgetRepo;
        private readonly IVoiceExpenseService _fallbackVoiceService;
        private readonly IConfiguration _config;
        private readonly ILogger<AiFinancialService> _logger;
        private readonly VoiceHistoryMatcher? _historyMatcher;
        private readonly IAiGateway? _gateway;
        private readonly ISemanticCategoryMatcher? _semanticMatcher;

        public AiFinancialService(
            HttpClient httpClient,
            IRepository<AiConversation> convRepo,
            IRepository<AiMessage> msgRepo,
            IRepository<Account> accountRepo,
            IRepository<WalletTransaction> transactionRepo,
            IRepository<Category> categoryRepo,
            IRepository<UserBudget> budgetRepo,
            IVoiceExpenseService fallbackVoiceService,
            IConfiguration config,
            ILogger<AiFinancialService> logger,
            VoiceHistoryMatcher? historyMatcher = null,
            IAiGateway? gateway = null,
            ISemanticCategoryMatcher? semanticMatcher = null)
        {
            _httpClient = httpClient;
            _convRepo = convRepo;
            _msgRepo = msgRepo;
            _accountRepo = accountRepo;
            _transactionRepo = transactionRepo;
            _categoryRepo = categoryRepo;
            _budgetRepo = budgetRepo;
            _fallbackVoiceService = fallbackVoiceService;
            _config = config;
            _logger = logger;
            _historyMatcher = historyMatcher;
            _gateway = gateway;
            _semanticMatcher = semanticMatcher;
        }

        public async Task<AiChatResponseDto> ChatAsync(string userId, AiChatRequestDto request)
        {
            var userText = request.Message?.Trim() ?? string.Empty;
            if (string.IsNullOrWhiteSpace(userText))
            {
                return new AiChatResponseDto
                {
                    ConversationId = request.ConversationId ?? string.Empty,
                    Reply = "أهلاً بك! كيف يمكنني مساعدتك مالياً اليوم؟"
                };
            }

            // 1. Resolve or create conversation
            AiConversation? conversation = null;
            if (!string.IsNullOrEmpty(request.ConversationId))
            {
                conversation = await _convRepo.GetAsync(c => c.Id == request.ConversationId && c.UserId == userId);
            }

            if (conversation == null)
            {
                var titleSnippet = userText.Length > 35 ? userText.Substring(0, 35) + "..." : userText;
                conversation = new AiConversation
                {
                    Id = Guid.NewGuid().ToString(),
                    UserId = userId,
                    Title = titleSnippet,
                    CreatedAt = DateTime.UtcNow
                };
                await _convRepo.CreateAsync(conversation);
                await _convRepo.SaveAsync();

                var welcomeMessage = request.WelcomeMessage?.Trim();
                if (!string.IsNullOrWhiteSpace(welcomeMessage) && welcomeMessage.Length <= 500)
                {
                    await _msgRepo.CreateAsync(new AiMessage
                    {
                        ConversationId = conversation.Id,
                        Role = "assistant",
                        Content = welcomeMessage,
                        CreatedAt = DateTime.UtcNow
                    });
                    await _msgRepo.SaveAsync();
                }
            }

            // Save user message
            var userMsgEntity = new AiMessage
            {
                ConversationId = conversation.Id,
                Role = "user",
                Content = userText,
                CreatedAt = DateTime.UtcNow
            };
            await _msgRepo.CreateAsync(userMsgEntity);
            await _msgRepo.SaveAsync();

            // 2. Load context: accounts, current month transactions, budget
            var contextPrompt = await BuildUserFinancialContextAsync(userId);

            // 3. Load previous messages in this conversation (up to last 10)
            var history = await _msgRepo.GetAllAsync(
                filter: m => m.ConversationId == conversation.Id,
                orderBy: q => q.OrderByDescending(m => m.CreatedAt),
                take: 10,
                isTracking: false
            );
            history.Reverse();

            // 4. Call Gemini
            string assistantReply;
            try
            {
                assistantReply = await CallGeminiAsync(
                    userId, contextPrompt, history, userText, request.Language);
            }
            catch (Exception ex)
            {
                _logger.LogWarning(ex, "Gemini call failed, generating contextual fallback response.");
                assistantReply = GenerateFallbackChatResponse(
                    userText, contextPrompt, request.Language);
            }

            // Save assistant message
            var assistantMsgEntity = new AiMessage
            {
                ConversationId = conversation.Id,
                Role = "assistant",
                Content = assistantReply,
                CreatedAt = DateTime.UtcNow
            };
            await _msgRepo.CreateAsync(assistantMsgEntity);

            conversation.UpdatedAt = DateTime.UtcNow;
            await _convRepo.UpdateAsync(conversation);
            await _convRepo.SaveAsync();

            return new AiChatResponseDto
            {
                ConversationId = conversation.Id,
                Reply = assistantReply,
                Timestamp = DateTime.UtcNow
            };
        }

        public async Task<List<AiConversationDto>> GetConversationsAsync(string userId)
        {
            var list = await _convRepo.GetAllAsync(
                filter: c => c.UserId == userId,
                includeProperties: "Messages",
                orderBy: q => q.OrderByDescending(c => c.UpdatedAt ?? c.CreatedAt),
                isTracking: false
            );

            return list.Select(c => new AiConversationDto
            {
                Id = c.Id,
                Title = c.Title,
                CreatedAt = c.CreatedAt,
                UpdatedAt = c.UpdatedAt,
                MessagesCount = c.Messages?.Count ?? 0,
                LastMessageSnippet = c.Messages?.OrderByDescending(m => m.CreatedAt).FirstOrDefault()?.Content
            }).ToList();
        }

        public async Task<List<AiMessageDto>> GetConversationMessagesAsync(string conversationId, string userId)
        {
            var conversation = await _convRepo.GetAsync(c => c.Id == conversationId && c.UserId == userId);
            if (conversation == null) return new List<AiMessageDto>();

            var messages = await _msgRepo.GetAllAsync(
                filter: m => m.ConversationId == conversationId,
                orderBy: q => q.OrderBy(m => m.CreatedAt),
                isTracking: false
            );

            return messages.Select(m => new AiMessageDto
            {
                Id = m.Id,
                ConversationId = m.ConversationId,
                Role = m.Role,
                Content = m.Content,
                CreatedAt = m.CreatedAt
            }).ToList();
        }

        public async Task<bool> DeleteConversationAsync(string conversationId, string userId)
        {
            var conversation = await _convRepo.GetAsync(c => c.Id == conversationId && c.UserId == userId, isTracking: true);
            if (conversation == null) return false;

            await _convRepo.DeleteAsync(conversation);
            await _convRepo.SaveAsync();
            return true;
        }

        public async Task<ParsedExpenseResponseDto> ParseVoiceExpenseAsync(
            string userId,
            string text,
            string language = "ar",
            string? clientRequestId = null)
        {
            if (string.IsNullOrWhiteSpace(text))
            {
                return new ParsedExpenseResponseDto { RawText = text };
            }

            var categories = await _categoryRepo.GetAllAsync(c => c.IsActive && (c.UserId == null || c.UserId == userId), isTracking: false);
            var accounts = await _accountRepo.GetAllAsync(a => a.UserId == userId && !a.IsDeleted, isTracking: false);

            var local = await _fallbackVoiceService.ParseVoiceTextAsync(text, language);
            VoiceHistoryMatch? history = null;
            if (local.IsSuccess && _historyMatcher != null)
            {
                history = await _historyMatcher.MatchAsync(userId, text, local.TransactionType, categories, accounts);
            }
            var customCategoryMatch = FindCategoryByTagOrName(categories, userId, text);
            var selectedCategoryId = history?.CategoryId ?? customCategoryMatch?.Id ?? local.CategoryId;
            var selectedCategory = categories.FirstOrDefault(c => c.Id == selectedCategoryId)
                ?? (!string.IsNullOrWhiteSpace(local.CategoryNameEn)
                    ? categories.FirstOrDefault(c => string.Equals(c.NameEn, local.CategoryNameEn, StringComparison.OrdinalIgnoreCase))
                    : null);
            selectedCategoryId = selectedCategory?.Id;
            // A returned DTO is not evidence of a complete parse. Multiple amounts and transfers
            // must not silently become a single expense with the first number.
            var numericMatches = System.Text.RegularExpressions.Regex.Matches(text,
                @"[0-9٠-٩]+(?:[.,][0-9٠-٩]+)?");
            var lowerText = text.Trim().ToLower();
            var arabicSpokenAmounts = VoiceExpenseService.ExtractArabicSpokenAmounts(lowerText);
            var englishSpokenAmounts = VoiceExpenseService.ExtractEnglishSpokenAmounts(lowerText);
            var spokenCount = arabicSpokenAmounts.Count + englishSpokenAmounts.Count;
            var hasMultipleAmounts = numericMatches.Count > 1 ||
                (numericMatches.Count == 1 && spokenCount > 0) ||
                spokenCount > 1;
            var hasUnsupportedIntent = System.Text.RegularExpressions.Regex.IsMatch(text,
                @"(?:^|[\s\p{P}])(transfer|transferred|حولت|وحولت|تحويل|حوّلت)(?=$|[\s\p{P}])",
                System.Text.RegularExpressions.RegexOptions.IgnoreCase);
            var nonEgpCurrency = System.Text.RegularExpressions.Regex.IsMatch(text,
                @"\b(usd|eur|sar|aed|dollar|euro|riyals?|دولار|يورو|ريال|درهم)\b",
                System.Text.RegularExpressions.RegexOptions.IgnoreCase);
            if (local.IsSuccess && local.Amount > 0 && selectedCategory != null &&
                (local.HasCategoryEvidence || history?.CategoryId != null || customCategoryMatch != null) &&
                !hasMultipleAmounts && !hasUnsupportedIntent && !nonEgpCurrency)
            {
                var parseSource = history?.CategoryId != null ? "history" : "local";
                var analysisId = _gateway == null ? (long?)null : await _gateway.RecordLocalAsync(
                    userId, "voice", parseSource, selectedCategory.Id, history?.SuggestedAccountId,
                    clientRequestId: clientRequestId);
                return new ParsedExpenseResponseDto
                {
                    Title = local.Title ?? local.Note ?? string.Empty,
                    Amount = local.Amount.Value,
                    Type = local.TransactionType,
                    CategoryId = selectedCategory.Id,
                    CategoryName = selectedCategory.NameAr,
                    SuggestedAccountId = history?.SuggestedAccountId,
                    Currency = "EGP",
                    TransactionDate = local.TransactionDate,
                    Confidence = history?.CategoryId != null ? history.Confidence : 0.75,
                    ParseSource = parseSource,
                    AnalysisId = analysisId,
                    RawText = text
                };
            }

            if (local.IsSuccess && local.Amount > 0 &&
                (local.TransactionType == "Withdrawal" || local.TransactionType == "Deposit") &&
                !hasMultipleAmounts && !hasUnsupportedIntent && !nonEgpCurrency &&
                _semanticMatcher != null)
            {
                var semanticMatch = await _semanticMatcher.MatchAsync(text, categories);
                var semanticCategory = semanticMatch == null
                    ? null
                    : categories.FirstOrDefault(c => c.Id == semanticMatch.CategoryId);
                if (semanticCategory != null)
                {
                    var analysisId = _gateway == null ? (long?)null : await _gateway.RecordLocalAsync(
                        userId, "voice", "semantic", semanticCategory.Id, null,
                        clientRequestId: clientRequestId);
                    return new ParsedExpenseResponseDto
                    {
                        Title = local.Title ?? local.Note ?? string.Empty,
                        Amount = local.Amount.Value,
                        Type = local.TransactionType,
                        CategoryId = semanticCategory.Id,
                        CategoryName = semanticCategory.NameAr,
                        Currency = "EGP",
                        TransactionDate = local.TransactionDate,
                        Confidence = Math.Clamp(semanticMatch!.Similarity, 0.0, 1.0),
                        ParseSource = "semantic",
                        AnalysisId = analysisId,
                        RawText = text
                    };
                }
            }

            if (_gateway != null && !hasUnsupportedIntent && !nonEgpCurrency && !hasMultipleAmounts)
            {
                // Only send the recognized text and candidate labels relevant to this sentence.
                // Historical transactions, balances and unrelated account names stay on our server.
                var candidateCategories = categories.Where(c =>
                    MatchesCategoryName(text, c.NameAr) || MatchesCategoryName(text, c.NameEn))
                    .OrderBy(c => c.UserId != null ? 0 : 1)
                    .Take(12).ToList();
                if (candidateCategories.Count == 0)
                    candidateCategories = categories
                        .OrderBy(c => c.UserId != null ? 0 : 1)
                        .Take(24).ToList();
                var mentionedAccounts = accounts.Where(a => a.Name.Length >= 3 &&
                    text.Contains(a.Name, StringComparison.OrdinalIgnoreCase)).Take(5).ToList();
                var catList = string.Join(",", candidateCategories.Select(c =>
                    string.IsNullOrWhiteSpace(c.Keywords)
                        ? $"{c.Id}:{c.NameAr}/{c.NameEn}"
                        : $"{c.Id}:{c.NameAr}/{c.NameEn}({c.Keywords})"));
                var accList = string.Join(",", mentionedAccounts.Select(a => $"{a.Id}:{a.Name}"));
                var cairoToday = TimeZoneInfo.ConvertTimeFromUtc(DateTime.UtcNow,
                    TimeZoneInfo.FindSystemTimeZoneById("Africa/Cairo")).Date;
                var prompt = $"Today in Cairo is {cairoToday:yyyy-MM-dd}. Extract one Withdrawal or Deposit from: {text}\n" +
                    $"Categories: {catList}\nMentioned accounts: {accList}\n" +
                    "Return JSON {title,amount,type,categoryId,accountId,currency,transactionDate}; use null for unknowns. " +
                    "Only set transactionDate if the text explicitly mentions a date (today/yesterday/specific date); otherwise use null. " +
                    "Do not invent values or return transfers or multiple transactions.";
                bool IsValidProposal(ParsedExpenseResponseDto? proposal) =>
                    proposal != null && proposal.Amount > 0 && proposal.Amount <= 1_000_000_000m &&
                    (!local.Amount.HasValue || proposal.Amount == local.Amount.Value) &&
                    (proposal.Type == "Withdrawal" || proposal.Type == "Deposit") &&
                    proposal.CategoryId.HasValue && candidateCategories.Any(c => c.Id == proposal.CategoryId) &&
                    (!proposal.AccountId.HasValue || mentionedAccounts.Any(a => a.Id == proposal.AccountId)) &&
                    (proposal.Currency == null || string.Equals(proposal.Currency, "EGP", StringComparison.OrdinalIgnoreCase)) &&
                    (proposal.TransactionDate?.Date == local.TransactionDate?.Date ||
                     (!local.TransactionDate.HasValue && proposal.TransactionDate?.Date == cairoToday));
                bool ValidOutput(string output)
                {
                    try
                    {
                        var proposal = JsonSerializer.Deserialize<ParsedExpenseResponseDto>(output,
                            new JsonSerializerOptions { PropertyNameCaseInsensitive = true });
                        return IsValidProposal(proposal);
                    }
                    catch (JsonException) { return false; }
                }
                var result = await _gateway.GenerateAsync(userId, "voice", prompt,
                    requireJson: true, validator: ValidOutput, clientRequestId: clientRequestId);
                if (result != null)
                {
                    try
                    {
                        var parsed = JsonSerializer.Deserialize<ParsedExpenseResponseDto>(result.Text,
                            new JsonSerializerOptions { PropertyNameCaseInsensitive = true });
                        if (IsValidProposal(parsed))
                        {
                            var matchedCategory = candidateCategories.First(c => c.Id == parsed!.CategoryId);
                            parsed!.CategoryName = matchedCategory.NameAr;
                            parsed.Currency = "EGP";
                            if (!local.TransactionDate.HasValue) parsed.TransactionDate = null;
                            parsed.Title = string.IsNullOrWhiteSpace(parsed.Title)
                                ? (local.Title ?? local.Note ?? string.Empty)
                                : parsed.Title.Trim()[..Math.Min(parsed.Title.Trim().Length, 200)];
                            parsed.SuggestedAccountId = parsed.AccountId;
                            parsed.AccountId = null;
                            parsed.ParseSource = "cloud";
                            parsed.AnalysisId = result.UsageId;
                            await _gateway.SetProposalAsync(userId, result.UsageId,
                                parsed.CategoryId, parsed.SuggestedAccountId);
                            parsed.RawText = text;
                            return parsed;
                        }
                    }
                    catch (JsonException)
                    {
                        _logger.LogWarning("AI voice response did not match the expected JSON shape.");
                    }
                }
            }

            return new ParsedExpenseResponseDto
            {
                Title = local.Title ?? local.Note ?? string.Empty,
                Amount = local.Amount ?? 0m,
                Type = local.TransactionType,
                CategoryId = selectedCategoryId,
                CategoryName = selectedCategory?.NameAr,
                TransactionDate = local.TransactionDate,
                Currency = "EGP",
                Confidence = 0.4,
                ParseSource = "incomplete-local",
                RawText = text
            };
        }

        private async Task<string> CallGeminiAsync(
            string userId,
            string contextPrompt,
            List<AiMessage> history,
            string userMessage,
            string language)
        {
            if (_gateway == null) throw new InvalidOperationException("AI gateway is unavailable");
            var instruction = string.Equals(language, "en", StringComparison.OrdinalIgnoreCase)
                ? "Reply concisely in English." : "رد بالعربية المصرية باختصار.";
            var recent = string.Join("\n", history.TakeLast(4).Select(m => $"{m.Role}: {m.Content}"));
            var prompt = $"You are Mahfazti's finance assistant. {instruction} " +
                "Distinguish spendable cash from stored assets. Never invent financial values.\n" +
                contextPrompt + "\n" + recent + "\nUser: " + userMessage;
            var result = await _gateway.GenerateAsync(userId, "ask", prompt, requireJson: false);
            if (result == null || string.IsNullOrWhiteSpace(result.Text))
                throw new HttpRequestException("No configured AI route returned a response.");
            return result.Text;
        }

        private async Task<string> BuildUserFinancialContextAsync(string userId)
        {
            var accounts = await _accountRepo.GetAllAsync(a => a.UserId == userId && !a.IsDeleted, isTracking: false);
            var now = DateTime.UtcNow;
            var startOfMonth = new DateTime(now.Year, now.Month, 1);

            var transactions = await _transactionRepo.GetAllAsync(
                filter: t => t.UserId == userId && !t.IsDeleted && t.TransactionDate >= startOfMonth,
                includeProperties: "Category",
                isTracking: false
            );

            var liquidAccounts = accounts.Where(a => 
                !string.Equals(a.Type, "gold", StringComparison.OrdinalIgnoreCase) &&
                !string.Equals(a.Type, "silver", StringComparison.OrdinalIgnoreCase) &&
                !string.Equals(a.Type, "credit_card", StringComparison.OrdinalIgnoreCase) &&
                !string.Equals(a.Type, "investment", StringComparison.OrdinalIgnoreCase) &&
                !string.Equals(a.Type, "certificate", StringComparison.OrdinalIgnoreCase) &&
                string.IsNullOrEmpty(a.PropertyCategory)).ToList();

            var metalAccounts = accounts.Where(a => 
                string.Equals(a.Type, "gold", StringComparison.OrdinalIgnoreCase) ||
                string.Equals(a.Type, "silver", StringComparison.OrdinalIgnoreCase)).ToList();

            var physicalAndInvestments = accounts.Where(a => 
                !liquidAccounts.Contains(a) && 
                !metalAccounts.Contains(a) && 
                !string.Equals(a.Type, "credit_card", StringComparison.OrdinalIgnoreCase)).ToList();

            var creditAccounts = accounts.Where(a => string.Equals(a.Type, "credit_card", StringComparison.OrdinalIgnoreCase)).ToList();

            decimal liquidBalance = liquidAccounts.Sum(a => a.Balance);
            decimal metalsValue = metalAccounts.Sum(a => a.Balance);
            decimal physicalAndInvestmentValue = physicalAndInvestments.Sum(a => a.Balance);
            decimal totalAssetsValue = metalsValue + physicalAndInvestmentValue;
            decimal debt = creditAccounts.Sum(a => Math.Abs(a.Balance));
            decimal netWorth = (liquidBalance + totalAssetsValue) - debt;

            var (totalIncome, totalExpenses) = SpendingAccountingRules.ComputeCashflowTotals(transactions);
            var categoryGross = new Dictionary<string, decimal>();
            var categoryRefunds = new Dictionary<string, decimal>();
            var unconvertedCurrencies = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            foreach (var t in transactions)
            {
                if (SpendingAccountingRules.IsExcludedFromSpending(t)) continue;
                var relevant = SpendingAccountingRules.IsExpense(t) ||
                    SpendingAccountingRules.IsRefund(t) ||
                    (SpendingAccountingRules.IsTransfer(t) && t.TransferFee > 0m);
                if (!SpendingAccountingRules.TryResolveBaseRate(t, out var rate))
                {
                    if (relevant && !string.IsNullOrWhiteSpace(t.Currency))
                        unconvertedCurrencies.Add(t.Currency.Trim().ToUpperInvariant());
                    continue;
                }
                var category = t.Category?.NameAr ?? "أخرى";
                if (SpendingAccountingRules.IsTransfer(t) && t.TransferFee > 0m)
                    categoryGross["أخرى"] = categoryGross.GetValueOrDefault("أخرى") +
                        SpendingAccountingRules.RoundBase(t.TransferFee * rate);
                else if (SpendingAccountingRules.IsExpense(t))
                    categoryGross[category] = categoryGross.GetValueOrDefault(category) +
                        SpendingAccountingRules.RoundBase((t.Amount + Math.Max(0m, t.TransferFee)) * rate);
                else if (SpendingAccountingRules.IsRefund(t))
                    categoryRefunds[category] = categoryRefunds.GetValueOrDefault(category) +
                        SpendingAccountingRules.RoundBase(t.Amount * rate);
            }
            var topCategories = categoryGross
                .Select(kvp => (Name: kvp.Key, Net: Math.Max(0m, kvp.Value - categoryRefunds.GetValueOrDefault(kvp.Key))))
                .Where(item => item.Net > 0m)
                .OrderByDescending(item => item.Net)
                .Take(5)
                .Select(item => $"{item.Name}: {item.Net:N0} جنيه")
                .ToList();
            var conversionNotice = unconvertedCurrencies.Count == 0 ? "" :
                $"\n- تنبيه: أرقام الدخل والمصروف غير مكتملة؛ معاملات بعملات دون سعر تحويل: {string.Join(", ", unconvertedCurrencies.OrderBy(c => c))}.";

            var budget = await _budgetRepo.GetAsync(b => b.UserId == userId && b.Month == now.Month && b.Year == now.Year);
            var budgetInfo = budget != null
                ? $"الميزانية المحددة لهذا الشهر: {budget.MonthlyBudget:N0} جنيه (المصروف حتى الآن: {totalExpenses:N0} جنيه)"
                : "لم يحدد المستخدم ميزانية شهرية بعد.";

            var metalsDetail = metalAccounts.Any()
                ? string.Join("، ", metalAccounts.Select(m => $"{m.Name} ({m.MetalWeightGrams ?? 0:G29} جم عيار {m.MetalKarat ?? "21"}: {m.Balance:N0} {m.Currency})"))
                : "لا توجد حسابات ذهب أو فضة";

            var assetDetail = physicalAndInvestments.Any()
                ? string.Join("، ", physicalAndInvestments.Select(p => $"{p.Name} ({p.Balance:N0} {p.Currency})"))
                : "لا توجد أصول أو استثمارات أخرى";

            var liquidSummary = string.Join(", ", liquidAccounts.Select(a => $"{a.Name}: {a.Balance:N0} {a.Currency}"));

            return $@"
[سياق البيانات المالية الحالية للمستخدم]:
- تاريخ اليوم: {now:yyyy-MM-dd}
- السيولة النقدية المتاحة للإنفاق (كاش وبنوك ومحافظ): {liquidBalance:N0} جنيه
- أصول الذهب والفضة (مخزن قيمة): {metalsValue:N0} جنيه ({metalsDetail})
- الأصول والاستثمارات (عقارات، سيارات، مشروعات، صناديق): {physicalAndInvestmentValue:N0} جنيه ({assetDetail})
- إجمالي قيمة الأصول مجتمعة: {totalAssetsValue:N0} جنيه
- صافي الثروة الإجمالي (Net Worth): {netWorth:N0} جنيه
- الديون والبطاقات الائتمانية: {debt:N0} جنيه
- دخل هذا الشهر (الاعتيادي): {totalIncome:N0} جنيه
- مصاريف هذا الشهر (الاستهلاكية): {totalExpenses:N0} جنيه
- حالة تحويل العملات: {(unconvertedCurrencies.Count == 0 ? "مكتملة" : "غير مكتملة")}{conversionNotice}
- {budgetInfo}
- أعلى مصاريف هذا الشهر: {(topCategories.Any() ? string.Join(", ", topCategories) : "لا توجد مصاريف كافية")}
- الحسابات المالية السائلة: {(string.IsNullOrEmpty(liquidSummary) ? "لا توجد حسابات مسجلة" : liquidSummary)}";
        }

        private static string GenerateFallbackChatResponse(
            string userText,
            string context,
            string language)
        {
            if (string.Equals(language, "en", StringComparison.OrdinalIgnoreCase))
            {
                if (userText.Contains("spend", StringComparison.OrdinalIgnoreCase) ||
                    userText.Contains("expense", StringComparison.OrdinalIgnoreCase))
                {
                    return "I can't calculate your spending right now. Please try again shortly or open Analytics for the recorded totals.";
                }
                if (userText.Contains("save", StringComparison.OrdinalIgnoreCase) ||
                    userText.Contains("budget", StringComparison.OrdinalIgnoreCase))
                {
                    return "I can't analyze your budget right now. Please try again shortly, or review your budget in the Budgets screen.";
                }
                return "I can't reach the financial assistant right now. Please try again shortly.";
            }

            if (userText.Contains("صرفت كام") || userText.Contains("مصاريف"))
            {
                return "بناءً على مصاريفك المسجلة هذا الشهر، يمكنك متابعة التفاصيل الدقيقة والرسم البياني في شاشة 'التحليلات' للمحفظة.";
            }
            if (userText.Contains("توفير") || userText.Contains("احوش") || userText.Contains("خطة"))
            {
                return "أفضل استراتيجية هي قاعدة 50/30/20: 50% للاحتياجات الأساسية، 30% للرغبات، و 20% للادخار والاستثمار. يمكنك وضع ميزانية شهرية من شاشة الميزانيات لنساعدك على الالتزام بها!";
            }
            return "أنا هنا لمساعدتك في إدارة أموالك، تتبع مصاريفك، وتخطيط ميزانيتك. كيف يمكنني إفادتك اليوم؟";
        }

        private static Category? FindCategoryByTagOrName(
            IReadOnlyCollection<Category> categories, string userId, string text)
        {
            var normalizedText = VoiceExpenseService.NormalizeForMatching(text);

            // 1. Tag matches (user custom tags take priority over system tags; longest tag wins).
            // If multiple distinct categories tie at the best priority & tag length, treat as ambiguous.
            var matchedTags = categories
                .Where(c => !string.IsNullOrWhiteSpace(c.Keywords))
                .SelectMany(c => c.Keywords!
                    .Replace('،', ',')
                    .Replace(';', ',')
                    .Split(',', StringSplitOptions.RemoveEmptyEntries | StringSplitOptions.TrimEntries)
                    .Where(t => t.Length >= 2)
                    .Select(t => (Category: c, IsCustom: c.UserId == userId, Tag: t)))
                .Where(x =>
                    MatchesCategoryName(normalizedText, VoiceExpenseService.NormalizeForMatching(x.Tag)))
                .ToList();
            if (matchedTags.Count > 0)
            {
                var bestIsCustom = matchedTags.Any(x => x.IsCustom);
                var scoped = matchedTags.Where(x => x.IsCustom == bestIsCustom).ToList();
                var maxLen = scoped.Max(x => x.Tag.Length);
                var bestCategoryIds = scoped.Where(x => x.Tag.Length == maxLen)
                    .Select(x => x.Category.Id).Distinct().ToList();
                if (bestCategoryIds.Count == 1)
                    return scoped.First(x => x.Category.Id == bestCategoryIds[0]).Category;
                return null;
            }

            // 2. Explicit user custom category name match (ambiguity-safe).
            var matchedNames = categories
                .Where(c => c.UserId == userId)
                .Select(c => (Category: c, Length: Math.Max(c.NameAr?.Length ?? 0, c.NameEn?.Length ?? 0)))
                .Where(x =>
                    MatchesCategoryName(normalizedText, VoiceExpenseService.NormalizeForMatching(x.Category.NameAr)) ||
                    MatchesCategoryName(normalizedText, VoiceExpenseService.NormalizeForMatching(x.Category.NameEn)))
                .ToList();
            if (matchedNames.Count == 0) return null;
            var bestNameLen = matchedNames.Max(x => x.Length);
            var bestNameCats = matchedNames.Where(x => x.Length == bestNameLen)
                .Select(x => x.Category).DistinctBy(c => c.Id).ToList();
            return bestNameCats.Count == 1 ? bestNameCats[0] : null;
        }

        private static bool MatchesCategoryName(string text, string? name)
        {
            if (string.IsNullOrWhiteSpace(name)) return false;
            var trimmed = name.Trim();
            if (trimmed.Length < 2) return false;
            return System.Text.RegularExpressions.Regex.IsMatch(
                text,
                $@"(?:^|[\s\p{{P}}]){System.Text.RegularExpressions.Regex.Escape(trimmed)}(?=$|[\s\p{{P}}])",
                System.Text.RegularExpressions.RegexOptions.IgnoreCase);
        }
    }
}
