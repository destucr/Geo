import Foundation
import CoreLocation

// MARK: - App Models
struct ServiceOption: Sendable {
    let id: String
    let title: String
    let price: Double
    let originalPrice: Double?
    let discountAmount: Double
    let formattedPrice: String
    let formattedOriginalPrice: String?
    let iconName: String
    let pickupName: String? // Added for precise locations
    let dropOffName: String? // Added for precise locations
}

struct Voucher: Sendable {
    let id: String
    let code: String
    let description: String
    let discountValue: Double
    let applicableServiceIds: [String]? // nil means all services
}

struct DropOffSuggestion: Sendable {
    let id: String
    let name: String
    let coordinate: CLLocationCoordinate2D
}

// MARK: - API Response Models
// Using nonisolated to break implicit MainActor links in Swift 6
struct FareResponse: Sendable {
    let fareRupiah: Double
}

extension FareResponse: Codable {
    enum CodingKeys: String, CodingKey {
        case fareRupiah = "fare_rupiah"
    }
}

struct TripRequest: Sendable {
    let source: String
    let destination: String
    let fare: Double
    let serviceType: String
}

extension TripRequest: Codable {
    enum CodingKeys: String, CodingKey {
        case source
        case destination
        case fare
        case serviceType = "service_type"
    }
}

struct LogRequest: Sendable {
    let message: String
    let level: String
}

extension LogRequest: Codable {
    enum CodingKeys: String, CodingKey {
        case message
        case level
    }
}
