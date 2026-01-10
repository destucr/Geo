import UIKit
import MapKit

// MARK: - View
protocol FareViewProtocol: AnyObject {
    var presenter: FarePresenterProtocol? { get set }
    
    // UI Updates
    func showAvailableServices(_ services: [ServiceOption])
    func updateSelection(at index: Int)
    func showLoading(_ isLoading: Bool)
    func updateVoucherState(isApplied: Bool, message: String?, currentVoucher: Voucher?)
    func showVoucherList(_ vouchers: [Voucher])
    func updateTopUI(isExpanded: Bool)
    func resetUI()
}

// MARK: - Presenter
protocol FarePresenterProtocol: AnyObject {
    var view: FareViewProtocol? { get set }
    var interactor: FareInteractorInputProtocol? { get set }
    var router: FareRouterProtocol? { get set }
    
    // View -> Presenter
    func viewDidLoad()
    func didSelectDestination(_ destination: String)
    func didSelectService(at index: Int)
    func didTapVoucherButton()
    func didSelectVoucher(_ voucher: Voucher?)
    func didTapBook()
    
    // Data access helpers
    func getAvailableServices() -> [ServiceOption]
    func didCalculateRouteDistance(_ distanceKm: Double)
    func didFailWithError(_ message: String)
}

// MARK: - Interactor
// Presenter -> Interactor
protocol FareInteractorInputProtocol: AnyObject {
    var presenter: FareInteractorOutputProtocol? { get set }
    
    func fetchPrice(distanceKm: Double)
    func fetchAvailableVouchers()
    func applyVoucher(_ voucher: Voucher?, to baseFare: Double)
    func saveBooking(source: String, destination: String, service: ServiceOption)
    
    func generateOptions(baseFare: Double, voucher: Voucher?) -> [ServiceOption]
}

// Interactor -> Presenter
protocol FareInteractorOutputProtocol: AnyObject {
    func didFetchFare(_ baseFare: Double)
    func didFetchVouchers(_ vouchers: [Voucher])
    func didCalculateDiscountedServices(_ services: [ServiceOption])
    func didSaveBookingSuccess(serviceTitle: String)
    func didFailWithError(_ message: String)
}

// MARK: - Router
protocol FareRouterProtocol: AnyObject {
    static func createModule() -> UIViewController
    func showAlert(title: String, message: String, actions: [UIAlertAction])
}
