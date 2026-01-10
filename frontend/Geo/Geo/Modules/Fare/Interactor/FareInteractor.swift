import Foundation
import CoreLocation

class FareInteractor: FareInteractorInputProtocol {
    weak var presenter: FareInteractorOutputProtocol?
    
    private let mockVouchers = [
        Voucher(id: "v1", code: "GEOSAVE", description: "Rp 5.000 OFF on all rides", discountValue: 5000, applicableServiceIds: nil),
        Voucher(id: "v2", code: "XLPROMO", description: "Rp 12.000 OFF for GeoCar XL", discountValue: 12000, applicableServiceIds: ["xl"]),
        Voucher(id: "v3", code: "BIKE4U", description: "Rp 3.000 OFF for GeoBike", discountValue: 3000, applicableServiceIds: ["bike"])
    ]
    
    private var currentPickup: String = ""
    private var currentDropOff: String = ""
    
    func fetchAvailableVouchers() {
        presenter?.didFetchVouchers(mockVouchers)
    }
    
    func fetchSuggestions(for coordinate: CLLocationCoordinate2D) {
        // Mock realistic points around the destination (e.g. Gates, Entrances)
        let suggestions = [
            DropOffSuggestion(id: "s1", name: "Main Entrance", coordinate: CLLocationCoordinate2D(latitude: coordinate.latitude + 0.0005, longitude: coordinate.longitude + 0.0005)),
            DropOffSuggestion(id: "s2", name: "Side Gate", coordinate: CLLocationCoordinate2D(latitude: coordinate.latitude - 0.0005, longitude: coordinate.longitude - 0.0005)),
            DropOffSuggestion(id: "s3", name: "Drop-off Zone", coordinate: CLLocationCoordinate2D(latitude: coordinate.latitude + 0.0002, longitude: coordinate.longitude - 0.0003))
        ]
        presenter?.didFetchSuggestions(suggestions)
    }
    
    func fetchPrice(distanceKm: Double, pickupName: String, dropOffName: String) {
        self.currentPickup = pickupName
        self.currentDropOff = dropOffName
        
        APIService.shared.calculateFare(distanceKm: distanceKm) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success(let fare):
                    self?.presenter?.didFetchFare(fare)
                case .failure(let error):
                    self?.presenter?.didFailWithError(error.localizedDescription)
                }
            }
        }
    }
    
    func applyVoucher(_ voucher: Voucher?, to baseFare: Double) {
        let services = generateOptions(baseFare: baseFare, voucher: voucher, pickup: currentPickup, dropoff: currentDropOff)
        DispatchQueue.main.async {
            self.presenter?.didCalculateDiscountedServices(services)
        }
    }
    
    func saveBooking(source: String, destination: String, service: ServiceOption) {
        let finalSource = service.pickupName ?? source
        let finalDest = service.dropOffName ?? destination
        
        APIService.shared.saveTrip(source: finalSource, destination: finalDest, fare: service.price, serviceType: service.title) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success:
                    self?.presenter?.didSaveBookingSuccess(serviceTitle: service.title)
                case .failure(let error):
                    self?.presenter?.didFailWithError(error.localizedDescription)
                }
            }
        }
    }
    
    func generateOptions(baseFare: Double, voucher: Voucher?, pickup: String?, dropoff: String?) -> [ServiceOption] {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "IDR"
        formatter.locale = Locale(identifier: "id_ID")
        formatter.maximumFractionDigits = 0
        
        let bikeBase = baseFare * 0.5
        let carBase = baseFare
        let xlBase = baseFare * 1.5
        
        return [
            createOption(id: "bike", title: "GeoBike", base: bikeBase, voucher: voucher, icon: "bicycle", formatter: formatter, pickup: pickup, dropoff: dropoff),
            createOption(id: "car", title: "GeoCar", base: carBase, voucher: voucher, icon: "car.fill", formatter: formatter, pickup: pickup, dropoff: dropoff),
            createOption(id: "xl", title: "GeoCar XL", base: xlBase, voucher: voucher, icon: "suv.side.fill", formatter: formatter, pickup: pickup, dropoff: dropoff)
        ]
    }
    
    private func createOption(id: String, title: String, base: Double, voucher: Voucher?, icon: String, formatter: NumberFormatter, pickup: String?, dropoff: String?) -> ServiceOption {
        var discount: Double = 0
        
        if let v = voucher {
            if v.applicableServiceIds == nil || v.applicableServiceIds?.contains(id) == true {
                discount = v.discountValue
            }
        }
        
        let finalPrice = max(base - discount, 2000)
        
        return ServiceOption(
            id: id,
            title: title,
            price: finalPrice,
            originalPrice: base,
            discountAmount: discount,
            formattedPrice: formatter.string(from: NSNumber(value: finalPrice)) ?? "",
            formattedOriginalPrice: discount > 0 ? formatter.string(from: NSNumber(value: base)) : nil,
            iconName: icon,
            pickupName: pickup,
            dropOffName: dropoff
        )
    }
}
