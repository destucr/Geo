import Foundation
import UIKit
import CoreLocation

class FarePresenter: FarePresenterProtocol {
    weak var view: FareViewProtocol?
    var interactor: FareInteractorInputProtocol?
    var router: FareRouterProtocol?
    
    private var availableServices: [ServiceOption] = []
    private var selectedIndex: Int = 1 // Default to GeoCar
    private var baseFare: Double = 0
    private var currentPickup: String = ""
    private var currentDropOff: String = ""
    private var currentDestination: String = ""
    private var selectedVoucher: Voucher?
    private var refinedCoordinate: CLLocationCoordinate2D?
    private var pendingDebounceWorkItem: DispatchWorkItem?
    private var lastCalculatedDistance: Double = 0 // For stability threshold
    
    func viewDidLoad() {}
    
    func didSelectDestination(_ destination: String, coordinate: CLLocationCoordinate2D) {
        currentDestination = destination
        self.refinedCoordinate = coordinate
        
        view?.showLoading(true)
        // Reset sheet to hidden/loading until suggestions are ready
        view?.updateSheetState(.hidden)
        interactor?.fetchSuggestions(for: coordinate)
    }
    
    func didTapSuggestedPoint(_ suggestion: DropOffSuggestion) {
        self.refinedCoordinate = suggestion.coordinate
        view?.updateDestinationAddress(suggestion.name)
        
        // Live update route and price for this gate
        view?.displayRoutePreview(to: suggestion.coordinate, shouldZoom: false)
    }
    
    func didTapEditLocation() {
        view?.resetUI()
    }
    
    func didUpdateDropOffLocation(coordinate: CLLocationCoordinate2D) {
        self.refinedCoordinate = coordinate
        pendingDebounceWorkItem?.cancel()
        
        let workItem = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            self.performDebouncedUpdate(coordinate: coordinate)
        }
        
        pendingDebounceWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: workItem)
    }
    
    private func performDebouncedUpdate(coordinate: CLLocationCoordinate2D) {
        let geocoder = CLGeocoder()
        let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        
        geocoder.reverseGeocodeLocation(location) { [weak self] placemarks, _ in
            guard let self = self, self.refinedCoordinate?.latitude == coordinate.latitude else { return }
            if let name = placemarks?.first?.name ?? placemarks?.first?.thoroughfare {
                self.view?.updateDestinationAddress(name)
            }
        }
        
        // Live update price while panning
        view?.displayRoutePreview(to: coordinate, shouldZoom: false)
    }
    
    func didConfirmLocation() {
        view?.showLocationRefinement(isVisible: false)
        view?.updateTopUI(isExpanded: true)
        view?.updateSheetState(.expanded)
    }
    
    // Called by View when MapKit route distance is ready
    func didCalculateRouteDistance(_ distanceKm: Double, pickupName: String, dropOffName: String) {
        // UX Enhancement: Price Stability
        // Round distance to nearest 0.1km (100 meters)
        let normalizedDistance = (distanceKm * 10).rounded() / 10.0
        
        // Only fetch new price if distance change is significant (> 100m)
        guard normalizedDistance != lastCalculatedDistance else { return }
        
        self.lastCalculatedDistance = normalizedDistance
        self.currentPickup = pickupName
        self.currentDropOff = dropOffName
        interactor?.fetchPrice(distanceKm: normalizedDistance, pickupName: pickupName, dropOffName: dropOffName)
    }
    
    func didSelectService(at index: Int) {
        selectedIndex = index
        view?.updateSelection(at: index)
        updateVoucherMessage()
    }
    
    func didTapVoucherButton() {
        interactor?.fetchAvailableVouchers()
    }
    
    func didSelectVoucher(_ voucher: Voucher?) {
        self.selectedVoucher = voucher
        if let voucher = voucher, let applicableIds = voucher.applicableServiceIds {
            let currentService = availableServices[selectedIndex]
            if !applicableIds.contains(currentService.id) {
                if let firstEligibleIndex = availableServices.firstIndex(where: { applicableIds.contains($0.id) }) {
                    selectedIndex = firstEligibleIndex
                    view?.updateSelection(at: selectedIndex)
                }
            }
        }
        interactor?.applyVoucher(voucher, to: baseFare)
    }
    
    private func updateVoucherMessage() {
        guard let voucher = selectedVoucher, selectedIndex < availableServices.count else {
            view?.updateVoucherState(isApplied: false, message: nil, currentVoucher: nil)
            return
        }
        
        let currentService = availableServices[selectedIndex]
        if currentService.discountAmount > 0 {
            view?.updateVoucherState(isApplied: true, message: "🎉 You saved Rp \(Int(currentService.discountAmount)) on this ride", currentVoucher: voucher)
        } else {
            view?.updateVoucherState(isApplied: true, message: "⚠️ Promo not valid for \(currentService.title)", currentVoucher: voucher)
        }
    }
    
    func didTapBook() {
        guard selectedIndex < availableServices.count else { return }
        view?.showLoading(true)
        interactor?.saveBooking(source: "Current Location", destination: currentDestination, service: availableServices[selectedIndex])
    }
    
    func getAvailableServices() -> [ServiceOption] { return availableServices }
    func getSelectedIndex() -> Int { return selectedIndex }
}

extension FarePresenter: FareInteractorOutputProtocol {
    func didFetchFare(_ baseFare: Double) {
        self.baseFare = baseFare
        self.availableServices = interactor?.generateOptions(baseFare: baseFare, voucher: selectedVoucher, pickup: currentPickup, dropoff: currentDropOff) ?? []
        view?.showLoading(false)
        view?.showAvailableServices(availableServices)
        
        // Sync selection immediately
        if selectedIndex < availableServices.count {
            view?.updateSelection(at: selectedIndex)
        }
    }
    
    func didFetchVouchers(_ vouchers: [Voucher]) {
        view?.showVoucherList(vouchers)
    }
    
    func didFetchSuggestions(_ points: [DropOffSuggestion]) {
        view?.showLoading(false)
        view?.showSuggestedDropOffs(points)
        view?.showLocationRefinement(isVisible: true)
        
        // Trigger initial route/price preview immediately for the POI
        if let first = points.first {
            didTapSuggestedPoint(first)
        } else if let coord = refinedCoordinate {
            view?.displayRoutePreview(to: coord, shouldZoom: true)
        }
    }
    
    func didCalculateDiscountedServices(_ services: [ServiceOption]) {
        self.availableServices = services
        view?.showAvailableServices(services)
        if selectedIndex < availableServices.count {
            view?.updateSelection(at: selectedIndex)
        }
        updateVoucherMessage()
    }
    
    func didSaveBookingSuccess(serviceTitle: String) {
        view?.showLoading(false)
        // Ensure everything is dismissed when the user confirms the success alert
        let okAction = UIAlertAction(title: "OK", style: .default) { [weak self] _ in
            self?.view?.resetUI()
        }
        router?.showAlert(title: "Booking Confirmed", message: "Your \(serviceTitle) is on the way!", actions: [okAction])
    }
    
    func didFailWithError(_ message: String) {
        view?.showLoading(false)
        router?.showAlert(title: "Error", message: message, actions: [UIAlertAction(title: "OK", style: .default)])
    }
}
