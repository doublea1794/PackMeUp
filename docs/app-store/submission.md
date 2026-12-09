# Forget Nothing 1.0: App Store submission

Bundle ID `com.mrcw3m4auz.packmeup` · App Store Connect app ID 6835541634 · Build **5** (1.0)

## Status

| Item | State |
|---|---|
| Build 5 archived and uploaded (includes saved trip types, privacy manifest, trimmed paywall) | Done (`build/ForgetNothing-5.xcarchive`) |
| Pro unlocks something real (unlimited saved trip types; free keeps 1) | Done |
| Paywall lists only shipped features, shows price/period/trial terms, Restore, Terms, Privacy | Done |
| `PrivacyInfo.xcprivacy` (no tracking, no data collected, UserDefaults reason CA92.1) | Done |
| `ITSAppUsesNonExemptEncryption = NO` (no export compliance questions) | Done |
| App icon 1024×1024 | Done |
| Screenshots | 6.9" iPhone and 13" iPad trip list in `screenshots/`. Add 2–3 more per device (see below) |
| Privacy policy URL that is publicly reachable | Done (GitHub Pages) |
| App Store Connect fields below | **To do (you)** |

## App Store Connect: App Information

- **Name:** Forget Nothing
- **Subtitle (≤30):** Packing lists for every trip
- **Category:** Travel. Secondary: Productivity
- **Content rights:** No third-party content
- **Age rating:** answer "None/No" to every question → 4+
- **Privacy Policy URL:** https://doublea1794.github.io/PackMeUp/privacy-policy.html
- **License agreement:** Apple standard EULA (matches the paywall's Terms of Use link)

## Version 1.0 page

**Promotional text (≤170):**
Pack once, reuse forever. Build a checklist for each trip, add your everyday essentials automatically, and get a reminder before it's time to pack.

**Description:**
```
Forget Nothing is a calm, simple packing list for every trip.

START FAST
• Begin from a template: Weekend, Beach, Business or Camping
• Or duplicate a past trip and reuse its list
• Your Essentials (charger, wallet, ID…) are added to every new trip automatically

PACK WITH CONFIDENCE
• Items grouped by category: clothes, toiletries, tech, documents
• Check items off and watch your progress fill up
• Set a "pack by" reminder so packing never becomes a last-minute scramble
• Uncheck everything in one tap for the trip home

SAVE YOUR OWN TRIP TYPES
• Turn any trip into a reusable trip type, like "Ski weekend" or "Visiting family"
• Start new trips from it in one tap

PRIVATE BY DESIGN
• No account, no ads, no tracking
• Your trips stay on your device

FORGET NOTHING PRO
Save one trip type for free. Pro unlocks unlimited saved trip types.
• Monthly ($3.99) or yearly ($29.99), each with a 1-week free trial for new subscribers
• Payment is charged to your Apple ID at confirmation of purchase. The subscription renews automatically unless cancelled at least 24 hours before the end of the current period. Manage or cancel anytime in Settings.

Terms of Use: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Privacy Policy: https://doublea1794.github.io/PackMeUp/privacy-policy.html
```

**Keywords (≤100):**
`packing,list,checklist,travel,trip,suitcase,luggage,vacation,pack,planner,reminder,essentials,holiday`

**Support URL:** required. The GitHub repo page works if nothing else (or the privacy policy page).
**Marketing URL:** optional, leave blank.
**Copyright:** 2026 <your name>

**In-App Purchases and Subscriptions:** on the version page, add **both** subscriptions
(`…pro.monthly`, `…pro.yearly`) so they are reviewed with this version. A first subscription
can only be submitted together with an app version. Each subscription needs a display name,
description, review screenshot (`docs/app-review/pro-paywall.png`) and price before it can be added.

## App Privacy (nutrition label)

Choose **"No, we do not collect data from this app."** Reasons: data stays on device, no
analytics or third-party SDKs, and purchases are processed by Apple (not by the developer), which
Apple does not count as collection.

## App Review information

- **Sign-in required:** No
- **Contact:** your name, phone, email
- **Notes:**
```
Forget Nothing is a packing list app. No account is needed.

Forget Nothing Pro (auto-renewable subscription, monthly or yearly) unlocks unlimited saved trip types. Free users can save one.

To test:
1. Tap "New trip", pick the Camping template, tap Create.
2. In the trip, tap the ••• menu > "Save as trip type" > Save. (Free: 1 allowed.)
3. Open ••• > "Save as trip type" again: the Pro paywall appears. Purchase with a sandbox account; saving more trip types then works.
4. Saved trip types appear under "Your trip types" in the New trip sheet.
The paywall is also reachable from the "Pro" button on the Trips screen. Restore Purchases is on the paywall.
```

## Screenshots

Required: **6.9" iPhone** (1320×2868) and, because the app runs on iPad, **13" iPad** (2064×2752).
Have one each in `screenshots/`. Suggested set of 3–5 per device:
1. Trips list (done)
2. A trip mid-packing (Lisbon weekend, 4 of 12 packed)
3. New trip sheet showing templates
4. Pack-by reminder sheet
5. Pro paywall (optional)

To take them: run the app in the "iPhone 18 Pro Max" / "iPad Pro 13-inch (M5)" simulators with
the `-demoData` launch argument (Scheme > Run > Arguments), then File > Save Screen (⌘S) in Simulator.

## Privacy policy URL

`docs/privacy-policy.html` exists but isn't hosted anywhere yet. Easiest: enable GitHub Pages
for this public repo (Settings > Pages > Deploy from branch `main`, folder `/docs`). The URL
becomes `https://doublea1794.github.io/PackMeUp/privacy-policy.html`.

## Before you press Submit

- [ ] Small Business Program enrolled (15% commission): developer.apple.com/app-store/small-business-program
- [ ] Paid Applications agreement, tax and banking active (Business section). Subscriptions won't load in review without it
- [ ] Test the purchase once on a device with a sandbox account from TestFlight build 5
- [ ] Build 5 selected on the version page, both subscriptions attached
- [ ] Release option: manual or automatic after approval
