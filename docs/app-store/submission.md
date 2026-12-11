# Forget Nothing 1.0: App Store walkthrough

App Store Connect app ID **6835541634** · Bundle ID `com.mrcw3m4auz.packmeup` · Team `MRCW3M4AUZ`

Work through the parts in order. Parts 1–7 can all be done **now**, while you finish the app.
Part 8 is what to do once your edits are final. Nothing reaches Apple's reviewers until you press
**Submit for Review** in Part 9, so everything before that is a draft you can change.

Links open App Store Connect directly; sign in with the Apple ID that owns the developer account.

| URL you'll paste | Value |
|---|---|
| Privacy Policy URL | https://doublea1794.github.io/PackMeUp/privacy-policy.html |
| Support URL | https://doublea1794.github.io/PackMeUp/support.html |
| Terms of Use (EULA) | https://www.apple.com/legal/internet-services/itunes/dev/stdeula/ |

---

## Part 1. Paid apps agreement, tax and banking (do first: approval takes days)

Subscriptions can't be bought, even by App Review, until this is active.

1. Open **Business**: https://appstoreconnect.apple.com/business
2. Under **Agreements**, find **Paid Apps**. Click **View and Agree to Terms**, read it, accept.
3. **Bank account**: click **Add** next to Bank Accounts. You need your bank's routing number and
   account number (have a check or your bank's app handy). Apple sends a test deposit in some regions.
4. **Tax forms**: click **Set up** next to Tax Forms. For a US individual this is the **W-9**
   (name, address, SSN or EIN). Apple may also ask for the US Certificate of Foreign Status for
   other countries; for a US resident, W-9 is usually the only one needed.
5. **Contacts**: if asked, set yourself as the Senior Management, Finance, Technical, Legal and
   Marketing contact.
6. The Paid Apps status changes from **Pending** to **Active**, usually within 24–72 hours. You get an email.

## Part 2. App Store Small Business Program (15% commission instead of 30%)

1. Go to https://developer.apple.com/app-store/small-business-program/ and click **Enroll**.
2. Sign in, confirm you earned less than $1M last year (you did if this is your first app),
   list any associated developer accounts (probably none), and submit.
3. Approval takes a few days to a couple of weeks. The reduced rate starts from the approval month,
   so enroll before launch.

## Part 3. App Information

Open https://appstoreconnect.apple.com/apps/6835541634/distribution/info

| Field | Enter |
|---|---|
| Name | Forget Nothing |
| Subtitle | Packing lists for every trip |
| Primary category | Travel |
| Secondary category | Productivity |
| Content Rights | "No, it does not contain, show, or access third-party content" |
| Age Rating | Click **Set Up Age Rating**. Answer **None** / **No** to every question (no violence, no user-generated content, no web access, no gambling, no messaging, no unrestricted web, not made for kids). Result: **4+** |
| License Agreement | Leave as Apple's Standard License Agreement |

Click **Save** (top right).

**Pricing and Availability** (left sidebar, or
https://appstoreconnect.apple.com/apps/6835541634/distribution/pricing): Price **Free (USD 0.00)**,
availability **All countries or regions**. Save.

## Part 4. App Privacy

Open https://appstoreconnect.apple.com/apps/6835541634/distribution/privacy

1. **Privacy Policy URL**: click **Edit** and paste
   `https://doublea1794.github.io/PackMeUp/privacy-policy.html`. Save.
2. Under **Data Collection**, click **Get Started**.
3. "Do you or your third-party partners collect data from this app?" → **No, we do not collect data from this app.** Save.
4. Click **Publish** (top right). The label will read **Data Not Collected**.

Why this is accurate: trips stay on the device, there are no analytics or third-party SDKs, and
purchases are processed by Apple (Apple doesn't count that as you collecting data).

## Part 5. Subscriptions

Open https://appstoreconnect.apple.com/apps/6835541634/distribution/subscriptions

You already created the group and the two products. Check each field below. Anything not in
this list can stay as it is.

### The group ("Forget Nothing Pro")
- **Localization** (in the group, under App Store Localization): add **English (U.S.)**,
  Subscription Group Display Name **Forget Nothing Pro**, App Name Display Options **Use App Name**.

### Each subscription (do both: Monthly and Yearly)

| Field | Monthly | Yearly |
|---|---|---|
| Reference Name | Pro Monthly | Pro Yearly |
| Product ID (can't change) | `com.mrcw3m4auz.packmeup.pro.monthly` | `com.mrcw3m4auz.packmeup.pro.yearly` |
| Subscription Duration | 1 Month | 1 Year |
| Price (Subscription Prices > Add) | USD 3.99, let Apple fill other countries | USD 29.99, let Apple fill other countries |
| Family Sharing | Off | Off |
| Localization: Display Name | Forget Nothing Pro | Forget Nothing Pro (Yearly) |
| Localization: Description (≤55 characters) | Trip weather, clothing ideas and airline bag checks. | Weather, clothing ideas and bag checks, billed yearly. |
| Review Screenshot | upload `docs/app-review/pro-paywall.png` | same file |
| Review Notes | see below | see below |

> **Important:** if the descriptions there still say "Unlimited saved trip types" or "airline bag checks" alone, or mention
> smart suggestions or email import, replace them with the text above. Descriptions must name only
> what Pro does today: App Review checks them against the app.

**Review Notes** (paste in both):
```
Pro unlocks trip weather with clothing suggestions, unlimited saved trip types (free users can save one) and the airline bag check. The paywall opens from "Get Pro" on a trip's weather card (any trip with a destination picked from search), from the "Forget Nothing Pro" card at the top of the Account tab, from the "Airline bag check" row when editing a trip's bags, and when saving a second trip type (trip ••• menu > "Save as trip type").
```

**Introductory offer (1-week free trial)**, for each subscription:
1. In the subscription, under **Subscription Prices**, click **View all Subscription Pricing** >
   **Introductory Offers** tab > **Set Up Introductory Offer** (or the **+**).
2. Countries: **All**. Start date: today. End date: **No End Date**.
3. Type: **Free**. Duration: **1 Week**. Confirm.

When every field is filled, each subscription's status shows **Ready to Submit**. That's correct:
a first subscription is submitted together with the app version in Part 9.

## Part 6. TestFlight (get testers using build 16 now)

Open https://appstoreconnect.apple.com/apps/6835541634/testflight/ios

Build 16 should be listed under **iOS Builds** with status **Ready to Test** (or "Missing Compliance";
it shouldn't be, because the app declares no encryption).

**Internal testers** (you and up to 100 people on your team, no review needed):
1. If testers aren't on your team, add them first at https://appstoreconnect.apple.com/access/users
   (role **Developer** or **Marketing** is enough) and they accept the email invite.
2. TestFlight > **Internal Testing** > **+** > name it "Team" > add testers > enable
   **Automatic Distribution** > add build 16.
3. Testers install the **TestFlight** app from the App Store and accept the invite.

**External testers** (friends, anyone with an email, needs a quick beta review):
1. TestFlight > **Test Information** (left sidebar): fill **Beta App Description**, **Feedback Email**,
   **Privacy Policy URL** (above), and contact info. Save.
2. **External Testing** > **+** > name the group "Friends" > **Add Testers** (emails) or enable a
   **Public Link**.
3. Add build 16 to the group. Write "What to Test" (e.g. "Create trips from templates, add
   destinations to a trip, say how you'll get there and which bags you're bringing, check the
   trip's weather and tap Suggest clothes, save a trip as a trip type, try the Pro
   subscription; purchases in TestFlight are free.") and **Submit for Review**.
   Beta review usually takes under a day.

## Part 7. Test the subscription yourself (on your iPhone)

Purchases in TestFlight builds are **free**: they use your normal Apple ID, nothing is charged, and
subscriptions renew quickly (a month lasts minutes, then it stops after a few renewals).

1. Install build 16 from TestFlight.
2. Open a trip > ••• > **Save as trip type** > Save. Do it again on another trip: the paywall appears.
3. Check prices and "7-day free trial" text are shown, pick **Yearly**, tap **Start 7-day free trial**,
   confirm with Face ID. You should see "You have Pro. Thank you!", and saving a second trip type now works.
4. Delete and reinstall the app, open the paywall, tap **Restore Purchases**: Pro comes back.

If the paywall says "Pro isn't available right now", Part 1 or Part 5 isn't finished yet
(agreement not active, or a subscription is missing a price or localization).

---

## Part 8. When your edits are done

In Terminal, in the project folder:

1. Commit your changes (`git add -A && git commit -m "…"`).
2. Upload a new build (bumps the build number, runs the tests, archives, uploads):
   ```bash
   scripts/release.sh
   ```
   Then `git push`. The build appears in TestFlight after 5–30 minutes of processing.
3. Retake the screenshots (fresh install with demo data, clean 9:41 status bar, both device sizes):
   ```bash
   scripts/screenshots.sh
   ```
   They're written to `docs/app-store/screenshots/`.
4. If you changed the paywall, retake `docs/app-review/pro-paywall.png` (screenshot `5-pro` from the
   iPhone set works) and re-upload it to both subscriptions.
5. If you added or changed features, update the description and review notes below, and the
   privacy policy if anything new leaves the device.

## Part 9. Version page and submit

Open https://appstoreconnect.apple.com/apps/6835541634/distribution/ios/version/inflight
(or the app > **iOS App** > **1.0 Prepare for Submission**).

**Previews and Screenshots**
- **iPhone 6.9" Display**: drag in the five `iPhone 18 Pro Max - ….png` files in order 1–5.
- **iPad 13" Display**: drag in the five `iPad Pro 13-inch (M5) - ….png` files.
- Smaller sizes are generated from these automatically.

**Promotional Text**
```
Pack once, reuse forever. Build a checklist for each trip, add your everyday essentials in one tap, and with Pro, pack for the forecast where you're going.
```

**Description**
```
Forget Nothing is a calm, simple packing list for every trip.

START FAST
• Begin from a template: Weekend, Beach, Business or Camping
• Or duplicate a past trip and reuse its list
• Add your Essentials (charger, wallet, ID…) to each new trip in one tap

PACK FOR THE WEATHER (PRO)
• See the forecast for where you're going, or the usual weather when the trip is further off
• Tap Suggest clothes for a list that fits the weather, then add only the items you want
• On iPhones with Apple Intelligence, suggestions are made on your device

YOUR BAGS
• Say how you're getting there: by air, land or sea
• Note how many backpacks and suitcases you're bringing, or add your own, like golf clubs or a stroller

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
• Place search and weather use Apple Maps and Apple Weather, without your name or location

FORGET NOTHING PRO
Pro adds:
• Trip weather: the forecast where you're going, or the usual weather when the trip is further off
• Clothing suggestions for that weather, added one by one or all at once
• Unlimited saved trip types (save one for free)
• Airline bag check: pick your airline and see which of your bags will likely cost extra
• Monthly ($3.99) or yearly ($29.99), each with a 1-week free trial for new subscribers
• Payment is charged to your Apple ID at confirmation of purchase. The subscription renews automatically unless cancelled at least 24 hours before the end of the current period. Manage or cancel anytime in Settings.

Terms of Use: https://www.apple.com/legal/internet-services/itunes/dev/stdeula/
Privacy Policy: https://doublea1794.github.io/PackMeUp/privacy-policy.html
```

**Keywords**
```
packing,checklist,travel,trip,suitcase,luggage,vacation,planner,reminder,weather,airline,holiday
```

| Field | Enter |
|---|---|
| Support URL | https://doublea1794.github.io/PackMeUp/support.html |
| Marketing URL | leave blank |
| Version | 1.0 |
| Copyright | 2026 *your full name* |

**Build**: click **Add Build** (+) and pick the newest build. Answer "No" to encryption if asked.

**In-App Purchases and Subscriptions**: click **+** / **Select In-App Purchases or Subscriptions**,
tick **Pro Monthly** and **Pro Yearly**, click **Done**. (This section only appears once the
subscriptions are Ready to Submit.)

**App Review Information**
- Sign-in required: **unchecked**
- Contact: your first name, last name, phone, email
- Notes:
```
Forget Nothing is a packing list app. No account is needed.

Forget Nothing Pro (auto-renewable subscription, monthly or yearly) unlocks trip weather, clothing suggestions, unlimited saved trip types (free users can save one) and the airline bag check.

To test:
1. Tap the + button at the bottom > "New trip", pick the Camping template, tap Create. If it asks "Add your essentials?", either answer is fine.
2. In the trip, tap the ••• menu > "Save as trip type" > Save. (Free: 1 allowed.)
3. Go back, open another trip, tap ••• > "Save as trip type" again: the Pro paywall appears. Purchase with a sandbox account; saving more trip types then works.
4. Saved trip types appear under "Your trip types" in the New trip sheet.
5. Airline bag check (Pro): open a trip > Bags "Edit" (or ••• > "Add bags"), choose "By air", turn Bags on and set a few bags, then tap Airline and pick one (for example Delta). The check shows which bags fit the airline's allowance. Without Pro, the same screen shows an "Airline bag check · Pro" row that opens the paywall.
6. Trip weather and clothing suggestions (Pro): create a trip with a Destination picked from search (for example Lisbon) and dates. Free users see a "Weather" card with "Get Pro". With Pro, the card shows the forecast (or typical weather if the trip is more than 10 days away) and a "Suggest clothes" button; pick items and tap Add. Weather uses WeatherKit; suggestions use Apple Intelligence on supported devices and built-in rules elsewhere.
The paywall is also reachable from the "Forget Nothing Pro" card at the top of the Account tab. Restore Purchases is on the paywall.
```

**Version Release**: **Manually release this version** (you choose the day) or **Automatically
release** after approval.

Click **Save**, then **Add for Review** (top right) > **Submit to App Review**.

Review usually takes 1–2 days. You'll get emails as the status moves through **Waiting for Review**,
**In Review**, and **Pending Developer Release** / **Ready for Distribution**. If it's rejected, the
message is in **App Review** in the left sidebar; reply there or fix and resubmit.

---

## Already done (for reference)

- Pro unlocks trip weather, clothing suggestions, unlimited saved trip types and the airline bag
  check. The paywall lists only those four (no planned features), with price, period, trial terms, Restore, Terms and Privacy links.
- FoundationModels is weak-linked, so the app still launches on iOS 17 and 18; WeatherKit is in the
  App ID and the entitlements.
- Privacy manifest (no tracking, no data collected, UserDefaults reason CA92.1); no export compliance
  questions (`ITSAppUsesNonExemptEncryption = NO`); 1024×1024 icon.
- Privacy policy and support pages hosted on GitHub Pages.
- Unit tests for saved trip types and the free limit (`ForgetNothingTests`); screenshot test
  (`ForgetNothingUITests`); `scripts/release.sh` and `scripts/screenshots.sh`.
