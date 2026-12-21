# AI gateway rollout

## Current scope

Voice entry supports one withdrawal or deposit. Speech recognition runs on the device when available, then the existing native recognizer is used. The recognized text goes to the local parser and a bounded, user-scoped history match before any cloud request. Transfers and multiple amounts remain manual. A preview is required before saving. Later edits and deletion affect the history match because it reads current ledger rows.

The gateway also has a separate `ask` feature route so the same credential, quota and attempt accounting can be reused. Receipt and insight routes can be configured, but no mobile flow invokes them yet.

## Setup

1. Apply the five EF Core `AddAiGateway*` migrations to the intended environment. Do not apply them to production before reviewing the `WalletTransactions.UserId` index migration; it changes that column to `nvarchar(450)`.
2. Set `AiGateway__MasterKey` to a securely generated, base64-encoded 32-byte random value in the backend secret store. Back it up securely: changing it without re-encrypting credentials makes saved keys unreadable. Never put it in the repository or mobile app.
3. Use Admin → AI Gateway to add a paid-tier Google Cloud project credential, a model ID, and a route for the exact subscription plan ID and feature. Verify the project is on the intended paid tier before marking it Paid. Keep Free and Pro routes on different projects if their traffic must have separate provider quotas.
4. Enter provider-specific RPM, RPD and TPM, user daily/monthly and global daily request limits, output token limit, and a daily USD budget. These values are admin configuration, not model defaults in code. Set input/output prices accurately for the cost estimate.
5. Enable Cloud AI in Admin only after the privacy notice and provider terms for financial text have been approved. Cloud AI starts disabled. Local voice parsing continues without credentials.

The backend sends recognized text, today's Cairo date, a small list of category labels, and only account names mentioned in the utterance for voice fallback. It sends no audio, historical ledger rows, balances, or unrelated account names. Admin analytics stores request and attempt metadata without voice text or response bodies. The existing Ask feature has its own financial-context prompt and must be reviewed separately before enabling an `ask` route.

## Accounting and limits

One accepted user request reserves one user daily/monthly and one plan-global daily request. Each provider attempt separately reserves project/model RPM, RPD and TPM and a conservative cost estimate. The same project/model quota key is shared across credentials. Failed attempts and fallback reasons are counted separately. Model health uses recent attempt failures and latency to order enabled routes. Counters unused for 40 days are pruned on a subsequent request. The provider's actual limits remain authoritative; Admin limits should be set below them.

Estimated savings use the average measured successful cloud attempt as a baseline. The estimate is not a billed amount. No historical transaction or raw recognized phrase is saved to the AI usage tables.

## Release blockers

- Store receipt verification needs Apple App Store Server and Google Play server credentials plus live integration tests. The previous endpoint trusted client-submitted purchase IDs and could activate Pro without server verification. It now rejects IAP activation until a verified store implementation is available. Do not enable real purchases with this endpoint in that state.
- Review the paid-tier provider data-processing terms and update the user privacy notice before sending live financial text.
- Test SQL Server migrations and quota concurrency against a staging database. Unit tests use SQLite and cannot prove production SQL Server locking behavior.
