import Foundation
import StoreKit

// MARK: - In-App Purchase Manager (StoreKit 2)
// App Store Connect'te "com.kaptanmemo.removeads" product ID'sini ekleyin.
// Tip: Non-Consumable, $0.99

@MainActor
final class IAPManager {

    static let shared = IAPManager()

    /// App Store Connect'teki ürün kimliği
    static let productID = "com.kaptanmemo.removeads"

    // MARK: - Purchase Bonus Constants
    static let bonusLivesPerLevel    = 2
    static let bonusAmmoPerLevel     = 50   // torpedo + roket ayrı ayrı

    // MARK: - Persisted State
    private let purchasedKey = "iap.removeads.purchased"

    var hasPurchased: Bool {
        get { UserDefaults.standard.bool(forKey: purchasedKey) }
        set {
            UserDefaults.standard.set(newValue, forKey: purchasedKey)
            UserDefaults.standard.synchronize()
        }
    }

    private(set) var product: Product?
    private(set) var isPurchasing = false

    private init() {}

    // MARK: - Load Product from App Store

    func loadProduct() async {
        do {
            let products = try await Product.products(for: [IAPManager.productID])
            self.product = products.first
        } catch {
            print("[IAP] loadProduct hata: \(error)")
        }
    }

    // MARK: - Purchase

    /// Satın alma başlatır. true → başarılı, false → iptal/beklemede, throws → hata
    func purchase() async throws -> Bool {
        guard let product else { return false }
        guard !isPurchasing else { return false }
        isPurchasing = true
        defer { isPurchasing = false }

        let result = try await product.purchase()
        switch result {
        case .success(let verification):
            let transaction = try checkVerified(verification)
            hasPurchased = true
            await transaction.finish()
            return true
        case .userCancelled:
            return false
        case .pending:
            return false
        @unknown default:
            return false
        }
    }

    // MARK: - Restore

    func restorePurchases() async -> Bool {
        var restored = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let transaction) = result,
               transaction.productID == IAPManager.productID,
               transaction.revocationDate == nil {
                hasPurchased = true
                await transaction.finish()
                restored = true
            }
        }
        return restored
    }

    // MARK: - Formatted Price

    var priceString: String {
        guard let product else { return "$0.99" }
        return product.displayPrice
    }

    // MARK: - Private

    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .verified(let value):    return value
        case .unverified(_, let err): throw err
        }
    }
}
