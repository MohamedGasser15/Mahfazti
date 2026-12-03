using System;
using System.Linq;
using System.Threading.Tasks;
using Mahfazti.Core.DTOs.CreditCards;
using Mahfazti.Core.DTOs.Wallet;
using Mahfazti.Core.Entities;
using Mahfazti.Core.Interfaces;
using Mahfazti.Core.Services;
using Mahfazti.Infrastructure.Data;
using Mahfazti.Infrastructure.Persistence.Repository;
using Microsoft.Data.Sqlite;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using Moq;
using Xunit;

namespace Mahfazti.UnitTests.Services
{
    public class CreditCardFeatureTests
    {
        private static async Task<(
            SqliteConnection Conn,
            ApplicationDbContext Db,
            CreditCardService CcService,
            WalletService WalletService,
            AccountService AccountService,
            Account Card,
            Account Cash,
            string UserId)> CreateSqliteTestHarnessAsync()
        {
            var conn = new SqliteConnection("DataSource=:memory:");
            await conn.OpenAsync();

            var options = new DbContextOptionsBuilder<ApplicationDbContext>()
                .UseSqlite(conn)
                .Options;

            var db = new ApplicationDbContext(options);
            await db.Database.EnsureCreatedAsync();

            const string userId = "1";
            db.Users.Add(new ApplicationUser
            {
                Id = 1,
                UserName = "cc-user",
                Email = "cc@test.local"
            });

            var card = new Account
            {
                UserId = userId,
                Name = "CIB Platinum",
                Type = "credit_card",
                Currency = "EGP",
                CreditLimit = 50000m,
                Balance = 5000m, // 50,000 limit - 45,000 available
                InitialBalance = 5000m,
                BillingDay = 20,
                DueDay = 15,
                CreditBalanceConfirmed = true
            };
            var cash = new Account
            {
                UserId = userId,
                Name = "Cash Wallet",
                Type = "cash",
                Currency = "EGP",
                Balance = 20000m,
                InitialBalance = 20000m,
                IsMain = true
            };
            db.Accounts.AddRange(card, cash);
            await db.SaveChangesAsync();

            var accountRepo = new Repository<Account>(db, Mock.Of<ILogger<Repository<Account>>>());
            var txRepo = new Repository<WalletTransaction>(db, Mock.Of<ILogger<Repository<WalletTransaction>>>());
            var catRepo = new Repository<Category>(db, Mock.Of<ILogger<Repository<Category>>>());
            var instRepo = new Repository<FinancialInstitution>(db, Mock.Of<ILogger<Repository<FinancialInstitution>>>());
            var stmtRepo = new Repository<CreditCardStatement>(db, Mock.Of<ILogger<Repository<CreditCardStatement>>>());
            var planRepo = new Repository<CreditCardInstallmentPlan>(db, Mock.Of<ILogger<Repository<CreditCardInstallmentPlan>>>());
            var itemRepo = new Repository<CreditCardInstallmentItem>(db, Mock.Of<ILogger<Repository<CreditCardInstallmentItem>>>());

            var metalsMock = new Mock<IPreciousMetalsService>();
            metalsMock.Setup(m => m.GetExchangeRateAsync("USD", "EGP")).ReturnsAsync(50m);
            metalsMock.Setup(m => m.GetExchangeRateAsync("EGP", "USD")).ReturnsAsync(0.02m);

            var reconciler = new CreditCardInstallmentReconciler(
                accountRepo, txRepo, stmtRepo, planRepo, itemRepo);

            var walletService = new WalletService(
                txRepo,
                catRepo,
                accountRepo,
                Mock.Of<ILogger<WalletService>>(),
                metalsService: metalsMock.Object,
                ccReconciler: reconciler);

            var accountService = new AccountService(
                accountRepo,
                instRepo,
                Mock.Of<ILogger<AccountService>>());

            var ccService = new CreditCardService(
                accountRepo,
                txRepo,
                stmtRepo,
                planRepo,
                itemRepo,
                walletService,
                Mock.Of<ILogger<CreditCardService>>(),
                metalsMock.Object,
                reconciler);

            return (conn, db, ccService, walletService, accountService, card, cash, userId);
        }

        [Fact]
        public async Task FullCreditCardLifecycle_Purchases_BothInstallmentModes_Statement_Pay_Edit_Delete_WorksAccurately()
        {
            var (conn, db, cc, wallet, accounts, card, cash, userId) = await CreateSqliteTestHarnessAsync();
            await using var _ = conn;
            await using var __ = db;

            // 1. Purchase 1,500 => Debt = 6,500, Spent = 1,500, All Accounts = 20,000, NetWorth = 13,500
            await wallet.AddTransactionAsync(userId, new AddTransactionDto
            {
                AccountId = card.Id,
                Title = "Supermarket",
                Amount = 1500m,
                Type = "Expense",
                Currency = "EGP",
                TransactionDate = DateTime.UtcNow
            });

            var bal1 = await wallet.GetBalanceAsync(userId);
            var nw1 = await accounts.GetTotalWealthSummaryAsync(userId);
            Assert.Equal(20000m, bal1.TotalBalance);
            Assert.Equal(1500m, bal1.TotalWithdrawals);
            Assert.Equal(6500m, nw1.TotalDebtsAndCredit);
            Assert.Equal(13500m, nw1.NetWorth);

            // 2a. Installment Mode: already_included (2,000 over 4 months) => Debt stays 6,500, Spent stays 1,500
            var includedPlan = await cc.TrackInstallmentAsync(userId, card.Id, new TrackInstallmentDto
            {
                Title = "Phone Split",
                TotalAmount = 2000m,
                InstallmentCount = 4,
                StartDate = DateTime.UtcNow.AddDays(5),
                Mode = "already_included"
            });
            Assert.Null(includedPlan.LinkedPurchaseTransactionId);
            Assert.Equal(4, includedPlan.Items.Count);
            Assert.Equal(500m, includedPlan.MonthlyAmount);
            Assert.Equal(6500m, (await accounts.GetTotalWealthSummaryAsync(userId)).TotalDebtsAndCredit);
            Assert.Equal(1500m, (await wallet.GetBalanceAsync(userId)).TotalWithdrawals);

            // 2b. Installment Mode: add_purchase (3,000 over 3 months) => Debt = 9,500, Spent = 4,500 (once!)
            var purchasePlan = await cc.TrackInstallmentAsync(userId, card.Id, new TrackInstallmentDto
            {
                Title = "Laptop",
                TotalAmount = 3000m,
                InstallmentCount = 3,
                PurchaseDate = DateTime.UtcNow,
                StartDate = DateTime.UtcNow.AddDays(20),
                Mode = "add_purchase"
            });
            Assert.NotNull(purchasePlan.LinkedPurchaseTransactionId);
            Assert.Equal(9500m, (await accounts.GetTotalWealthSummaryAsync(userId)).TotalDebtsAndCredit);
            Assert.Equal(4500m, (await wallet.GetBalanceAsync(userId)).TotalWithdrawals);

            // 3. Repayment 1,000 BEFORE Add bill amount => Cash 19,000, Debt 8,500, Spent still 4,500
            await cc.PayCardAsync(userId, card.Id, new PayCreditCardDto
            {
                FromAccountId = cash.Id,
                AmountInCardCurrency = 1000m,
                TransactionDate = DateTime.UtcNow
            });
            Assert.Equal(19000m, (await wallet.GetBalanceAsync(userId)).TotalBalance);
            Assert.Equal(8500m, (await accounts.GetTotalWealthSummaryAsync(userId)).TotalDebtsAndCredit);
            Assert.Equal(4500m, (await wallet.GetBalanceAsync(userId)).TotalWithdrawals);

            // 4. Add bill amount 2,000 => Does NOT increase debt (8,500), and picks up prior 1,000 repayment!
            var stmt = await cc.AddStatementBillAsync(userId, card.Id, new AddCreditCardStatementDto
            {
                CycleStartDate = DateTime.UtcNow.AddDays(-30),
                ClosingDate = DateTime.UtcNow.AddDays(-2),
                DueDate = DateTime.UtcNow.AddDays(15),
                StatementAmount = 2000m
            });
            Assert.Equal(2000m, stmt.StatementAmount);
            Assert.Equal(1000m, stmt.PaidAmount);
            Assert.Equal(1000m, stmt.RemainingAmount);
            Assert.Equal("partially_paid", stmt.Status);
            Assert.Equal(8500m, (await accounts.GetTotalWealthSummaryAsync(userId)).TotalDebtsAndCredit);

            // 5. Pay remaining 1,000 on statement => Paid in full! Cash 18,000, Debt 7,500, NetWorth 10,500
            await cc.PayCardAsync(userId, card.Id, new PayCreditCardDto
            {
                FromAccountId = cash.Id,
                AmountInCardCurrency = 1000m,
                StatementId = stmt.Id,
                TransactionDate = DateTime.UtcNow
            });
            var details = await cc.GetCreditCardDetailsAsync(userId, card.Id);
            Assert.NotNull(details.CurrentStatement);
            Assert.Equal("paid_in_full", details.CurrentStatement!.Status);
            Assert.Equal(0m, details.CurrentStatement.RemainingAmount);
            Assert.Equal(7500m, details.TotalYouOwe);
            Assert.Equal(42500m, details.AvailableCredit);
            Assert.True(details.DueFromInstallments > 0m);
            Assert.True(details.FutureInstallmentsTotal > 0m);

            // 6. Edit add_purchase installment from 3,000 to 2,400 => Debt drops by 600 to 6,900, Spent drops to 3,900
            var editedPlan = await cc.UpdateInstallmentAsync(userId, card.Id, purchasePlan.Id, new UpdateInstallmentDto
            {
                Title = "Laptop Adjusted",
                TotalAmount = 2400m,
                InstallmentCount = 3,
                StartDate = purchasePlan.StartDate
            });
            Assert.Equal(2400m, editedPlan.TotalAmount);
            Assert.Equal(6900m, (await accounts.GetTotalWealthSummaryAsync(userId)).TotalDebtsAndCredit);
            Assert.Equal(3900m, (await wallet.GetBalanceAsync(userId)).TotalWithdrawals);

            // 7. Delete add_purchase installment => Reverts 2,400 purchase => Debt 4,500, Spent 1,500
            Assert.True(await cc.DeleteInstallmentAsync(userId, card.Id, purchasePlan.Id));
            Assert.Equal(4500m, (await accounts.GetTotalWealthSummaryAsync(userId)).TotalDebtsAndCredit);
            Assert.Equal(1500m, (await wallet.GetBalanceAsync(userId)).TotalWithdrawals);
        }

        [Fact]
        public async Task CrossCurrencyRepayment_UpdateAvailableCredit_And_BackdatedPurchase_WorkCorrectly()
        {
            var (conn, db, cc, wallet, accounts, card, cash, userId) = await CreateSqliteTestHarnessAsync();
            await using var _ = conn;
            await using var __ = db;

            // Create USD Credit Card with 1,000 limit and 200 USD debt
            var usdCard = new Account
            {
                UserId = userId,
                Name = "USD Travel Card",
                Type = "credit_card",
                Currency = "USD",
                CreditLimit = 1000m,
                Balance = 200m,
                InitialBalance = 200m,
                CreditBalanceConfirmed = false // legacy unconfirmed card!
            };
            db.Accounts.Add(usdCard);
            await db.SaveChangesAsync();

            // 1. Cross-currency repayment: pay 100 USD from EGP Cash (20,000 EGP) at rate 50.0 => deducts 5,000 EGP, reduces USD debt to 100 USD
            var payResult = await cc.PayCardAsync(userId, usdCard.Id, new PayCreditCardDto
            {
                FromAccountId = cash.Id,
                AmountInCardCurrency = 100m,
                ExchangeRate = 50m,
                TransactionDate = DateTime.UtcNow
            });
            Assert.Equal(5000m, payResult.SourceAmountDeducted);
            Assert.Equal(100m, payResult.RemainingCardDebt);
            Assert.Equal(15000m, (await wallet.GetBalanceAsync(userId)).TotalBalance);

            // Delete that cross-currency repayment => reverses 5,000 EGP back to Cash AND 100 USD back to card!
            Assert.True(await wallet.DeleteTransactionAsync(payResult.TransactionId, userId));
            Assert.Equal(20000m, (await wallet.GetBalanceAsync(userId)).TotalBalance);
            Assert.Equal(200m, (await cc.GetCreditCardDetailsAsync(userId, usdCard.Id)).TotalYouOwe);

            // 2. UpdateAvailableCreditAsync on legacy card: set available to 750 USD => debt 250 USD, confirms card, does NOT add to Spent!
            var adjDetails = await cc.UpdateAvailableCreditAsync(userId, usdCard.Id, new UpdateAvailableCreditDto
            {
                NewAvailableCredit = 750m,
                Note = "Legacy balance confirmed"
            });
            Assert.True(adjDetails.CreditBalanceConfirmed);
            Assert.Equal(250m, adjDetails.TotalYouOwe);
            Assert.Equal(750m, adjDetails.AvailableCredit);
            Assert.Equal(0m, (await wallet.GetBalanceAsync(userId)).TotalWithdrawals); // Adjustment does not pollute Spent!

            // 3. Backdated purchase (1 month ago) on EGP card updates debt & shows in upcoming/history
            await wallet.AddTransactionAsync(userId, new AddTransactionDto
            {
                AccountId = card.Id,
                Title = "Old Flight Ticket",
                Amount = 1200m,
                Type = "Expense",
                Currency = "EGP",
                TransactionDate = DateTime.UtcNow.AddMonths(-1)
            });
            Assert.Equal(6200m, (await cc.GetCreditCardDetailsAsync(userId, card.Id)).TotalYouOwe);
        }

        [Fact]
        public async Task PayCard_RejectsNonLiquidAccountsAndInvalidStatementId_AndPreservesExactCrossCurrencyRounding()
        {
            var (conn, db, cc, wallet, _, card, cash, userId) = await CreateSqliteTestHarnessAsync();
            await using var _ = conn;
            await using var __ = db;

            var gold = new Account { UserId = userId, Name = "Gold", Type = "gold", Currency = "EGP", Balance = 50000m };
            var otherCard = new Account { UserId = userId, Name = "Other CC", Type = "credit_card", Currency = "EGP", CreditLimit = 10000m, Balance = 0m };
            var usdCard = new Account { UserId = userId, Name = "USD Card", Type = "credit_card", Currency = "USD", CreditLimit = 1000m, Balance = 500m };
            var egpWallet = new Account { UserId = userId, Name = "Bank", Type = "bank", Currency = "EGP", Balance = 30000m };
            db.Accounts.AddRange(gold, otherCard, usdCard, egpWallet);
            await db.SaveChangesAsync();

            // Non-liquid & credit card sources rejected
            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                cc.PayCardAsync(userId, card.Id, new PayCreditCardDto { FromAccountId = gold.Id, AmountInCardCurrency = 500m }));
            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                cc.PayCardAsync(userId, card.Id, new PayCreditCardDto { FromAccountId = otherCard.Id, AmountInCardCurrency = 500m }));

            // Invalid StatementId rejected
            await Assert.ThrowsAsync<KeyNotFoundException>(() =>
                cc.PayCardAsync(userId, card.Id, new PayCreditCardDto { FromAccountId = cash.Id, AmountInCardCurrency = 500m, StatementId = 9999 }));

            // Cross-currency rounding exactness: 100.01 USD * 49.3333 = 4933.82 EGP
            var res = await cc.PayCardAsync(userId, usdCard.Id, new PayCreditCardDto
            {
                FromAccountId = egpWallet.Id,
                AmountInCardCurrency = 100.01m,
                ExchangeRate = 49.3333m
            });
            Assert.Equal(4933.82m, res.SourceAmountDeducted);
            Assert.Equal(100.01m, res.CardDebtReduced);
            Assert.Equal(399.99m, res.RemainingCardDebt);

            // Reversing/deleting repayment restores exact 4933.82 EGP and exact 100.01 USD (zero 0.01 drift)
            Assert.True(await wallet.DeleteTransactionAsync(res.TransactionId, userId));
            Assert.Equal(30000m, (await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == egpWallet.Id)).Balance);
            Assert.Equal(500m, (await db.Accounts.AsNoTracking().SingleAsync(a => a.Id == usdCard.Id)).Balance);
        }

        [Fact]
        public async Task Installments_PartialPayment_DueDateNotAutoPaid_Reversal_And_InterestRule_WorkCorrectly()
        {
            var (conn, db, cc, wallet, accounts, card, cash, userId) = await CreateSqliteTestHarnessAsync();
            await using var _ = conn;
            await using var __ = db;

            // 1. already_included cap across multiple plans: card has 5,000 debt
            await cc.TrackInstallmentAsync(userId, card.Id, new TrackInstallmentDto
            {
                Title = "Plan A",
                TotalAmount = 3000m,
                InstallmentCount = 3,
                StartDate = DateTime.UtcNow.AddDays(-2), // 1st installment already past due!
                Mode = "already_included"
            });

            // Exceeding remaining cap (3,000 + 2,500 = 5,500 > 5,000) is rejected
            await Assert.ThrowsAsync<InvalidOperationException>(() =>
                cc.TrackInstallmentAsync(userId, card.Id, new TrackInstallmentDto
                {
                    Title = "Plan B Too Big",
                    TotalAmount = 2500m,
                    InstallmentCount = 2,
                    StartDate = DateTime.UtcNow.AddDays(10),
                    Mode = "already_included"
                }));

            // Passing due date alone does NOT mark 1st installment paid
            var d0 = await cc.GetCreditCardDetailsAsync(userId, card.Id);
            Assert.Equal("upcoming", d0.InstallmentPlans[0].Items[0].Status);
            Assert.Null(d0.InstallmentPlans[0].Items[0].PaidDate);

            // 2. Partial payment of 400 on 1,000 installment => stays upcoming with 400 paid, 600 remaining
            var instItem1 = d0.InstallmentPlans[0].Items[0];
            await cc.PayCardAsync(userId, card.Id, new PayCreditCardDto
            {
                FromAccountId = cash.Id,
                AmountInCardCurrency = 400m,
                InstallmentItemId = instItem1.Id
            });
            var d1 = await cc.GetCreditCardDetailsAsync(userId, card.Id);
            Assert.Equal("upcoming", d1.InstallmentPlans[0].Items[0].Status);
            Assert.Equal(400m, d1.InstallmentPlans[0].Items[0].PaidAmount);
            Assert.Equal(600m, d1.InstallmentPlans[0].Items[0].RemainingAmount);
            Assert.Equal(4600m, d1.TotalYouOwe);

            // 3. Complete remaining 600 => flips to paid with PaidDate, removed from Upcoming, debt reduced once total (1,000)
            var pay2 = await cc.PayCardAsync(userId, card.Id, new PayCreditCardDto
            {
                FromAccountId = cash.Id,
                AmountInCardCurrency = 600m,
                InstallmentItemId = instItem1.Id
            });
            var d2 = await cc.GetCreditCardDetailsAsync(userId, card.Id);
            Assert.Equal("paid", d2.InstallmentPlans[0].Items[0].Status);
            Assert.NotNull(d2.InstallmentPlans[0].Items[0].PaidDate);
            Assert.Equal(4000m, d2.TotalYouOwe);
            Assert.Equal(2, d2.InstallmentPlans[0].RemainingCount);

            // Delete second repayment => item #1 reverts to upcoming & PaidDate = null!
            Assert.True(await wallet.DeleteTransactionAsync(pay2.TransactionId, userId));
            var d3 = await cc.GetCreditCardDetailsAsync(userId, card.Id);
            Assert.Equal("upcoming", d3.InstallmentPlans[0].Items[0].Status);
            Assert.Null(d3.InstallmentPlans[0].Items[0].PaidDate);
            Assert.Equal(400m, d3.InstallmentPlans[0].Items[0].PaidAmount);
            Assert.Equal(4600m, d3.TotalYouOwe);

            // 4. add_purchase with InterestAmount: Total 3,000 + Interest 300 = 3,300 enters debt & spent once!
            var purchaseWithInterest = await cc.TrackInstallmentAsync(userId, card.Id, new TrackInstallmentDto
            {
                Title = "TV with interest",
                TotalAmount = 3000m,
                InterestAmount = 300m,
                InstallmentCount = 3,
                StartDate = DateTime.UtcNow.AddDays(15),
                Mode = "add_purchase"
            });
            Assert.Equal(1100m, purchaseWithInterest.MonthlyAmount);
            Assert.Equal(7900m, (await cc.GetCreditCardDetailsAsync(userId, card.Id)).TotalYouOwe); // 4,600 + 3,300
            Assert.Equal(3300m, (await wallet.GetBalanceAsync(userId)).TotalWithdrawals);
        }
    }
}
