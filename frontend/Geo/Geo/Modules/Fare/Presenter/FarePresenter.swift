import Foundation
import UIKit

class FarePresenter: FarePresenterProtocol {
    weak var view: FareViewProtocol?
    var interactor: FareInteractorInputProtocol?
    var router: FareRouterProtocol?
    
    private var availableServices: [ServiceOption] = []
    private var selectedIndex: Int = 1 // Default to GeoCar
    private var baseFare: Double = 0
    private var currentDestination: String = ""
    private var selectedVoucher: Voucher?
    
    func viewDidLoad() {}
    
    func didSelectDestination(_ destination: String) {
        currentDestination = destination
        view?.updateTopUI(isExpanded: true)
        view?.showLoading(true)
    }
    
    func didCalculateRouteDistance(_ distanceKm: Double) {
        interactor?.fetchPrice(distanceKm: distanceKm)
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
    
    func getAvailableServices() -> [ServiceOption] {
        return availableServices
    }
}

extension FarePresenter: FareInteractorOutputProtocol {
    func didFetchFare(_ baseFare: Double) {
        self.baseFare = baseFare
        self.selectedVoucher = nil // Clear voucher on new search
        self.availableServices = interactor?.generateOptions(baseFare: baseFare, voucher: nil) ?? []
        view?.showLoading(false)
        view?.showAvailableServices(availableServices)
        if selectedIndex < availableServices.count {
            view?.updateSelection(at: selectedIndex)
        }
        view?.updateVoucherState(isApplied: false, message: nil, currentVoucher: nil)
    }
    
    func didFetchVouchers(_ vouchers: [Voucher]) {
        view?.showVoucherList(vouchers)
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
