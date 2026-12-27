# Backup, transfer and Premium

## Principles
* **No personal financial data ever goes to a server we run.** There is no backend.
* The free app is fully usable: challenges, boards, streaks, reminders, analytics, **local export/import and phone-to-phone transfer**.
* **Lifetime Premium** (one purchase, no subscription) adds: no ads, and encrypted backup to the user's *own* Google Drive. iCloud may follow on iOS.
* Purchases go through the store (Google Play Billing / Apple IAP). The store is the source of truth; the app only caches the answer so it works offline.

## Backup file (free)
`lib/data/backup/` – `BackupRepository` (snapshot/restore), `BackupService` (export/preview/import), `lib/domain/backup/backup_crypto.dart`.

* File extension `.ssbackup`. JSON: `{format, version, schemaVersion, createdAt, tables{...}}` with every user table except `entitlements` (premium is never read from or written to a file).
* **Encryption (optional but recommended):** AES-256-GCM, key from the user's passphrase with PBKDF2-HMAC-SHA256 (200,000 iterations, random 16-byte salt, random 96-bit nonce). The envelope header (including the iteration count) is authenticated, so tampering fails decryption. Passphrases cannot be recovered; the UI says so.
* **Restore is all-or-nothing:** one transaction, foreign keys deferred, so a bad file leaves current data untouched. The user first sees how many challenges/entries the file holds and must confirm that it *replaces* local data.
* Files from a newer app/schema version are refused with a clear message.

## Phone-to-phone transfer (free)
`lib/domain/transfer/pairing.dart`, `lib/data/transfer/lan_transfer.dart`, screens in `features/backup`.

1. Sender starts a tiny HTTP server on its **local network address** (private ranges only), generates a one-time token and a fresh 256-bit key, and encrypts the backup with that key.
2. The **QR code carries only pairing info**: `smartsavings://pair?v=1&h=<ip>&p=<port>&t=<token>&k=<key>`. No savings data.
3. Receiver scans (or pastes) the code, downloads the encrypted bytes over the LAN, decrypts with the key from the QR, shows the same "replace data?" confirmation, then restores.
4. Server serves exactly once, closes after 5 minutes, and closes after 5 bad requests. A receiver refuses any host that is not a private/loopback address, so a malicious code cannot point the app at the internet.
* Android: `INTERNET`, `CAMERA` permissions and `usesCleartextTraffic` (the HTTP hop is on the LAN; the payload is encrypted regardless). **To verify on two physical phones.**

## Cloud backup (Premium)
`lib/domain/backup/cloud_backup.dart`: `CloudBackupAdapter` interface (Drive now, iCloud later, each independent), `CloudBackupService` (requires Premium, requires the user to have connected the account, **only uploads already-encrypted bytes**).

**Google Drive is not wired up yet**, because it needs credentials only the owner can create. Until then the app uses `UnconfiguredCloudAdapter` and says "not set up in this build yet". To finish:
1. Google Cloud Console: create a project, enable **Google Drive API**, configure the OAuth consent screen.
2. Create an **Android OAuth client** (package `com.savingschallenge.smart_savings_challenge` + signing SHA-1) and a Web client ID for server-less sign-in.
3. Use scope `https://www.googleapis.com/auth/drive.file` (only files this app creates; the backup is a normal, user-visible file in their Drive). Add `google_sign_in` + `googleapis`, implement `CloudBackupAdapter`, provide it in `cloudAdapterProvider`.
4. Sign-in happens only when the user taps Connect, with Google's own consent screen.

## Premium / entitlements
`lib/domain/premium/`: `PurchaseGateway` (store bridge), `EntitlementService`, `EntitlementRepository` (Drift `entitlements` table).
* Offline keeps the cached answer; a store answer of `inactive` (refund) revokes it; "store unreachable" (`null`) never changes anything.
* Restore purchases is always available.
* `NoStorePurchaseGateway` is used until a Play product exists: it never grants anything and never fakes a purchase.
* To finish: create an in-app product (e.g. `lifetime_premium`, non-consumable) in Play Console, add `in_app_purchase`, implement `PurchaseGateway`, provide it in `purchaseGatewayProvider`, and call `EntitlementService.refresh()` on start/resume.

## Not done / later
* iCloud adapter (iOS project not created yet).
* Merge-style import (currently replace-all only, by design: simple and safe).
