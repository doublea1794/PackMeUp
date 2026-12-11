import SwiftUI
import SwiftData

/// The Account tab: Pro status, the lists that feed new trips, categories, and app info.
struct AccountView: View {
    @Environment(Entitlements.self) private var entitlements
    @Query private var essentials: [EssentialItem]
    @Query(filter: #Predicate<SavedTripType> { $0.presetKey == nil }) private var savedTypes: [SavedTripType]
    @Query private var customCategories: [CustomCategory]
    @Query private var bags: [Bag]

    @State private var showingPaywall = false
    @State private var showingPrivacy = false

    private static let supportURL = URL(string: "https://doublea1794.github.io/PackMeUp/support.html")!

    var body: some View {
        List {
            PageTitle(text: "Account")

            Section {
                Button { showingPaywall = true } label: { proCard }
                    .buttonStyle(.plain)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }

            Section {
                NavigationLink(value: AccountRoute.essentials) {
                    AccountRow(symbol: "star", title: "Essentials",
                               subtitle: essentials.isEmpty
                                   ? "Items you always pack"
                                   : "\(essentials.count) item\(essentials.count == 1 ? "" : "s") offered for every new trip")
                }
                NavigationLink(value: AccountRoute.tripLists) {
                    AccountRow(symbol: "square.stack", title: "Trip lists", subtitle: tripListsSubtitle)
                }
            } header: {
                SectionLabel("Packing lists")
            }
            .listRowBackground(Theme.surface)

            Section {
                NavigationLink(value: AccountRoute.bags) {
                    AccountRow(symbol: BagKind.carryOn.symbol, title: "Bags",
                               subtitle: bags.isEmpty
                                   ? "The bags you travel with"
                                   : "\(bags.count) bag\(bags.count == 1 ? "" : "s")")
                }
                NavigationLink(value: AccountRoute.categories) {
                    AccountRow(symbol: "tag", title: "Categories",
                               subtitle: customCategories.isEmpty
                                   ? "Add your own"
                                   : "\(customCategories.count) of your own")
                }
            } header: {
                SectionLabel("Organize")
            }
            .listRowBackground(Theme.surface)

            Section {
                Button { showingPrivacy = true } label: {
                    AccountRow(symbol: "lock", title: "Privacy Policy")
                }
                .buttonStyle(.plain)
                Link(destination: Self.supportURL) {
                    AccountRow(symbol: "questionmark.circle", title: "Help & Support", trailingSymbol: "arrow.up.right")
                }
                .buttonStyle(.plain)
            } header: {
                SectionLabel("About")
            } footer: {
                Text(versionText)
                    .font(.appCaption)
                    .foregroundStyle(Theme.textTertiary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, Space.l)
            }
            .listRowBackground(Theme.surface)
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(Space.l)
        .pageBackground()
        .inlinePageTitle("Account")
        .navigationDestination(for: AccountRoute.self) { route in
            switch route {
            case .essentials: EssentialsView()
            case .tripLists: TripListsView()
            case .tripList(let list): TripListEditorView(list: list)
            case .bags: BagsView()
            case .categories: CategoriesView()
            }
        }
        .sheet(isPresented: $showingPaywall) { ProPaywallView() }
        .sheet(isPresented: $showingPrivacy) { PrivacyPolicyView() }
    }

    private var proCard: some View {
        HStack(spacing: Space.m) {
            Image(systemName: "sparkles")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Theme.onAccent)
                .frame(width: 44, height: 44)
                .background(Theme.accent, in: RoundedRectangle(cornerRadius: Radius.chip + 4, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Forget Nothing Pro")
                    .font(.appHeadline)
                    .foregroundStyle(Theme.textPrimary)
                Text(entitlements.isPro ? "Active. Thanks for your support." : "Unlimited trip types, and more on the way")
                    .font(.appCaption)
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer(minLength: 0)
            if entitlements.isPro {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(Theme.accentText)
            } else {
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.textTertiary)
            }
        }
        // Same inset as the rows below, so the icon lines up with theirs.
        .card(padding: CardRowMetrics.contentInset, fill: Theme.accentSoft, stroke: Theme.accentLine, lineWidth: 0.75)
        .contentShape(RoundedRectangle(cornerRadius: Radius.card))
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    private var tripListsSubtitle: String {
        let presets = "\(TripTemplate.allCases.count) presets"
        guard !savedTypes.isEmpty else { return presets }
        return "\(presets) · \(savedTypes.count) of your own"
    }

    private var versionText: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? ""
        return "Forget Nothing \(version)" + (build.isEmpty ? "" : " (\(build))")
    }
}

/// Icon, title and optional subtitle, for rows in Account and its sub-screens.
struct AccountRow: View {
    let symbol: String
    let title: String
    var subtitle: String?
    var trailingSymbol: String?

    var body: some View {
        HStack(spacing: Space.m) {
            CategoryChip(symbol: symbol, size: 32)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.appBody)
                    .foregroundStyle(Theme.textPrimary)
                if let subtitle {
                    Text(subtitle)
                        .font(.appCaption)
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            Spacer(minLength: 0)
            if let trailingSymbol {
                Image(systemName: trailingSymbol)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.textTertiary)
            }
        }
        .frame(minHeight: 48)
        .contentShape(Rectangle())
    }
}
