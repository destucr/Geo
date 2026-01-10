@preconcurrency import Foundation
import Alamofire
import os.log

// MARK: - API Errors
enum APIError: Error {
    case invalidURL
    case invalidResponse
    case missingConfiguration
    case invalidStatusCode(Int)
    case decodingError
    case networkError(Error)
    
    var localizedDescription: String {
        switch self {
        case .invalidURL: return "Invalid URL configuration"
        case .invalidResponse: return "Invalid response from server"
        case .missingConfiguration: return "Backend URL not configured"
        case .invalidStatusCode(let code): return "Error code: \(code)"
        case .decodingError: return "Decoding error"
        case .networkError(let error): return error.localizedDescription
        }
    }
}

// MARK: - API Service
final class APIService {
    static let shared = APIService()
    private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "Geo", category: "Network")
    
    private let session: Session
    
    private init() {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 30
        self.session = Session(configuration: configuration)
    }
    
    private var baseURL: String {
        return (Bundle.main.object(forInfoDictionaryKey: "BackendBaseURL") as? String) ?? ""
    }
    
    // MARK: - Public Methods
    
    func calculateFare(distanceKm: Double, completion: @escaping @Sendable (Result<Double, Error>) -> Void) {
        let urlString = "\(baseURL)/calculate-fare"
        guard let url = URL(string: urlString) else { return }
        
        let parameters: [String: Any] = ["distance_km": distanceKm]
        
        session.request(url, method: .post, parameters: parameters, encoding: JSONEncoding.default)
            .validate(statusCode: 200..<300)
            .responseData(queue: .global()) { [weak self] response in
                switch response.result {
                case .success(let data):
                    do {
                        let decoder = JSONDecoder()
                        let fareResponse = try decoder.decode(FareResponse.self, from: data)
                        completion(.success(fareResponse.fareRupiah))
                    } catch {
                        self?.logError(error, context: "calculateFare decoding")
                        completion(.failure(APIError.decodingError))
                    }
                case .failure(let error):
                    self?.logError(error, context: "calculateFare network")
                    completion(.failure(error))
                }
            }
    }
    
    func saveTrip(source: String, destination: String, fare: Double, serviceType: String, completion: @escaping @Sendable (Result<Void, Error>) -> Void) {
        let urlString = "\(baseURL)/save-trip"
        guard let url = URL(string: urlString) else { return }
        
        let parameters: [String: Any] = [
            "source": source,
            "destination": destination,
            "fare": fare,
            "service_type": serviceType
        ]
        
        session.request(url, method: .post, parameters: parameters, encoding: JSONEncoding.default)
            .validate(statusCode: 200..<300)
            .response(queue: .global()) { [weak self] response in
                if let error = response.error {
                    self?.logError(error, context: "saveTrip network")
                    completion(.failure(error))
                } else {
                    completion(.success(()))
                }
            }
    }
    
    func logError(_ error: Error, context: String) {
        let message = "[\(context)] Error: \(error.localizedDescription) - Details: \(String(describing: error))"
        
        // 1. Local Console Logging (Searchable in Xcode Console/Console.app)
        logger.error("\(message, privacy: .public)")
        
        // 2. Remote Logging to Backend
        let urlString = "\(baseURL)/log"
        guard let url = URL(string: urlString) else { return }
        let parameters: [String: String] = ["message": message, "level": "ERROR"]
        
        AF.request(url, method: .post, parameters: parameters, encoding: JSONEncoding.default)
            .response(queue: .global()) { _ in }
    }
}

// MARK: - Convenience Extensions
extension APIService {
    @available(iOS 13.0, *)
    func calculateFare(distanceKm: Double) async throws -> Double {
        try await withCheckedThrowingContinuation { continuation in
            calculateFare(distanceKm: distanceKm) { result in
                continuation.resume(with: result)
            }
        }
    }
    
    @available(iOS 13.0, *)
    func saveTrip(source: String, destination: String, fare: Double, serviceType: String) async throws {
        try await withCheckedThrowingContinuation { continuation in
            saveTrip(source: source, destination: destination, fare: fare, serviceType: serviceType) { result in
                continuation.resume(with: result)
            }
        }
    }
}
