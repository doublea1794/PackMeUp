import SwiftUI

/// The privacy policy, shown natively so it works offline.
/// Keep this in sync with docs/privacy-policy.html (the hosted copy used in App Store Connect).
struct PrivacyPolicyView: View {
    @Environment(\.dismiss) private var dismiss

    static let contactEmail = "austinarnold1794@yahoo.com"
    static let lastUpdated = "December 11, 2026"

    private struct Section: Identifiable {
        let title: String
        let body: [String]
        var id: String { title }
    }

    private let sections: [Section] = [
        Section(title: "What stays on your device", body: [
            "Forget Nothing saves your trip names, dates and destinations, packing list items and whether they're packed, your bags, your Essentials list, and \"pack by\" reminder times.",
            "This information is stored only on your iPhone. It isn't sent to us or anyone else, and it isn't synced to iCloud. Deleting Forget Nothing deletes all of it.",
        ]),
        Section(title: "Reminders", body: [
            "Reminders are local notifications scheduled by iOS on your device. No server is involved, and you can turn notifications off at any time in Settings.",
        ]),
        Section(title: "Destinations and weather", body: [
            "When you search for a trip destination, what you type is sent to Apple Maps as you type, to suggest places. When you pick a place, its name and map location are saved with the trip on your iPhone.",
            "When a trip has a place from search and dates, Forget Nothing asks Apple Weather for the forecast there, or for past years' weather on the same dates while the trip is too far away for a forecast. These requests contain only the place's map location and the dates: not your name, your own location, or anything else about you.",
            "To skip weather, keep a destination as a name only instead of picking a place from search, or leave the trip's dates off.",
            "Suggest clothes is worked out on your iPhone, by Apple Intelligence where it's available and by built-in rules otherwise. Nothing is sent anywhere for it.",
        ]),
        Section(title: "Forget Nothing Pro purchases", body: [
            "Forget Nothing Pro is an optional subscription sold through the App Store. Apple processes the payment and manages the subscription. We don't receive your name, Apple ID, or payment information.",
            "The app checks your subscription status with Apple on your device. Manage or cancel the subscription in Settings, under your Apple ID and Subscriptions.",
        ]),
        Section(title: "What we don't collect", body: [
            "No accounts or sign-in. No analytics, advertising or tracking, and no third-party SDKs that do these things. No location, contacts, photos or other device data.",
            "If you share analytics with app developers in your iPhone's settings, Apple may give us anonymous, aggregated crash and usage reports that don't identify you.",
        ]),
        Section(title: "Future features", body: [
            "Planned Pro features, such as weather-based suggestions and creating trips from booking emails, may need to send limited information like a destination or trip dates off your device. Before any feature like that ships, we'll update this policy to say exactly what is sent and why, and you'll be able to choose whether to use it.",
        ]),
        Section(title: "Children", body: [
            "Forget Nothing is not directed at children under 13 and collects no personal data from anyone.",
        ]),
        Section(title: "Your choices", body: [
            "Edit or delete trips and items in the app, or delete the app to remove everything. We hold no copy of your data.",
        ]),
        Section(title: "Changes", body: [
            "If this policy changes, the date below will be updated and significant changes will be noted in the App Store release notes.",
        ]),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Space.xl) {
                    VStack(alignment: .leading, spacing: Space.s) {
                        Text("The short version")
                            .font(.appHeadline)
                            .foregroundStyle(Theme.accentText)
                        Text("Forget Nothing doesn't collect, store or share any of your personal data. Your trips and lists stay on your iPhone. Destination search and trip weather ask Apple for places and forecasts, without your name or your own location. There are no accounts, ads, analytics or tracking.")
                            .font(.appBody)
                            .foregroundStyle(Theme.textPrimary)
                    }
                    .padding(Space.l + Space.xs)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.accentSoft, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                    ForEach(sections) { section in
                        VStack(alignment: .leading, spacing: Space.s) {
                            Text(section.title)
                                .font(.appSection)
                                .foregroundStyle(Theme.textPrimary)
                            ForEach(section.body, id: \.self) { paragraph in
                                Text(paragraph)
                                    .font(.appSubhead)
                                    .foregroundStyle(Theme.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: Space.s) {
                        Text("Contact")
                            .font(.appSection)
                            .foregroundStyle(Theme.textPrimary)
                        Text("Questions about privacy? Email \(Self.contactEmail)")
                            .font(.appSubhead)
                            .foregroundStyle(Theme.textSecondary)
                            .textSelection(.enabled)
                    }

                    Text("Last updated \(Self.lastUpdated)")
                        .font(.appCaption)
                        .foregroundStyle(Theme.textTertiary)
                }
                .padding(Space.l)
                .padding(.bottom, Space.xl)
                .frame(maxWidth: 680, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .background(Theme.background)
            .navigationTitle("Privacy Policy")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(Theme.textPrimary)
                }
            }
        }
        .tint(Theme.accentText)
        .presentationBackground(Theme.background)
    }
}
