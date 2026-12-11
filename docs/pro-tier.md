# Forget Nothing Pro: plan

Status (December 2026): saved trip types shipped in build 5 as the first Pro feature (free users keep one).
Trip destinations and bags (phase 2) are built; weather and smart suggestions are next.
Everything else below is planned.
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
| **Destinations**: one or more places on a trip, picked from Apple Maps search | ✓ | ✓ |
| **Bags**: save your luggage once (size, empty weight), put items into bags on a trip | ✓ | ✓ |
| **Destination weather**: forecast glance on the trip (high/low, rain chance) | ✓ | ✓ |
| **Carry-on rules check**: flags power banks in checked bags, liquids over the carry-on limit, and similar | ✓ | ✓ |
| **Repack to go home**: a second pass over everything you brought before you leave | ✓ | ✓ |
| **Smart suggestions**: AI items and quantities from the forecast, destination, activities, trip length, and trip type ("rain jacket: 70% rain Thu–Fri") | – | ✓ |
| **Destination essentials**: plug adapter type, voltage, passport validity reminder | – | ✓ |
| **Bag weights and airline check**: estimated item weights, each bag's total, and your airline's allowance and fees for your fare | – | ✓ |
| **Email import**: create a trip (name, dates, destination, flights) from a booking confirmation | – | ✓ |
| **What I didn't use**: after-trip review that improves your lists and suggestions | – | ✓ |
| **Forecast change alerts**: "Rain now expected Thursday. Add an umbrella?" | – | ✓ |
| **Shared trips**: invite people by email or Messages with a link to join the trip | – | ✓ (only the person sharing needs Pro) |

Why this split:
- Saved trip types cost nothing to run, so free users get a taste (one type) and the limit
  is easy to understand.
- The weather glance is cheap (WeatherKit includes a generous free quota) and makes the free
  app better. The Pro upsell is *acting* on the weather.
- Destinations and bags are groundwork the Pro features build on, and they make the free app
  better, so they stay free.
- The carry-on rules check is about safety and confiscated items. Keep it free: it earns
  goodwill and reviews.
- AI suggestions, weight estimates, airline data, email import and sharing have ongoing costs,
  data to maintain, or real complexity, so they are Pro. The after-trip review and forecast
  alerts make Pro better the more trips someone takes, which is the case for a subscription.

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

Every new SwiftData model gives each property a default value (or makes it optional) and avoids
unique attributes, so CloudKit can be turned on later for shared trips (3m) without reworking it.

### 3a. Saved trip types (shipped, no backend)
- SwiftData models `SavedTripType` and `SavedTripTypeItem`. The four built-in templates are
  stored as editable presets in the same model (`presetKey` set); the user's own types have
  `presetKey == nil`.
- "Save as trip type" in the trip's menu; saved types appear next to the presets in
  `NewTripSheet`.
- Gate: `SavedTripType.canSaveAnother(existingCount:isPro:)` (free limit 1, presets don't
  count), otherwise the paywall.

### 3b. Destinations (phase 2, built)
- A trip has **zero or more destinations** in order (`TripDestination`: name, subtitle,
  latitude, longitude, ISO country code, time zone, order). A list rather than one field on
  `Trip`, because changing one destination into several later would be a data migration that
  rewrites every trip; adding new models or optional fields later is a lightweight migration.
- Picked with `MKLocalSearchCompleter` (cities, regions, and places such as national parks),
  then resolved with `MKLocalSearch` for coordinates, country code and time zone. No location
  permission: the app never needs the user's own location.
- Offline, the search returns nothing, so the user can keep a typed name without coordinates.
  Weather and destination essentials skip destinations without coordinates.
- New trips take one destination in `NewTripSheet`; the trip's menu adds more, reorders them,
  or removes them. Duplicating a trip copies its destinations.
- Flights come later as their own model (`TripFlight`: airline, flight number, date, fare type,
  order) with the airline check (3h). That is a new model, so a lightweight migration.

### 3c. Bags (phase 2, built) and item weights (Pro, phase 3)
- `Bag` model for the user's own luggage: name, kind (personal item, carry-on, checked, other),
  outer size (stored in cm, shown in cm or inches by region), empty weight (stored in grams,
  shown in kg or lb), order. Managed in Account > Bags, set up once and shared by every trip.
- `PackingItem.bag` (nil = not in a bag yet). Each trip has a By category / By bag toggle. By bag
  lists each bag's items with "Add items" (a multi-select sheet) and "Share list", so "what was
  in my checked bag" is one tap if a bag gets lost. The item editor also has a Bag picker.
  Deleting a bag keeps its items on their trips, in no bag; copying a trip keeps each item's bag.
- Weights (Pro): an `ItemWeight` lookup keyed by the lowercased item name (grams, and whether
  the user set it or it was estimated), so every list with "Hiking boots" shares one value.
  The user's own value always wins.
- Estimates come from the same AI as suggestions (3e), once per item name, cached forever,
  with a bundled table of ~200 common items as the fallback and for offline use.
- Each bag shows its estimated total ("≈ 21 of 23 kg") against the airline limit (3h) or,
  with no flight, against the bag's own kind (a typical 7–10 kg carry-on, 23 kg checked).

### 3d. Destination weather (WeatherKit)
- Uses each destination's coordinates (3b) and the trip dates.
- `WeatherService.shared.weather(for:including: .daily)` returns a 10-day daily forecast.
  For trips further out, query the same dates in past years (WeatherKit returns historical
  daily data) and show it as "typically".
- Setup: enable the WeatherKit capability and the App Service on the App ID in the developer
  portal. The membership includes 500,000 calls/month. Cache one forecast per destination per
  few hours in SwiftData.
- **Required attribution**: show the Apple Weather mark and a link to the legal attribution
  page wherever weather data appears (`WeatherService.shared.attribution`).

### 3e. Smart suggestions (LLM)
Input: destinations, dates, daily forecast summary, trip type, activities, laundry yes/no, the
item names already on the list, and what the after-trip review (3j) learned. Output: a JSON
list of `{name, category, quantity, reason}`, shown as suggestions the user taps to add, never
added on their own.

- **Activities**: a fixed list the user taps on the trip (hiking, swimming, beach, skiing,
  formal dinner, business meetings, nightlife, kids). A fixed list keeps the prompt tight and
  lets the rule-based fallback use it too. Store the raw values on `Trip`.
- **Quantities**: trip length and "laundry available" set clothing counts ("7 days with
  laundry → 4 shirts"). Suggestions can raise the quantity of an item already on the list.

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
- A rule-based fallback (rain → umbrella, below 5 °C → warm layers, hiking → boots) costs
  nothing, also works as a free-tier hint, and catches LLM failures.

### 3f. Carry-on rules check (free, rule-based)
- A bundled list of rules matched against item names: power banks and spare lithium batteries
  (carry-on only), e-cigarettes and lighters (carry-on only, limits apply), liquids such as
  shampoo, sunscreen and toothpaste (over the carry-on limit → checked bag), knives, scissors
  and tools (checked only). Each rule has the allowed bags, a short reason, and a source link
  (TSA, the airline, or IATA).
- With bags (3c), warn only when an item sits in a bag it isn't allowed in. Without bags,
  show a quiet note on the item ("Carry-on only").
- Liquid limits differ by airport (100 ml at most; some airports with newer scanners allow
  more), so say "check your airport" rather than state one number as fact.
- Ship the rules as JSON in the app. The remote rules file from 3h can update them later.

### 3g. Destination essentials (Pro)
- A bundled table per ISO country code: plug types, voltage and frequency, driving side,
  currency. Compare with the home country (`Locale.current.region`) and only show what
  differs ("You'll need a Type C/F adapter. Voltage is 230 V.").
- Offer to add the adapter to the list (Tech category).
- Passport: when any destination is abroad, remind that many countries want 6 months left on
  the passport. If the user enters their passport's expiry date (kept on the device only),
  warn when it's less than 6 months after the trip's last day.
- Visas and entry rules: don't automate them. Link to the user's government travel advice page.

### 3h. Airline allowance and fee estimate (Pro)
- Inputs: the trip's flights (airline, domestic or international, fare type such as basic
  economy or standard), the bags in use (kind, size, estimated weight from 3c), and a "my
  checked bags are free" toggle for elite status or airline credit cards.
- Data: a curated `airline-rules.json` for the ~25 airlines most users fly. Per airline and
  fare type: personal item size, carry-on size and weight limit, checked bag weight limit,
  fees for the 1st and 2nd checked bag (domestic and international), overweight fee, the date
  it was checked, and the source URL. Host it as a static file next to `support.html` so it can
  change without an app release, and bundle a copy as the offline fallback.
- **Never let the AI produce fees or limits.** It will make numbers up, and a wrong number
  costs the user money. The AI only estimates item weights; every limit and fee comes from the
  rules file.
- Output per bag: fits, over size, or over weight, with the estimated fee. Always show
  "Estimate. Checked on Dec 3, 2026" and a link to the airline's own page.
- Maintenance: fees change several times a year. Re-check the file monthly (a scheduled task
  can diff the airlines' pages and flag changes for review).
- Flights are entered by hand (airline picker and flight number) or come from email import
  (3i): `FlightReservation` markup includes the airline and flight number.

### 3i. Email import (booking confirmations)
Options, from least to most invasive:

| Option | How | Privacy / review impact | Effort |
|---|---|---|---|
| **Share sheet** (recommended first) | Share Extension: from Mail, the user shares a message, PDF, or text to Forget Nothing. Parse on device: JSON-LD `schema.org` reservation markup when present (many airlines and hotels embed `FlightReservation`/`LodgingReservation`), otherwise `NSDataDetector` for dates and addresses plus Foundation Models for extraction. | The app never gets mailbox access, and nothing leaves the device when parsing is on device. Easiest review. | Medium |
| **Calendar import** | EventKit: many bookings already add calendar events, so offer "Create trip from event". | Calendar permission prompt (iOS 17 full-access vs write-only, and you need read here). Data stays on device. | Low |
| **Forwarding address** (TripIt-style) | User forwards confirmations to `trips@<your domain>`. An inbound email service parses them and pushes to the app. | You store users' email content on a server: privacy policy, retention, deletion, and account linking. Requires accounts. | High |
| **Gmail API** | OAuth with `gmail.readonly`. | Restricted scope: Google requires a yearly third-party security assessment (CASA), which costs thousands of dollars and is hard to justify for an indie app. Apple Mail has no third-party read API at all. | Very high |

Recommendation: ship the Share Extension and calendar import, and skip direct mailbox access.
Revisit forwarding only if users ask for automatic import. Imported flights fill in 3h.

### 3j. What I didn't use (Pro)
- The day after a trip's last day, a notification opens a short review: tick what went
  unused, and add anything you wished you'd had.
- Stored on the trip (`PackingItem.wasUnused`, plus a list of missed item names).
- Afterwards, offer to update the saved trip type the trip started from (needs the trip to
  remember its source type), and pass "often unused" and "often missed" to suggestions (3e).

### 3k. Forecast change alerts (Pro)
- While a trip starts within 10 days, a `BGAppRefreshTask` re-fetches the forecast and compares
  it with the cached one. If rain chance crosses 50% on a trip day, or highs or lows move by
  more than 5 °C, send a local notification with the item to add.
- iOS decides when background refresh runs, so also compare when the app opens. No server.

### 3l. Repack to go home (free)
- "Heading home" on the trip starts a second pass over the same items (`PackingItem.isRepacked`),
  with used-up items (sunscreen, snacks) easy to skip.
- Optional reminder on the morning of the last day, before check-out.

### 3m. Shared trips (Pro for the person sharing)
What the user does: "Share trip" → invite by email or Messages → the invitee taps the link →
the trip opens in their app (or the App Store if they don't have it) → both see changes,
including who packed what. Invitees don't need Pro.

The link is only the invite. The trip still has to stay in sync between two phones, so
something has to hold the shared copy:

| | CloudKit sharing (recommended) | Our own server |
|---|---|---|
| Invite | Link on our own domain (see below), sent by Mail, Messages, or copied; tap to join | Link on our own domain |
| Accounts | None: uses the Apple Account already on the phone | Sign in with Apple, plus in-app account deletion (guideline 5.1.1(v)) |
| Running cost | Free (stored in the sharer's iCloud; lists are tiny) | Database, invite emails, and hosting |
| Privacy label | Likely nothing new: data stays in users' iCloud, which we can't read (confirm when building) | User Content and Contact Info (email), linked to the user |
| Limits | Invitees need an Apple device and an Apple Account | Could support Android or web later |

- The invite doesn't have to show an icloud.com address. The app wraps the share's URL in a
  link on our own domain (for example `/join?share=...`), opened as a universal link (Associated
  Domains plus an `apple-app-site-association` file next to support.html). The app then reads the
  share with `CKFetchShareMetadataOperation` and joins it with `CKAcceptSharesOperation`, with no
  system sheet. The share is set to "anyone with the link can edit" (`publicPermission`), so
  invitees are not matched by email; the sharer can stop sharing or remove someone at any time.
  Without the app installed, the web page sends them to the App Store, and they tap the link
  again after installing.
- SwiftData's built-in CloudKit sync covers only the user's own private database. Sharing with
  other people needs our own `CKShare` code (or Core Data's `NSPersistentCloudKitContainer` for
  shared trips). Check again when building, in case SwiftData has added sharing.
- Turning on CloudKit requires every model property to have a default or be optional,
  relationships to be optional, and no unique attributes. The new models already follow this;
  `Trip`, `PackingItem`, `EssentialItem` and `SavedTripType` need defaults added first.
- Sync across the user's own devices comes with this work.

### Not planned
Flight status, gate changes, itinerary management and booking. Airline and trip-planning apps
already do these, and they pull the app away from packing.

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
- Airline fees and carry-on rules are estimates: label them as such and link to the source.

Privacy nutrition label changes (today the app is presumably "Data Not Collected"):
- Purchases: Apple handles payment. If the server verifies transactions, declare
  **Purchases → Purchase History**, not linked to identity, not used for tracking.
- Server LLM fallback: **User Content → Other User Content** (item names, trip type) and
  **Location → Coarse Location** (the destination), used for App Functionality and not linked
  to the user if you send no identifiers. On-device Foundation Models adds nothing.
- Destination search and WeatherKit: what the user types and the destination's coordinates
  go to Apple to search and get a forecast. Apple's guidance treats this as app functionality.
  Mention it in the privacy policy.
- The airline rules file is a plain download that sends no user data.
- Passport expiry date: on device only, nothing to declare.
- Email import via Share Extension parsed on device: nothing to declare. A forwarding
  service would add **User Content → Emails or Text Messages** and **Contact Info**, linked
  to the user.
- Shared trips: see 3m.
- Update `PrivacyInfo.xcprivacy` (privacy manifest) if new required-reason APIs or SDKs are
  added.

## 5. Phased rollout

0. **Plumbing (done).** `Entitlements`, local StoreKit config, paywall, Pro entry point.
1. **Saved trip types (shipped in build 5).** Free limit of one saved type. Still to do: create
   the subscription group and products in App Store Connect and write the privacy policy. Keep
   the paywall in TestFlight: saved types alone are too thin for a subscription.
2. **Destinations and bags (built).** Destinations on trips, the user's bags in Account, and a
   By bag view on each trip for putting items into bags and sharing a bag's list. Free, no server.
3. **Weather and smart suggestions.** WeatherKit forecast (free, with attribution), then AI
   suggestions with activities and quantities: on-device Foundation Models first, rule-based
   fallback, then the server fallback with JWS verification and rate limits. Item weight
   estimates use the same AI. **Public Pro launch** here, with the 1-week trials and the Small
   Business Program.
4. **Cheap wins with no AI or server.** Carry-on rules check and repack to go home (free),
   destination essentials (Pro).
5. **Airline check and email import.** Flights on trips, the airline rules file, bag weights
   against allowances, fee estimates; then the Share Extension and calendar import, which fill
   in flights.
6. **What I didn't use and forecast change alerts.**
7. **Shared trips** with CloudKit sharing, which also brings sync across the user's devices.
8. **Later, if wanted.** Lifetime purchase, forwarding-address import, Family Sharing for the
   subscription.

## 6. Testing the scaffold

- The scheme points at `ForgetNothing/ForgetNothing.storekit` (set in `project.yml`), so running from
  Xcode loads the local product with no App Store Connect setup. Use Debug → StoreKit →
  Manage Transactions to refund or expire the test purchase.
- `isPro` comes from `Transaction.currentEntitlements` (verified, not revoked), and
  `Transaction.updates` is watched for renewals, refunds, and Ask to Buy approvals.
