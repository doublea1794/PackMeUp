# Forget Nothing Pro: plan

Status (December 2026): saved trip types shipped in build 5 as the first Pro feature (free users keep one). Weather, smart suggestions and email import are still planned.
The StoreKit groundwork is `Services/Entitlements.swift`, `ForgetNothing.storekit`, and
`Views/ProPaywallView.swift`. The paywall opens from the "Pro" pill on the Trips screen.

## 1. Free vs Pro

Rule: **nothing that is free today becomes paid.** Build 1 users keep everything they have.
Pro adds new capabilities on top.

| Feature | Free | Pro |
|---|---|---|
| Trips, categorized checklists, progress, pack-by reminders | ✓ | ✓ |
| Built-in templates (Weekend, Beach, Business, Camping) | ✓ | ✓ |
| Start a trip from a past trip (duplicate) | ✓ | ✓ |
| **Saved trip types**: save any trip as a reusable custom template, edit and reorder them | 1 saved type | Unlimited |
| **Destination weather**: forecast glance on the trip (high/low, rain chance) | ✓ (once weather ships) | ✓ |
| **Smart suggestions**: AI items based on the forecast, trip length, and trip type ("rain jacket: 70% rain Thu–Fri") | – | ✓ |
| **Email import**: create a trip (name, dates, destination) from a booking confirmation | – | ✓ |

Why this split:
- Saved trip types cost nothing to run, so free users get a taste (one type) and the limit
  is easy to understand.
- The weather glance is cheap (WeatherKit includes a generous free quota) and makes the free
  app better. The Pro upsell is *acting* on the weather.
- AI suggestions and email import have ongoing costs or real complexity, so they are Pro.

## 2. Pricing model

**Decision: an auto-renewing subscription with two plans: $3.99/month or $29.99/year**
(the yearly plan saves 37% against 12 monthly payments). Both plans are in one subscription
group at the same level, so users can switch between them. **Both plans start with a 1-week
free trial** (an introductory offer). Apple allows one introductory offer per subscription
group per Apple ID, so someone who has already had a trial or subscribed won't get another.
The paywall checks `isEligibleForIntroOffer` and only shows the trial to people who can get it.
Add a one-time "Lifetime" purchase (~$59.99) later if users ask for it.

| | Subscription | One-time unlock |
|---|---|---|
| Fits ongoing costs (LLM calls, server, WeatherKit above the free quota) | ✓ | ✗ costs keep coming after the one payment |
| App Review | Guideline 3.1.2 requires ongoing value. AI suggestions and email import qualify. Saved types alone would not. | Simple |
| User sentiment for a small utility | Some subscription fatigue | Well liked |
| Revenue | Recurring and predictable | One spike, then only new users |
| Switching later | Easy to add Lifetime later | Moving one-time buyers to a subscription annoys them (you'd have to grandfather them) |

Packing is seasonal (a few trips a year), so **yearly** is the plan to push: monthly
subscribers would cancel between trips. Join the App Store Small Business Program (15% fee
instead of 30%) before launch.

The local test products in `ForgetNothing.storekit` (group "Forget Nothing Pro") are
`com.mrcw3m4auz.packmeup.pro.monthly` ($3.99/month) and
`com.mrcw3m4auz.packmeup.pro.yearly` ($29.99/year). Use the same product IDs when the real
products are created in App Store Connect, or update `Entitlements.productIDs`. The paywall
selects the yearly plan by default and works out the "Save %" badge from the StoreKit prices.

## 3. Technical approach per feature

### 3a. Saved trip types (no backend)
- New SwiftData model `CustomTripType { name, symbol, items: [(name, category)], sortOrder }`,
  added to the `ModelContainer` schema (a lightweight migration, since it's a new model).
- "Save as trip type" in the trip's menu; custom types appear next to the built-in
  templates in `NewTripSheet`.
- Gate: `entitlements.isPro || customTypes.count < 1`, otherwise show the paywall.
- Optional later: CloudKit sync (SwiftData + CloudKit). This requires every model property
  to be optional or have a default value, so check the existing models before turning it on.

### 3b. Destination weather (WeatherKit)
- Trips need a **destination**: add `destinationName`, `latitude`, `longitude` to `Trip`
  (optional values, so the migration is lightweight). Pick it with `MKLocalSearchCompleter`
  so you don't need location permission. You never need the user's own location.
- `WeatherService.shared.weather(for:including: .daily)` returns a 10-day daily forecast.
  For trips further out, query the same dates in past years (WeatherKit returns historical
  daily data) and show it as "typically".
- Setup: enable the WeatherKit capability and the App Service on the App ID in the developer
  portal. The membership includes 500,000 calls/month. Cache one forecast per trip per few
  hours in SwiftData.
- **Required attribution**: show the Apple Weather mark and a link to the legal attribution
  page wherever weather data appears (`WeatherService.shared.attribution`).

### 3c. Smart suggestions (LLM)
Input: destination, dates, daily forecast summary, trip type, and the item names already on
the list. Output: a JSON list of `{name, category, reason}`, shown as suggestions the user
taps to add, never added on their own.

Where it runs, in order of preference:
1. **On device with Apple's Foundation Models framework** (iOS 26+, Apple Intelligence
   devices). Free, private, works offline, and avoids most privacy-label changes. Use
   guided generation (`@Generable`) to get typed output. The model is small, so give it a
   tight prompt and validate categories against `ItemCategory`.
2. **Server fallback** for older devices or iOS 17–25: a small serverless function
   (e.g. Cloudflare Worker or Vercel function) that calls an LLM API. **Never ship an API key
   in the app.** The function should:
   - accept requests only from real Pro users: verify the StoreKit 2 signed transaction
     (JWS) the app sends, and add App Attest to reject scripted traffic;
   - rate-limit per original transaction ID (for example 30 suggestion runs/day);
   - send only the trip fields listed above, with no names, emails, or device identifiers.
- Cost estimate (Claude Haiku 5.5 at $0.10 / $0.50 per million input/output tokens): a
  ~1,500-token prompt plus ~600 tokens of output is about **$0.0005 per run**. Even 100 runs
  per subscriber per year is ~$0.05, which is small next to $29.99/year. A larger model
  (Sonnet 5.5, $2 / $10) is ~$0.01 per run, still affordable. Hosting a small function is
  roughly free to a few dollars a month at indie scale.
- A rule-based fallback (rain → umbrella, below 5 °C → warm layers) costs nothing, also works
  as a free-tier hint, and catches LLM failures.

### 3d. Email import (booking confirmations)
Options, from least to most invasive:

| Option | How | Privacy / review impact | Effort |
|---|---|---|---|
| **Share sheet** (recommended first) | Share Extension: from Mail, the user shares a message, PDF, or text to Forget Nothing. Parse on device: JSON-LD `schema.org` reservation markup when present (many airlines and hotels embed `FlightReservation`/`LodgingReservation`), otherwise `NSDataDetector` for dates and addresses plus Foundation Models for extraction. | The app never gets mailbox access, and nothing leaves the device when parsing is on device. Easiest review. | Medium |
| **Calendar import** | EventKit: many bookings already add calendar events, so offer "Create trip from event". | Calendar permission prompt (iOS 17 full-access vs write-only, and you need read here). Data stays on device. | Low |
| **Forwarding address** (TripIt-style) | User forwards confirmations to `trips@<your domain>`. An inbound email service parses them and pushes to the app. | You store users' email content on a server: privacy policy, retention, deletion, and account linking. Requires accounts. | High |
| **Gmail API** | OAuth with `gmail.readonly`. | Restricted scope: Google requires a yearly third-party security assessment (CASA), which costs thousands of dollars and is hard to justify for an indie app. Apple Mail has no third-party read API at all. | Very high |

Recommendation: ship the Share Extension and calendar import, and skip direct mailbox access.
Revisit forwarding only if users ask for automatic import.

## 4. App Store review and privacy labels

Review checklist for the paywall (guidelines 3.1.1, 3.1.2, and the subscription rules in
Schedule 2):
- All unlocks go through In-App Purchase. Don't link to outside payment.
- The paywall shows the product name, price, billing period, and what Pro includes. The
  trial length and post-trial price are as prominent as the trial itself.
- A visible **Restore Purchases** button (present).
- Links to the **Terms of Use (EULA)** and **Privacy Policy** on the paywall *and* in the
  App Store description. The standard Apple EULA link is on the paywall now. **A privacy
  policy URL still needs to be written and added.**
- Auto-renew disclosure: "Renews automatically unless cancelled at least 24 hours before the
  end of the period. Manage in Settings." (present).
- Ship the paywall only once at least one Pro feature exists. A paywall for "coming soon"
  features is likely to be rejected (2.1, completeness). The current scaffold is for TestFlight.
- Give the reviewer working Pro access in review notes: sandbox purchase works, so no
  special build is needed.
- AI: if trip data goes to a third-party AI service (server fallback), guideline 5.1.2(i)
  requires telling the user and asking for permission first. Show a one-time "Suggestions use
  an AI service; we send destination, dates, and item names" consent.

Privacy nutrition label changes (today the app is presumably "Data Not Collected"):
- Purchases: Apple handles payment. If the server verifies transactions, declare
  **Purchases → Purchase History**, not linked to identity, not used for tracking.
- Server LLM fallback: **User Content → Other User Content** (item names, trip type) and
  **Location → Coarse Location** (the destination), used for App Functionality and not linked
  to the user if you send no identifiers. On-device Foundation Models adds nothing.
- WeatherKit: the destination's coordinates go to Apple to get a forecast. Apple's guidance
  treats this as app functionality. Mention it in the privacy policy.
- Email import via Share Extension parsed on device: nothing to declare. A forwarding
  service would add **User Content → Emails or Text Messages** and **Contact Info**, linked
  to the user.
- Update `PrivacyInfo.xcprivacy` (privacy manifest) if new required-reason APIs or SDKs are
  added.

## 5. Phased rollout

0. **Plumbing (this change).** `Entitlements`, local StoreKit config, paywall, Pro entry point.
   Nothing gated. TestFlight only.
1. **Saved trip types + destination field.** Create the subscription group and products in App
   Store Connect, write the privacy policy, and add the free limit (1 saved type). Keep the
   paywall in TestFlight. Saved types alone are too thin for a subscription.
2. **Weather.** WeatherKit forecast on trips (free), with attribution.
3. **Smart suggestions.** On-device Foundation Models first, rule-based fallback, then the
   server fallback with JWS verification and rate limits. **Public Pro launch** here with
   phases 1–3, the 1-week trials, and the Small Business Program.
4. **Email import.** Share Extension plus calendar import, parsed on device.
5. **Later, if wanted.** Lifetime purchase, CloudKit sync, forwarding-address import,
   Family Sharing for the subscription.

## 6. Testing the scaffold

- The scheme points at `ForgetNothing/ForgetNothing.storekit` (set in `project.yml`), so running from
  Xcode loads the local product with no App Store Connect setup. Use Debug → StoreKit →
  Manage Transactions to refund or expire the test purchase.
- `isPro` comes from `Transaction.currentEntitlements` (verified, not revoked), and
  `Transaction.updates` is watched for renewals, refunds, and Ask to Buy approvals.
