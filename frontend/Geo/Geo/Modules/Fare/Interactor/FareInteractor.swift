import Foundation

class FareInteractor: FareInteractorInputProtocol {
    weak var presenter: FareInteractorOutputProtocol?
    
    private let mockVouchers = [
        Voucher(id: "v1", code: "GEOSAVE", description: "Rp 5.000 OFF on all rides", discountValue: 5000, applicableServiceIds: nil),
        Voucher(id: "v2", code: "XLPROMO", description: "Rp 12.000 OFF for GeoCar XL", discountValue: 12000, applicableServiceIds: ["xl"]),
        Voucher(id: "v3", code: "BIKE4U", description: "Rp 3.000 OFF for GeoBike", discountValue: 3000, applicableServiceIds: ["bike"])
    ]
    
    func fetchAvailableVouchers() {
        presenter?.didFetchVouchers(mockVouchers)
    }
    
    func fetchPrice(distanceKm: Double) {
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
        let services = generateOptions(baseFare: baseFare, voucher: voucher)
        presenter?.didCalculateDiscountedServices(services)
    }
    
    func saveBooking(source: String, destination: String, service: ServiceOption) {
        APIService.shared.saveTrip(source: source, destination: destination, fare: service.price, serviceType: service.title) { [weak self] result in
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
    
    func generateOptions(baseFare: Double, voucher: Voucher?) -> [ServiceOption] {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.currencyCode = "IDR"
        formatter.locale = Locale(identifier: "id_ID")
        formatter.maximumFractionDigits = 0
        
        let bikeBase = baseFare * 0.5
        let carBase = baseFare
        let xlBase = baseFare * 1.5
        
        return [
            createOption(id: "bike", title: "GeoBike", base: bikeBase, voucher: voucher, icon: "bicycle", formatter: formatter),
            createOption(id: "car", title: "GeoCar", base: carBase, voucher: voucher, icon: "car.fill", formatter: formatter),
            createOption(id: "xl", title: "GeoCar XL", base: xlBase, voucher: voucher, icon: "suv.side.fill", formatter: formatter)
        ]
    }
    
    private func createOption(id: String, title: String, base: Double, voucher: Voucher?, icon: String, formatter: NumberFormatter) -> ServiceOption {
        var discount: Double = 0
        
        // Eligibility check: nil applicableServiceIds means it applies to everything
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
            iconName: icon
        )
    }
}
