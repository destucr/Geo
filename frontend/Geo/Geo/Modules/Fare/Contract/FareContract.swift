import UIKit
import MapKit

// MARK: - View
enum SheetState {
    case hidden
    case collapsed // Minimal view with price
    case expanded  // Full service list
}

protocol FareViewProtocol: AnyObject {
    var presenter: FarePresenterProtocol? { get set }
    
    // UI Updates
    func showAvailableServices(_ services: [ServiceOption])
    func updateSelection(at index: Int)
    func showLoading(_ isLoading: Bool)
    func updateVoucherState(isApplied: Bool, message: String?, currentVoucher: Voucher?)
    func showVoucherList(_ vouchers: [Voucher])
    func showSuggestedDropOffs(_ points: [DropOffSuggestion])
    func updateTopUI(isExpanded: Bool)
    func showLocationRefinement(isVisible: Bool)
    func updateDestinationAddress(_ address: String)
    func displayRoutePreview(to coordinate: CLLocationCoordinate2D, shouldZoom: Bool)
    func updateSheetState(_ state: SheetState) // Added for revamp
    func resetUI()
}

// MARK: - Presenter
protocol FarePresenterProtocol: AnyObject {
    var view: FareViewProtocol? { get set }
    var interactor: FareInteractorInputProtocol? { get set }
    var router: FareRouterProtocol? { get set }
    
    // View -> Presenter
    func viewDidLoad()
    func didSelectDestination(_ destination: String, coordinate: CLLocationCoordinate2D)
    func didTapSuggestedPoint(_ suggestion: DropOffSuggestion)
    func didUpdateDropOffLocation(coordinate: CLLocationCoordinate2D)
    func didConfirmLocation()
    func didTapEditLocation() // Added for back flow
    func didSelectService(at index: Int)
    func didTapVoucherButton()
    func didSelectVoucher(_ voucher: Voucher?)
    func didTapBook()
    
    // Data access helpers
    func getAvailableServices() -> [ServiceOption]
    func getSelectedIndex() -> Int
    func didCalculateRouteDistance(_ distanceKm: Double, pickupName: String, dropOffName: String)
    func didFailWithError(_ message: String)
}

// MARK: - Interactor
// Presenter -> Interactor
protocol FareInteractorInputProtocol: AnyObject {
    var presenter: FareInteractorOutputProtocol? { get set }
    
    func fetchPrice(distanceKm: Double, pickupName: String, dropOffName: String)
    func fetchAvailableVouchers()
    func fetchSuggestions(for coordinate: CLLocationCoordinate2D) // Added for UX
    func applyVoucher(_ voucher: Voucher?, to baseFare: Double)
    func saveBooking(source: String, destination: String, service: ServiceOption)
    
    func generateOptions(baseFare: Double, voucher: Voucher?, pickup: String?, dropoff: String?) -> [ServiceOption]
}

// Interactor -> Presenter
protocol FareInteractorOutputProtocol: AnyObject {
    func didFetchFare(_ baseFare: Double)
    func didFetchVouchers(_ vouchers: [Voucher])
    func didFetchSuggestions(_ points: [DropOffSuggestion])
    func didCalculateDiscountedServices(_ services: [ServiceOption])
    func didSaveBookingSuccess(serviceTitle: String)
    func didFailWithError(_ message: String)
}

// MARK: - Router
protocol FareRouterProtocol: AnyObject {
    static func createModule() -> UIViewController
    func showAlert(title: String, message: String, actions: [UIAlertAction])
}
