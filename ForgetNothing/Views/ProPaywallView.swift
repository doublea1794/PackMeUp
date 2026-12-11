import SwiftUI
import StoreKit

/// Sheet that sells Forget Nothing Pro. Prices and periods come from StoreKit, never hard-coded.
struct ProPaywallView: View {
    @Environment(Entitlements.self) private var entitlements
    @Environment(\.dismiss) private var dismiss
    @State private var showingPrivacy = false
    @State private var selectedID: Product.ID?

    /// What Pro includes in this build. Anything not built yet goes in `comingSoon`, never here.
    private let features: [(symbol: String, title: String, detail: String)] = [
        ("square.stack", "Unlimited saved trip types",
         "Turn any trip into a reusable list of your own. The free version keeps one."),
        ("airplane", "Airline bag check",
         "Pick your airline and see which of your bags will cost extra."),
    ]

    /// Planned Pro features, shown apart from `features` and labelled as not in the app yet, so
    /// the paywall never suggests they come with the subscription today.
    private let comingSoon: [(symbol: String, title: String)] = [
        ("wand.and.stars", "Smarter suggestions from your destination, plans and trip length"),
        ("powerplug", "Destination essentials: plug type, voltage and passport reminders"),
        ("envelope", "Make a trip from a booking email"),
        ("cloud.sun.rain", "Alerts when the forecast changes"),
        ("person.2", "Share a trip and pack together"),
        ("arrow.uturn.backward", "After-trip review of what you didn't use"),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Space.xl) {
                    header
                    VStack(spacing: Space.m) {
                        ForEach(features, id: \.title) { feature in
                            featureRow(feature)
                        }
                    }
                    purchaseSection
                    comingSoonSection
                    legal
                }
                .padding(.horizontal, Space.l)
                .padding(.vertical, Space.xl)
            }
            .background(Theme.background)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .alert("Something went wrong", isPresented: hasError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(entitlements.errorMessage ?? "")
            }
        }
        .task { await entitlements.loadProducts() }
    }

    private var header: some View {
        VStack(spacing: Space.m) {
            Image(systemName: "sparkles")
                .font(.system(size: 28, weight: .medium))
                .foregroundStyle(Theme.accentText)
                .frame(width: 64, height: 64)
                .background(Theme.accentSoft, in: Circle())
                .accessibilityHidden(true)
            Text("Forget Nothing Pro")
                .font(.inter(28, .bold, relativeTo: .largeTitle))
                .foregroundStyle(Theme.textPrimary)
            Text("Pack smarter for every trip.")
                .font(.appSubhead)
                .foregroundStyle(Theme.textSecondary)
        }
        .multilineTextAlignment(.center)
    }

    private func featureRow(_ feature: (symbol: String, title: String, detail: String)) -> some View {
        HStack(alignment: .top, spacing: Space.m) {
            CategoryChip(symbol: feature.symbol, size: 36)
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(feature.title)
                    .font(.appHeadline)
                    .foregroundStyle(Theme.textPrimary)
                Text(feature.detail)
                    .font(.appSubhead)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .card()
        .accessibilityElement(children: .combine)
    }

    private var comingSoonSection: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            VStack(alignment: .leading, spacing: Space.xs) {
                SectionLabel("Coming to Pro")
                Text("We're working on these. They aren't in the app yet.")
                    .font(.appCaption)
                    .foregroundStyle(Theme.textSecondary)
            }
            ForEach(comingSoon, id: \.title) { item in
                HStack(alignment: .firstTextBaseline, spacing: Space.m) {
                    Image(systemName: item.symbol)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Theme.textTertiary)
                        .frame(width: 20)
                        .accessibilityHidden(true)
                    Text(item.title)
                        .font(.appSubhead)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Space.xs)
    }

    @ViewBuilder
    private var purchaseSection: some View {
        VStack(spacing: Space.m) {
            if entitlements.isPro {
                Label("You have Pro. Thank you!", systemImage: "checkmark.circle.fill")
                    .font(.appHeadline)
                    .foregroundStyle(Theme.accentText)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(Theme.accentSoft, in: Capsule())
            } else if let product = selectedProduct {
                VStack(spacing: Space.s) {
                    ForEach(entitlements.products, id: \.id) { option in
                        planOption(option)
                    }
                }
                Button {
                    Task { await entitlements.purchase(product) }
                } label: {
                    Group {
                        if entitlements.isPurchasing {
                            ProgressView().tint(Theme.onAccent)
                        } else if let trial = trialText(product) {
                            Text("Start \(trial)")
                        } else {
                            Text("Subscribe for \(product.displayPrice) \(periodText(product))")
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(entitlements.isPurchasing)
                if trialText(product) != nil {
                    // Review requires the price after the trial to be as clear as the trial itself.
                    Text("Then \(product.displayPrice) \(periodText(product)). Cancel anytime before the trial ends and you won't be charged.")
                        .font(.appSubhead)
                        .foregroundStyle(Theme.textSecondary)
                        .multilineTextAlignment(.center)
                }
            } else if entitlements.isLoadingProducts {
                ProgressView().frame(minHeight: 50)
            } else {
                Text("Pro isn't available right now.")
                    .font(.appSubhead)
                    .foregroundStyle(Theme.textSecondary)
                    .frame(minHeight: 50)
            }

            Button("Restore Purchases") {
                Task { await entitlements.restore() }
            }
            .buttonStyle(SoftButtonStyle())
        }
    }

    private var legal: some View {
        VStack(spacing: Space.s) {
            Text("Renews automatically unless cancelled at least 24 hours before the end of the period. Manage or cancel in Settings.")
                .font(.appCaption)
                .foregroundStyle(Theme.textTertiary)
                .multilineTextAlignment(.center)
            HStack(spacing: Space.l) {
                Link("Terms of Use", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                Button("Privacy Policy") { showingPrivacy = true }
            }
            .font(.appCaption)
            .sheet(isPresented: $showingPrivacy) { PrivacyPolicyView() }
        }
    }

    /// The plan the user picked, defaulting to the yearly plan (the longest period).
    private var selectedProduct: Product? {
        entitlements.products.first { $0.id == selectedID }
            ?? entitlements.products.max { months($0) < months($1) }
    }

    private func planOption(_ product: Product) -> some View {
        let isSelected = product.id == selectedProduct?.id
        return Button {
            selectedID = product.id
        } label: {
            HStack(spacing: Space.m) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(isSelected ? Theme.accentText : Theme.textTertiary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(months(product) >= 12 ? "Yearly" : "Monthly")
                        .font(.appHeadline)
                        .foregroundStyle(Theme.textPrimary)
                    Text(trialText(product).map { "\($0), then \(product.displayPrice) \(periodText(product))" }
                         ?? "\(product.displayPrice) \(periodText(product))")
                        .font(.appSubhead)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if let savings = savingsPercent(product) {
                    Text("Save \(savings)%")
                        .font(.appCaption)
                        .foregroundStyle(Theme.accentText)
                        .padding(.horizontal, Space.s)
                        .padding(.vertical, Space.xs)
                        .background(Theme.accentSoft, in: Capsule())
                }
            }
            .card(stroke: isSelected ? Theme.accent : Theme.border)
            .contentShape(RoundedRectangle(cornerRadius: Radius.card))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// Billing period length in months (0 for non-subscriptions).
    private func months(_ product: Product) -> Int {
        guard let period = product.subscription?.subscriptionPeriod else { return 0 }
        return switch period.unit {
        case .year: period.value * 12
        case .month: period.value
        default: 0
        }
    }

    /// How much a longer plan saves against paying the shortest plan's price for the same months.
    private func savingsPercent(_ product: Product) -> Int? {
        let length = months(product)
        guard let shortest = entitlements.products.filter({ months($0) > 0 }).min(by: { months($0) < months($1) }),
              length > months(shortest) else { return nil }
        let fullPrice = shortest.price / Decimal(months(shortest)) * Decimal(length)
        guard fullPrice > 0 else { return nil }
        let saved = NSDecimalNumber(decimal: (fullPrice - product.price) / fullPrice * 100).doubleValue
        return saved >= 1 ? Int(saved.rounded(.down)) : nil
    }

    /// "1-week free trial" when the product has a free-trial offer this Apple ID can still use.
    private func trialText(_ product: Product) -> String? {
        guard entitlements.isEligibleForTrial,
              let offer = product.subscription?.introductoryOffer,
              offer.paymentMode == .freeTrial else { return nil }
        return "\(durationText(offer.period)) free trial"
    }

    /// "1-week", "3-day", "1-month" style phrase for an offer period.
    private func durationText(_ period: Product.SubscriptionPeriod) -> String {
        let unit = switch period.unit {
        case .day: "day"
        case .week: "week"
        case .month: "month"
        case .year: "year"
        @unknown default: "period"
        }
        return "\(period.value)-\(unit)"
    }

    private func periodText(_ product: Product) -> String {
        guard let period = product.subscription?.subscriptionPeriod else { return "" }
        let unit = switch period.unit {
        case .day: "day"
        case .week: "week"
        case .month: "month"
        case .year: "year"
        @unknown default: "period"
        }
        return period.value == 1 ? "per \(unit)" : "every \(period.value) \(unit)s"
    }

    private var hasError: Binding<Bool> {
        Binding(get: { entitlements.errorMessage != nil },
                set: { if !$0 { entitlements.errorMessage = nil } })
    }
}

#Preview {
    ProPaywallView()
        .environment(Entitlements())
}
