# Ad monetization (architecture only, **disabled**)

**Status:** no ad SDK is linked, none is initialised, there are no ad unit ids, keys or credentials in this repository, and no fake or placeholder ads are rendered. The app ships ad-free. What exists is the architecture, so ads can be switched on later without touching feature code, and so that the rules that protect users are already tested.

## Promises the code enforces (all unit tested, `test/ads/ads_test.dart`)
1. **Disabled means untouched.** With `AdsConfig` defaults (every flag `false`) the provider is never initialised or called.
2. **Lifetime Premium never sees an ad**, on any placement or screen. If the entitlement is *unknown* (store not answered yet) the user is also treated as "no ads".
3. **No ads without consent.** Consent `unknown` or `denied` means no SDK initialisation at all.
4. **Banners only on read-only overview screens** (dashboard, analytics, history). Never on the savings board, the confirm dialog, add-savings, create/edit challenge, settings, backup or the Premium purchase screen.
5. **Grace period:** nothing during the first 3 days after install.
6. **App-open ads:** minimum 4 hours apart, at most 3 per day, shown only when returning to the foreground.
7. **Failures are harmless:** init failure disables ads for the session; show failures back off exponentially (15 min, 30 min, ...); 3 failures in a row stop ads for the session. Nothing can crash the app or block the user.
8. **Zero layout cost:** `BannerAdSlot` takes no space unless an eligible banner is ready.

## Structure (`lib/ads/`)
| File | Role |
|---|---|
| `ads_config.dart` | `AdsConfig` (all flags false, frequency settings), `AdPlacement`, `AdScreen`, `AdPolicy` (which screens may show banners) |
| `ad_provider.dart` | `AdProvider` interface, `NoopAdProvider` (the one in use), `AdsConsent`, `AdsException` |
| `ad_providers_stub.dart` | `AdMobAdProvider` and `AlternativeAdProvider` placeholders: no SDK, never initialise |
| `ad_eligibility.dart` | `AdEligibilityService`: pure yes/no with a reason |
| `ad_frequency.dart` | `AdFrequencyController` and persisted `AdState` (kept in the local settings table) |
| `ad_manager.dart` | `AdManager`: the only entry point for the UI; lazy init; swallows failures |
| `banner_ad_slot.dart` | Widget placed on dashboard / analytics / history |

Entitlement comes from `EntitlementService` (see `PREMIUM_FEATURES.md`). Until a real store connection answers "inactive", free users stay in the *unknown* state and see no ads; connecting billing is therefore a prerequisite for turning ads on.

## How to turn ads on later (checklist)
1. Choose a provider (below), add its SDK, implement `AdProvider` (initialise, banner widget, app-open).
2. Supply ad unit ids at **build time** (e.g. `--dart-define`), never commit them.
3. Implement a consent flow (e.g. Google's UMP for EEA/UK users) and feed the result into `adsConsentProvider`.
4. Complete the Play Console **Data safety** form and update the privacy policy to describe the ad SDK's data collection; declare the advertising ID if used.
5. Connect billing so non-premium users resolve to `inactive`, and verify Premium users see nothing.
6. Flip `adsEnabled` and the wanted placement flags in `AdsConfig`; ship to internal testing first with **test ad units**.

## Provider comparison (to verify against current terms before choosing)
| | Google AdMob | AppLovin MAX | Unity LevelPlay | Privacy-first / contextual networks |
|---|---|---|---|---|
| Fit | Default for Android/Flutter apps; official Flutter plugin | Mediation across many networks, strong fill and revenue tooling | Mediation, strongest in games | Lower revenue, fewer data concerns |
| Formats we need | Banner, app-open | Banner, app-open | Banner, interstitial/rewarded focus | Usually banner/native |
| Flutter integration | `google_mobile_ads` (first-party) | Community / official plugin | Plugin available | Varies, often custom |
| Consent tooling | UMP SDK built in | Supports UMP / own CMP | Supports CMP | Often simpler |
| Setup effort | Lowest | Medium (mediation setup) | Medium | Varies |
| Main caveat | One network's demand | More SDKs = larger app and more data disclosures | Less suited to a finance utility | Smaller advertiser pool |

For a finance-tracking utility the recommendation is to **start with AdMob (banner + capped app-open)**, keep ads off entirely for Premium, and revisit mediation only if revenue justifies the extra SDKs. The `AdProvider` interface means that choice can change without rewriting screens.

## Store and policy notes
* Ads must be disclosed in the Play listing ("Contains ads") once enabled.
* Do not place ads where they can be mistaken for app controls, or near money-entry buttons (enforced by `AdPolicy`).
* Premium is a one-time lifetime purchase handled by the store; refunds revoke it via the store's answer, not via anything the user can edit.
