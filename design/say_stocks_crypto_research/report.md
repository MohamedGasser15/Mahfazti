# استكشاف تجربة Stocks & Crypto في تطبيق SAY (iOS)

تاريخ الاستكشاف: **30 نوفمبر 2026** — عبر **iPhone Mirroring** على النسخة المجانية من تطبيق **SAY** بحسابات تجريبية فقط، ودون أي تعديل على شيفرة **Mahfazti**.

> **تمييز منهجي:** يلتزم هذا التقرير بالفصل الصريح بين **ما شوهد فعليًا** على الشاشة، و**الاستنتاج** المبني على السلوك المرصود، و**الاقتراح لمحفظتي**.

---

## 1. مسار الإضافة والبحث عن الأصول (`Add account` ← `Stocks or crypto`)

### ما شوهد فعليًا
1. **الدخول إلى الإضافة:** من شاشة `Wallet` الرئيسية ([00_home.png](screenshots/00_home.png)) ← الضغط على `See all >` ينقل إلى تبويب `Wealth` ([01_wealth_stocks_section.png](screenshots/01_wealth_stocks_section.png))، ومن زر `+` أعلى اليمين تفتح شاشة `What are you adding?` ([01_add_account_menu.png](screenshots/01_add_account_menu.png)).
2. **اختيار الفئة:** تحت قسم `THINGS YOU OWN` نضغط `Property or investment` فتظهر شاشة `What is it?` ([02_property_or_investment_types.png](screenshots/02_property_or_investment_types.png)) بشريط تقدم من 4 أجزاء، وأول بطاقة فيها هي `Stocks or crypto` بوصف: *"CIB, Fawry, Apple, Bitcoin. Prices update by themselves with Pro."*
3. **شاشة البحث الأولية (`POPULAR`):** عند الضغط على `Stocks or crypto` تفتح شاشة `What is it?` ([03_asset_search_empty.png](screenshots/03_asset_search_empty.png)) بحقل `Search by name or symbol` مفعّل تلقائيًا، وتحته قائمة `POPULAR` تضم:
   - أسهم مصرية (`EGX · EGP`): `CIB (COMI)` `125.12`، `Fawry (FWRY)` `17.25`، `Telecom Egypt (ETEL)` `137`، `EFG Holding (HRHO)` `26.82`، `T M G Holding (TMGH)` `81`.
   - أسهم أمريكية (`US · USD`): `Apple (AAPL)` `354.10`، `Tesla (TSLA)` `410.43`، `NVIDIA (NVDA)` `150.75`.
4. **البحث عن ETF (`VOO`):** عند كتابة `VOO` ([04_search_etf.png](screenshots/04_search_etf.png)) تظهر النتائج مجمّعة تحت عنوان `US`: `VOO` (`673.28`)، `VOOY` (بلا سعر معروض)، `VOOG` (`76.01`)، `VOOV` (`224.94`)، `VOOB` (بلا سعر)، مع تذييل قابل للنقر: `Powered by EODHD APIs`.
5. **البحث عن Crypto (`Bitcoin` و`BTC`):**
   - كتابة `Bitcoin` ([05_search_crypto.png](screenshots/05_search_crypto.png) و[05b_search_crypto_scroll.png](screenshots/05b_search_crypto_scroll.png)) تُظهر صناديق `US` أولًا (`BITB`, `FBTC`, `IBIT`) ثم قسم `CRYPTO` في الأسفل (`Bitcoin` · `BTC · Crypto · USD` · `58,588.25`).
   - كتابة `BTC` ([27_crypto_btc_search.png](screenshots/27_crypto_btc_search.png)) تُظهر `FBTC` تحت `US`، ثم تحت `CRYPTO`: `Bitcoin` (`58,249.48`)، `Coinbase Wrapped BTC` (بلا سعر)، `NanoMeter Bitcoin` (بلا سعر)، `Wrapped Bitcoin` (`61,733.48`)، مع نفس تذييل `Powered by EODHD APIs`.
6. **البحث عن سهم مصري (`Fawry`):** ([06_search_egx_fawry.png](screenshots/06_search_egx_fawry.png)) يظهر تحت `EGYPT`: `Fawry` (`FWRY · EGX · EGP`) بسعر `17.25`.

---

## 2. إنشاء الأصول وتجربة طرق الإدخال والتاريخ وحساب الدفع

### أ) سهم مصري (`Fawry` · `EGX` · `EGP`) بطريقة الكمية وسعر الشراء + تاريخ قديم
1. عند اختيار `Fawry` ([07_egx_fawry_form.png](screenshots/07_egx_fawry_form.png)) تظهر بطاقة الأصل في الأعلى: `FWRY · EGX · EGP 17.25 last close` (تسمية `last close` صريحة لأن البورصة المصرية مغلقة)، وتحتها مبدّل من زرين:
   - `What it's worth` (الوضع الافتراضي عند الفتح)
   - `Shares and buy price`
2. بالتبديل إلى `Shares and buy price` ([08_egx_fawry_shares_mode.png](screenshots/08_egx_fawry_shares_mode.png)):
   - `How many?`: `100 shares`
   - `Average buy price per share`: `EGP 15` ← يظهر أسفلها فورًا `= EGP 1,500 paid` ([10_egx_fawry_held_at_paid_from.png](screenshots/10_egx_fawry_held_at_paid_from.png)).
   - `When`: الضغط على التاريخ يفتح تقويم iOS منبثقًا ([09_egx_fawry_date_picker.png](screenshots/09_egx_fawry_date_picker.png))؛ تم اختيار تاريخ قديم **`15 Nov 2026`**. لم يقم التطبيق بتعبئة سعر اليوم تلقائيًا في حقل الشراء.
3. **`Held at` (اختيار المحفظة/الوسيط):** يظهر افتراضيًا `Thndr`. عند فتحه ([11_held_at_picker.png](screenshots/11_held_at_picker.png)) يعرض المحافظ الحالية وخيار `+ New portfolio`. عند الضغط على `+ New portfolio` ([11b_new_portfolio_brokers.png](screenshots/11b_new_portfolio_brokers.png) و[30_crypto_brokers_list.png](screenshots/30_crypto_brokers_list.png)) تظهر شبكة 3 أعمدة مقسمة إلى:
   - `EGYPT`: `Thndr`, `EFG Hermes...`, `Azimut`, `Beltone`, `HC Securities`, `Naeem`, `Prime`, `Mubasher`, `Telda`, `Arqaam`
   - `US & GLOBAL`: `nsave`, `Interactive B...`, `eToro`, `Sarwa`, `Revolut`, `Trading 212`, `Webull`, `Robinhood`, `Stake`, `Freetrade`
   - `CRYPTO`: `Binance`, `Bybit`, `OKX`, `Coinbase`, `Kraken`, `KuCoin`, `Rain`, `BitOasis`, `Other`
   - مع وصف أعلى الشاشة: *"Your broker or app. Each one is its own portfolio, with its own cash."*
4. **`Paid from` (حساب الدفع):** عند فتحه ([12_paid_from_picker.png](screenshots/12_paid_from_picker.png)) يعرض:
   - في بطاقة مستقلة بالأعلى: `Thndr cash` (`EGP 0 available`)
   - في البطاقة التالية: `Main Account` (مختار افتراضيًا)، `Test Cash`، `Test VF Cash`، `Test Credit`
   - بالأسفل: `None`
   - تم اختيار **`Test Cash`** والضغط على `Add it`.
5. **شاشة التأكيد والترقية بعد الإضافة:** ([13_after_add_fawry.png](screenshots/13_after_add_fawry.png)) ظهرت شيت `Added 100 Fawry to Thndr` تعرض رسمًا بيانيًا لـ 3 أشهر (`1 Sep 2026` ← `30 Nov 2026`) بقيمة `EGP 1,800` وتنبيهًا: *"Without Pro this price stays where it is. With Pro, Fawry and your worth update every day."* مع زر `Keep it live` و`Not now`.
6. **تغيّر الأرقام بعد الإنشاء:**
   - رصيد `Test Cash` انخفض من `493,000` إلى **`491,500 EGP`** (`-1,500`).
   - عند إغلاق شاشة التأكيد فتحت تفاصيل محفظة `Thndr` ([14_wealth_after_fawry.png](screenshots/14_wealth_after_fawry.png)) بقيمة `Worth now = EGP 11,500` (`CIB 10,000 + Fawry 1,500`) و`Put in = EGP 11,500` و`Cash = EGP 0`، وظهر الرسم البياني يبدأ من `15 Nov 2026` إلى `Today`.

### ب) سهم أمريكي (`Apple` · `AAPL` · `US` · `USD`) بطريقة `What it's worth`
1. عند اختيار `Apple` ([24b_us_apple_form.png](screenshots/24b_us_apple_form.png)) ظهر السعر بوسم `now` (`AAPL · US · USD 355.41 now`) لأن السوق الأمريكي كان مفتوحًا وقت التجربة، وتغيّرت عملة حقل القيمة إلى `USD`.
2. في وضع `What it's worth` ([25_us_apple_worth_mode.png](screenshots/25_us_apple_worth_mode.png)):
   - أُدخل `What is it worth now? = USD 1000` و`Up or down? = ▲ Up 100`.
   - قدّر التطبيق تلقائيًا بطاقة: **`3 shares · average USD 300`** مع زر `Edit` وتوضيح: *"Worked out at today's price, USD 355.41. Tap to change."*
   - افتراضي `Paid from` أصبح **`None`** تلقائيًا (عدم وجود حساب نقدي بعملة `USD`).
   - أُنشئت محفظة جديدة **`Interactive Brokers`** ([25b_create_ibkr_portfolio.png](screenshots/25b_create_ibkr_portfolio.png)) وأُضيف السهم ([26_after_add_apple.png](screenshots/26_after_add_apple.png)): ظهرت المحفظة بعملة `USD` (`Worth now = USD 1,000`، `+USD 100 +11.1%`، `Put in = USD 900`، `Cash = USD 0`، `Apple: 3 shares · 333.33`) دون رسم بياني لأن لها نقطة زمنية واحدة فقط (`Today`).

### ج) عملة رقمية (`Bitcoin` · `BTC` · `Crypto` · `USD`)
1. النسخة المجانية أتاحت إضافة العملة الرقمية وإنشاء محفظة `Binance` دون حجب.
2. عند اختيار `Bitcoin` ([28_crypto_btc_form.png](screenshots/28_crypto_btc_form.png)):
   - حالة السعر: `BTC · Crypto · USD 58,195.71 now`.
   - اسم المبدّل الثاني تغيّر من `Shares and buy price` إلى **`Amount and buy price`**.
   - الحقول ([29_crypto_amount_mode.png](screenshots/29_crypto_amount_mode.png)): `How many?` بلاحقة **`BTC`** (تم إدخال كسر عشري `0.05`)، و`Average buy price per BTC` (`USD 50,000` ← إجمالي `2,500 USD`).
3. بعد اختيار محفظة **`Binance`** من قسم `CRYPTO` وإضافة الأصل ([31_after_add_bitcoin.png](screenshots/31_after_add_bitcoin.png)): ظهرت المحفظة بـ `Worth now = USD 2,500`, `Put in = USD 2,500`, `Cash = USD 0`, `Bitcoin: 0.05 BTC · 50,000`.

---

## 3. كارت Home، شاشة التفاصيل، والرسم البياني

- **أين تظهر المحافظ:**
  - **تصحيح من المستخدم بعد الاستكشاف:** محافظ مثل `Thndr` تظهر كبطاقات في كاروسيل `Accounts` على شاشة `Wallet` الرئيسية. الكارت لا يختار `Hero` مخصصًا؛ الضغط عليه يفتح شيت التفاصيل مباشرةً مثل كارت الذهب. لقطة [35_home_accounts_carousel.png](screenshots/35_home_accounts_carousel.png) تُظهر أول بطاقتين فقط من الكاروسيل، ولذلك لا تثبت غياب المحافظ التي تأتي بعدهما ولا توثّق تفاعل كارت `Thndr` نفسه. قيمة المحافظ لا تدخل في `Balance` القابل للصرف (`EGP 491,666.67`). يلزم تصوير كارت `Thndr` نفسه عند التمرير لتوثيق شكله وتفاعله.
  - تظهر في القائمة المنسدلة بالـHero تحت `All Accounts` ← `Invested` ([36_home_hero_dropdown.png](screenshots/36_home_hero_dropdown.png) و[36b_home_invested_submenu.png](screenshots/36b_home_invested_submenu.png))؛ والضغط على أي محفظة منها (`Binance` مثلًا) يفتح شيت تفاصيل المحفظة مباشرة ([36c_home_hero_binance_selected.png](screenshots/36c_home_hero_binance_selected.png)).
  - وتظهر مجمّعة في تبويب `Wealth` تحت قسم `STOCKS & CRYPTO` ([34b_wealth_stocks_list.png](screenshots/34b_wealth_stocks_list.png)):
    - الإجمالي المحول للعملة الأساسية: `EGP 204,627.46  ▲ +2.9%`
    - `Binance (1 holding)`: `USD 2,500`
    - `Interactive Brokers (▲ +USD 100)`: `USD 1,000`
    - `Thndr (▲ +EGP 225)`: `EGP 13,225`
- **ترتيب شيت المحفظة (`Thndr` / `IBKR` / `Binance`):**
  1. بطاقة الملخص: `Worth now`، الربح/الخسارة، شارة `● Not live · Go live`، الرسم البياني (يظهر عند وجود أكثر من نقطة تاريخية)، ومربعا `Put in` و`Took out`.
  2. سطر `Cash` المستقل أسفل البطاقة مباشرة.
  3. قائمة المراكز (`Holdings`) بالكمية وسعر الوحدة والقيمة ونسبة التغير.
  4. بطاقة ترقية `Prices that update themselves` (`Get Pro`).
  5. قسم `Manage`: `Buy`، `Top up`، `Withdraw`، `Delete`.
  6. قسم `Details`: `Name`، `Note`، `Type (Stock portfolio)`، `Currency`.

---

## 4. تجربة `Top up` و`Withdraw` و`Buy more` و`Sell` و`Update price` و`Delete`

1. **`Top up` (`2,000 EGP` من `Test Cash` إلى `Thndr`):**
   - يفتح شيت `New Transaction` (تحويل قياسي) ([16_top_up_sheet.png](screenshots/16_top_up_sheet.png) و[16b_top_up_from_picker.png](screenshots/16b_top_up_from_picker.png)) مع ملاحظة: *"Transfers only move money between your accounts — they won't affect your monthly spending or income."*
   - بعد الحفظ: انخفض `Test Cash` (`491,500 ← 489,500`) و`SPENDABLE` (`494,666.67 ← 491,166.67`)، وبقي `Net worth` ثابتًا.
   - **ملاحظة UI مرصودة:** شيت `Thndr` المفتوح لم يحدّث سطر `Cash` لحظيًا بعد إغلاق التحويل ([17_thndr_after_top_up.png](screenshots/17_thndr_after_top_up.png))، بل ظهر `Cash = EGP 2,000` و`Worth now = EGP 13,500` بعد إغلاق الشيت وإعادة فتحه ([17c_thndr_reopened_cash.png](screenshots/17c_thndr_reopened_cash.png)).
2. **شاشة تفاصيل المركز (`Fawry` و`Bitcoin`):**
   - الضغط على أي مركز يفتح شاشة فرعية داخل الشيت ([18_fawry_holding_details.png](screenshots/18_fawry_holding_details.png) و[32_bitcoin_holding_details.png](screenshots/32_bitcoin_holding_details.png)) تعرض: `Worth now`، `Holding`، `Average cost`، سطر السعر وتاريخه، وتنبيه التقادم الزمني (`Your price is 15 days old. Update it`)، ثم `Manage` (`Buy more`، `Sell`، `Update price`)، ثم `History`.
3. **`Update price`:** يفتح شاشة بسيطة بحقل `Price per share today` وزر `Save` ([19_update_price_sheet.png](screenshots/19_update_price_sheet.png)). عند تجربة الحفظ ظهر تنبيه خطأ: `Error: Couldn't save the price. Try again.` ([19b_fawry_after_price_update.png](screenshots/19b_fawry_after_price_update.png)).
4. **`Buy more`:** يفتح نفس نموذج الإضافة مع تثبيت الأصل والمحفظة ([20_fawry_buy_more.png](screenshots/20_fawry_buy_more.png)).
5. **`Sell` (بيع جزئي لـ `20 shares` من `Fawry` بسعر `17.25`):**
   - شاشة البيع ([21_fawry_sell_sheet.png](screenshots/21_fawry_sell_sheet.png) و[21c_fawry_sell_destination.png](screenshots/21c_fawry_sell_destination.png)) تعبّئ `Price you got per share` تلقائيًا بـ `17.25 last close` وتعرض `You hold 100 shares.`، وتحسب `= EGP 345 at EGP 17.25 each`، وتضبط `Money goes to` افتراضيًا على **`Thndr cash`**.
   - بعد `Record sale` ([22_fawry_after_partial_sell.png](screenshots/22_fawry_after_partial_sell.png) و[22b_thndr_after_partial_sell.png](screenshots/22b_thndr_after_partial_sell.png)):
     - انخفضت حيازة `Fawry` إلى `80 shares` (`EGP 1,380`)، وبقي `Average cost = EGP 15`، وارتفع سعر المركز إلى `17.25` بربح `+EGP 180 (+15.0%)`.
     - ارتفع `Thndr Cash` من `2,000` إلى **`2,345 EGP`** (`+345`).
     - ارتفع إجمالي `Thndr` إلى **`EGP 13,725`** (`+EGP 225  +1.7%` = `180` غير محقق + `45` ربح محقق من بيع الـ20 سهمًا).
     - سُجل في `History`: `Sold 20 shares (Mon, 30 Nov · Thndr cash) 345`.
6. **`Withdraw` (`500 EGP` من `Thndr` إلى `Test Cash`):**
   - يفتح `New Transaction` ([23_withdraw_sheet.png](screenshots/23_withdraw_sheet.png) و[23b_after_withdraw.png](screenshots/23b_after_withdraw.png)).
   - بعد الحفظ ارتفع `Took out` إلى `EGP 500` ([23c_wealth_after_withdraw.png](screenshots/23c_wealth_after_withdraw.png))، وارتفع `Test Cash` إلى `EGP 490,000`، وهبط إجمالي `Thndr` إلى `EGP 13,225` (`Cash = EGP 1,845` كما ظهر في [29b_crypto_held_at.png](screenshots/29b_crypto_held_at.png)).
7. **`Edit` و`Delete` للصفقات:**
   - **لا يوجد Edit لصفقة شراء/بيع فردية:** سطر التوضيح أسفل `History` يقول صراحة: *"Entered one wrong? Tap it to delete it, then add it again."*
   - الضغط على أي صفقة يفتح تنبيه تأكيد الحذف ([33_delete_trade_dialog.png](screenshots/33_delete_trade_dialog.png)): `Delete this? — Its money moves back where it came from.` مع `Cancel` و`Delete`.

---

## 5. مقارنة السهم مقابل الـCrypto في SAY

| البعد | الأسهم وETFs (`EGX` / `US`) | العملات الرقمية (`CRYPTO`) |
| --- | --- | --- |
| **البحث** | نفس شاشة البحث؛ مجمّعة تحت `EGYPT` أو `US`، مصدر `EODHD APIs` | مجمّعة تحت `CRYPTO`، مصدر `EODHD APIs` |
| **وسم السعر** | `last close` خارج ساعات الجلسة (`FWRY`)، و`now` أثناء الجلسة (`AAPL`) | `now` بشكل مستمر (`BTC`) |
| **وضع الإدخال الثاني** | `Shares and buy price` بلاحقة `shares` و`per share` | `Amount and buy price` بلاحقة رمز العملة (`BTC`) و`per BTC` |
| **العملة** | تتبع عملة السوق (`EGP` لـ EGX، `USD` لـ US) | `USD` |
| **منصات `Held at`** | قسما `EGYPT` (10 وسطاء) و`US & GLOBAL` (10 وسطاء) | قسم `CRYPTO` (8 منصات + `Other`) |
| **تفاصيل المركز** | مطابقة في البنية (`Holding`, `Average cost`, `Buy more`, `Sell`, `Update price`, `History`) | مطابقة في البنية مع دعم الكميات الكسرية (`0.05 BTC`) |

---

## 6. ملاحظات واجهة iOS والتصميم البصري

- **نمط العرض:** شيت iOS قياسي (`UISheetPresentationController`) بحواف دائرية عليا ومقبض سحب أفقي، مع زر `X` دائري أعلى اليسار وعنوان متوسط (`Thndr` / `Interactive Brokers` / `Binance`). الانتقالات داخل الشيت (إلى تفاصيل المركز أو `Buy more` / `Sell` / `Update price`) تتم بدفع أفقي (`NavigationStack`) مع زر `<`.
- **البطاقات والقوائم:** بطاقات بيضاء مستديرة (`cornerRadius` يقارب `16–20pt`) على خلفية رمادية فاتحة (`#F2F2F7` تقريبًا)، مع قوائم مجمّعة (`Inset Grouped`) وفواصل رفيعة.
- **حالات الألوان والشارات:** حالة السعر غير الحيّ تأتي في كبسولة بيج/برتقالية فاتحة (`● Not live · Go live`)، والأرباح بالأخضر، والخسائر/الحذف بالأحمر، وأزرار الـCTA الأساسية باللون الأزرق البترولي الداكن.
- **الوضع الداكن وRTL:** لم يُختبرا في هذه الجولة؛ جميع اللقطات التُقطت بالوضع الفاتح وواجهة LTR الإنجليزية.

---

## 7. خريطة شاشات مختصرة

```text
Wealth (+) / Home (See all)
  └─ Add account → Property or investment → Stocks or crypto
       └─ Asset Search (Popular / US / EGYPT / CRYPTO)
            └─ Add Holding Form ([What it's worth] | [Shares/Amount & buy price], Date, Held at, Paid from)
                 ├─ Held at → Which portfolio? → (+ New portfolio → Broker Grid: Egypt / US / Crypto)
                 ├─ Paid from → Broker cash / Spendable accounts / None ("Outside Say")
                 └─ Add it → Confirmation & Pro Upsell Sheet ("Keep it live" / "Not now")
                      └─ Portfolio Sheet (Worth now, P&L, Chart, Put in/Took out, Cash, Holdings, Manage, Details)
                           ├─ Manage → Buy / Top up (Transfer) / Withdraw (Transfer) / Delete
                           └─ Holding Tap → Holding Details (Worth, Holding, Avg cost, Stale price alert)
                                ├─ Buy more → Add Holding Form (prefilled)
                                ├─ Sell → Sell Form (prefilled price, Money goes to Broker cash)
                                ├─ Update price → Manual Price Form
                                └─ History Item Tap → "Delete this?" Alert
```

---

## 8. جدول المقارنة: SAY مقابل Mahfazti

| ما شاهدته في SAY | الموجود حاليًا في Mahfazti | الفرق المطلوب |
| --- | --- | --- |
| **مشاهدة فعلية:** لكل وسيط محفظة مستقلة (`Thndr`, `IBKR`, `Binance`) بعملتها وكاشها، مع شبكة اختيار شعارات الوسطاء. | محفظة مستقلة بـ 5 وسطاء (`Thndr`, `EFG Hermes`, `Binance`, `Coinbase`, `Other`) في قائمة منسدلة نصية (`CreatePortfolioSheet`). | **اقتراح لمحفظتي:** توسيع قائمة الوسطاء وشبكة الأيقونات بصريًا (مثل `Azimut`, `Telda`, `IBKR`, `Bybit`, `OKX`) وتمرير الوسيط مباشرة عند إضافة أول أصل دون خطوة إنشاء منفصلة إلزامية. |
| **مشاهدة فعلية:** شيت تفاصيل الأصل المستقل (`Fawry` / `Bitcoin`) يحتوي على `Buy more`، `Sell`، `Update price`، تنبيه تقادم السعر اليدوي، و`History` لكل أصل. | زر `Sell` و`Update Price` و`History` موجودة داخل شيت المحفظة العام (`InvestmentPortfolioDetailsModal`) وليس في شاشة فرعية مستقلة للأصل. | **اقتراح لمحفظتي:** إضافة شاشة/شيت تفاصيل فرعي عند الضغط على المركز يعرض متوسط التكلفة والكمية وسجل صفقات هذا الأصل وحده وأزرار `Buy more` / `Sell` / `Update price` + تنبيه تقادم السعر اليدوي. |
| **مشاهدة فعلية:** في وضع `What it's worth` مع `Up/Down` يحسب تلقائيًا كمية تقديرية وسعر شراء متوسط (`3 shares · average USD 300`) مع زر `Edit`، ولا ينشئ سجل ربح تاريخي مفقود. | في وضع `current_value` يتطلب تأكيدًا صريحًا للكمية المقدّرة ويمنع استنتاج التكلفة التاريخية (`HasKnownCostBasis = false`) حتى لا يظهر ربح مضلل. | **تقييم:** قاعدة Mahfazti المحاسبية أكثر صرامة ودقة؛ يُنصح فقط بتبسيط عرض التقدير بصريًا مثل بطاقة SAY مع إبقاء التحذير الصريح. |
| **مشاهدة فعلية:** شاشات الإضافة والبيع تستخدم مصطلحات مختلفة للكريبتو (`Amount and buy price`, `BTC`, `per BTC`) مقابل الأسهم (`Shares and buy price`, `shares`, `per share`). | نصوص موحدة (`Quantity` و`Unit Price`) للأسهم والكريبتو. | **اقتراح لمحفظتي:** تخصيص التسميات واللاحقة (`shares` مقابل رمز العملة `BTC`) حسب نوع الأصل لتحسين وضوح التجربة. |
| **مشاهدة فعلية:** لا يوجد `Edit` للصفقة (رسالة: اضغط للحذف ثم أضفها مجددًا)، وشيت المحفظة لم يحدّث `Cash` لحظيًا بعد `Top up`/`Withdraw` قبل إعادة الفتح. | Mahfazti يدعم `Edit` و`Delete` كاملين على الصفقات مع إعادة حساب WAC وعكس الأثر على الطرفين وتحديث الشيت فورًا. | **ميزة قائمة في Mahfazti:** الإبقاء على `Edit` + `Delete` والتحديث الفوري في Mahfazti كما هي لأنها أدق من سلوك SAY المرصود. |
| **تأكيد المستخدم بعد الاستكشاف:** المحفظة تظهر أيضًا كبطاقة في كاروسيل `Accounts` على Home؛ الضغط يفتح شيت التفاصيل مباشرةً دون `Hero` خاص بها. كما تظهر تحت `Invested` وفي `Wealth`، مع استبعاد قيمتها من `All Accounts` القابل للصرف. لقطة الكاروسيل الحالية لا تعرض موضع `Thndr` بعد التمرير. | في Mahfazti المحفظة مستبعدة من `All Accounts` وتدخل في `Net Worth`، وتظهر كبطاقة في Home تفتح الشيت. | **اقتراح لمحفظتي:** الإبقاء على كارت Home وفتح شيت التفاصيل مباشرةً دون تغيير `Hero`، مع توحيد عرضها داخل قسم `Stocks & Crypto` في شاشة الثروة ومؤشر حالة السعر (`live` / `manual` / `unavailable`). |
