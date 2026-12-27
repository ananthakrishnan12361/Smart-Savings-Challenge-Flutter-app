# Play Store preparation

## 1. Signing (once)
```bash
keytool -genkey -v -keystore %USERPROFILE%\upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```
Create `android/key.properties` (git-ignored; never commit):
```
storeFile=C:/Users/<you>/upload-keystore.jks
storePassword=...
keyAlias=upload
keyPassword=...
```
Back up the keystore and passwords somewhere safe; losing them blocks updates. Then `flutter build appbundle --release --flavor prod` and upload `build/app/outputs/bundle/prodRelease/app-prod-release.aab`. Enable Play App Signing.

## 2. Before submitting
* [ ] Set the final application id (currently `com.savingschallenge.smart_savings_challenge`; cannot change after publishing).
* [ ] App icon and feature graphic (default Flutter icon is still in place).
* [ ] Bump `version:` in `pubspec.yaml` for every upload.
* [ ] Test on a physical device: notifications at the chosen time, after reboot, Android 13+ permission, QR transfer between two phones.
* [ ] Internal testing track first, then closed testing (new personal accounts must complete Google's testing requirement before production; check current rules).
* [ ] Privacy policy URL (draft below) hosted on a public page.
* [ ] Content rating questionnaire; target audience (not children).
* [ ] Finance-category declarations: the app is a **tracker**, no loans, no payments, no investment advice. Say so in the description.

## 3. Data safety form (current build)
| Question | Answer |
|---|---|
| Does the app collect or share user data? | **No.** All data stays on the device. |
| Is data encrypted in transit? | n/a (nothing transmitted; LAN transfer payload is AES-256-GCM encrypted) |
| Can users request data deletion? | Yes: uninstall, or Settings > delete challenges. |
| Ads / advertising ID | None (ads disabled). **Update this form before enabling ads.** |
| Permissions used | Notifications (reminders), Camera (scan transfer QR, optional), Internet (local-network transfer only), Boot completed (restore reminders) |

## 4. Privacy policy (draft; have it reviewed before publishing)
**Smart Savings Challenge – Privacy Policy**

*What we collect:* nothing. The app has no accounts and no servers. The savings, investment and challenge data you enter is stored only on your device.

*Backups and transfers:* if you export a backup, the file is saved where you choose and, if you set a passphrase, encrypted with AES-256. If you transfer to another phone, data is sent directly between the two phones on your local network, encrypted, and never through us.

*Notifications:* reminders are scheduled locally on your device.

*Third parties:* none in this version. If advertising or purchases are added in a future version, this policy and the store's data-safety information will be updated first.

*Not financial advice:* the app is a tracking tool and does not move money or recommend investments.

*Contact:* <add your contact email>.

## 5. Known release blockers
* Real-device verification (notifications, transfer, camera permission).
* Google Drive backup credentials and the Play Billing product are optional and can ship later.
