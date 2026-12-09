import Foundation

/// The fixed set of groups a packing item can belong to.
enum ItemCategory: String, CaseIterable, Identifiable, Codable {
    case clothes, toiletries, tech, documents, other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .clothes: "Clothes"
        case .toiletries: "Toiletries"
        case .tech: "Tech"
        case .documents: "Documents"
        case .other: "Other"
        }
    }

    var symbol: String {
        switch self {
        case .clothes: "tshirt"
        case .toiletries: "drop"
        case .tech: "bolt"
        case .documents: "doc.text"
        case .other: "shippingbox"
        }
    }
}
