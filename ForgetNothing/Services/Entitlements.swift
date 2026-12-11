import Foundation
import Observation
import StoreKit

/// Loads Forget Nothing Pro products, handles purchase and restore, and exposes `isPro`.
///
/// `isPro` is derived from StoreKit's verified current entitlements, so it survives
/// reinstalls and stays correct after renewals, refunds, and expirations.
/// It gates saving more than one trip type (see SavedTripType.freeLimit and docs/pro-tier.md).
@MainActor
@Observable
final class Entitlements {
    /// Must match the product IDs in ForgetNothing.storekit and App Store Connect.
    static let productIDs: Set<String> = [
        "com.mrcw3m4auz.packmeup.pro.monthly",
        "com.mrcw3m4auz.packmeup.pro.yearly",
    ]

    private(set) var products: [Product] = []
    private(set) var isPro = false
    private(set) var isLoadingProducts = false
    private(set) var isPurchasing = false
    /// Whether this Apple ID can still get the introductory offer (free trial).
    /// Apple allows one per subscription group, so anyone who has subscribed before is not eligible.
    private(set) var isEligibleForTrial = false
    /// A user-facing message for the last failed load, purchase, or restore.
    var errorMessage: String?

    @ObservationIgnored private var updatesTask: Task<Void, Never>?

    init() {
        // Renewals, refunds, Ask to Buy approvals, and purchases made on other devices arrive here.
        updatesTask = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let transaction) = result {
                    await transaction.finish()
                }
                await self?.refreshEntitlements()
            }
        }
    }

    func loadProducts() async {
        guard products.isEmpty, !isLoadingProducts else { return }
        isLoadingProducts = true
        defer { isLoadingProducts = false }
        do {
            products = try await Product.products(for: Self.productIDs).sorted { $0.price < $1.price }
            if products.isEmpty { errorMessage = "Pro isn't available right now." }
            await refreshTrialEligibility()
        } catch {
            errorMessage = "Couldn't reach the App Store. Check your connection and try again."
        }
    }

    func purchase(_ product: Product) async {
        isPurchasing = true
        defer { isPurchasing = false }
        do {
            switch try await product.purchase() {
            case .success(.verified(let transaction)):
                await transaction.finish()
                await refreshEntitlements()
                await refreshTrialEligibility()
            case .success(.unverified):
                errorMessage = "The purchase couldn't be verified."
            case .pending, .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            errorMessage = "The purchase didn't go through. Please try again."
        }
    }

    func restore() async {
        do {
            try await AppStore.sync()
        } catch {
            errorMessage = "Couldn't restore purchases. Please try again."
        }
        await refreshEntitlements()
        if !isPro && errorMessage == nil {
            errorMessage = "No Pro purchase found for this Apple ID."
        }
    }

    func refreshTrialEligibility() async {
        guard let groupID = products.first?.subscription?.subscriptionGroupID else { return }
        isEligibleForTrial = await Product.SubscriptionInfo.isEligibleForIntroOffer(for: groupID)
    }

    func refreshEntitlements() async {
        var hasPro = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               Self.productIDs.contains(transaction.productID),
               transaction.revocationDate == nil {
                hasPro = true
            }
        }
        #if DEBUG
        // Launch with `-demoPro` to try Pro features in the simulator without a purchase.
        if CommandLine.arguments.contains("-demoPro") { hasPro = true }
        #endif
        isPro = hasPro
    }
}
