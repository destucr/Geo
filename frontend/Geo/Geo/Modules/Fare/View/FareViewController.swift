import UIKit
import MapKit
import CoreLocation
import RxSwift
import RxCocoa

class FareViewController: UIViewController, FareViewProtocol {

    // MARK: - Properties
    var presenter: FarePresenterProtocol?
    let disposeBag = DisposeBag()
    let locationManager = CLLocationManager()
    var searchCompleter = MKLocalSearchCompleter()
    var searchResults = [MKLocalSearchCompletion]()
    var searchContainerHeightConstraint: NSLayoutConstraint?
    var destTopConstraint: NSLayoutConstraint?
    var bottomSheetHeightConstraint: NSLayoutConstraint?
    var isProcessingSelection = false
    var isInitialLocationSet = false
    var isMapProgrammaticallyMoving = false
    private var currentSheetState: SheetState = .hidden
    private var selectedVoucher: Voucher?

    // MARK: - UI Components
    lazy var mapView: MKMapView = createMapView()
    lazy var searchContainer: UIView = createSearchContainer()
    lazy var bookingContainer: UIView = createBookingContainer()
    lazy var blurEffectView: UIVisualEffectView = createBlurView()
    
    let routeLineView: UIView = {
        let view = UIView(); view.translatesAutoresizingMaskIntoConstraints = false; view.alpha = 0
        return view
    }()
    
    let sourceDot: UIView = {
        let view = UIView(); view.backgroundColor = DesignSystem.Colors.accentBlue
        view.layer.cornerRadius = 3; view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    let destDot: UIView = {
        let view = UIView(); view.backgroundColor = DesignSystem.Colors.accentRed
        view.layer.cornerRadius = 1.5; view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    let connectorLine: UIView = {
        let view = UIView(); view.backgroundColor = DesignSystem.Colors.border; view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    let sourceTextField: UITextField = {
        let tf = UITextField(); tf.text = "Current Location"; tf.textColor = DesignSystem.Colors.accentBlue
        tf.font = DesignSystem.Typography.primary(15); tf.isUserInteractionEnabled = false
        tf.translatesAutoresizingMaskIntoConstraints = false; tf.alpha = 0
        return tf
    }()
    
    let separatorLine: UIView = {
        let view = UIView(); view.backgroundColor = DesignSystem.Colors.border.withAlphaComponent(0.1)
        view.translatesAutoresizingMaskIntoConstraints = false; view.alpha = 0
        return view
    }()
    
    let destinationTextField: UITextField = {
        let tf = UITextField(); tf.placeholder = "Where to?"; tf.borderStyle = .none
        tf.translatesAutoresizingMaskIntoConstraints = false; tf.returnKeyType = .search
        tf.font = DesignSystem.Typography.primary(15); tf.textColor = DesignSystem.Colors.primaryText
        return tf
    }()
    
    let searchIcon: UIImageView = {
        let iv = UIImageView(image: UIImage(systemName: "magnifyingglass", withConfiguration: UIImage.SymbolConfiguration(weight: .bold)))
        iv.tintColor = DesignSystem.Colors.primary; iv.translatesAutoresizingMaskIntoConstraints = false
        iv.contentMode = .scaleAspectFit
        return iv
    }()
    
    let backButton: UIButton = {
        let btn = UIButton(type: .system)
        btn.setImage(UIImage(systemName: "chevron.left", withConfiguration: UIImage.SymbolConfiguration(pointSize: 18, weight: .bold)), for: .normal)
        btn.tintColor = DesignSystem.Colors.primaryText
        btn.backgroundColor = DesignSystem.Colors.surface
        btn.layer.cornerRadius = 22
        btn.translatesAutoresizingMaskIntoConstraints = false
        btn.alpha = 0
        DesignSystem.Shadows.applyFloating(btn)
        return btn
    }()
    
    let searchResultsTableView: UITableView = {
        let table = UITableView(); table.translatesAutoresizingMaskIntoConstraints = false; table.isHidden = true
        table.backgroundColor = DesignSystem.Colors.surface; table.layer.cornerRadius = DesignSystem.Radius.card
        DesignSystem.Shadows.applyFloating(table); table.separatorStyle = .none
        table.contentInset = UIEdgeInsets(top: 8, left: 0, bottom: 8, right: 0)
        return table
    }()
    
    let panelHandle: UIView = {
        let view = UIView(); view.backgroundColor = DesignSystem.Colors.lightText.withAlphaComponent(0.4)
        view.layer.cornerRadius = 2.5; view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    let contentStackView: UIStackView = {
        let stack = UIStackView(); stack.axis = .vertical; stack.spacing = DesignSystem.Spacing.s16
        stack.translatesAutoresizingMaskIntoConstraints = false
        return stack
    }()
    
    let servicesStackView: UIStackView = {
        let stack = UIStackView(); stack.axis = .vertical; stack.spacing = DesignSystem.Spacing.s8
        stack.translatesAutoresizingMaskIntoConstraints = false
        return stack
    }()
    
    let voucherButton: UIButton = {
        let btn = UIButton(type: .system); btn.backgroundColor = DesignSystem.Colors.background
        btn.layer.cornerRadius = DesignSystem.Radius.rounded; btn.layer.borderWidth = 1
        btn.layer.borderColor = DesignSystem.Colors.border.cgColor; btn.translatesAutoresizingMaskIntoConstraints = false
        let stack = UIStackView(); stack.axis = .horizontal; stack.spacing = DesignSystem.Spacing.s12
        stack.alignment = .center; stack.isUserInteractionEnabled = false; stack.translatesAutoresizingMaskIntoConstraints = false
        let icon = UIImageView(image: UIImage(systemName: "ticket.fill", withConfiguration: UIImage.SymbolConfiguration(weight: .bold)))
        icon.tintColor = DesignSystem.Colors.primary
        let label = UILabel(); label.text = "Apply Promo Code"; label.font = DesignSystem.Typography.primary(14); label.textColor = DesignSystem.Colors.primaryText
        let arrow = UIImageView(image: UIImage(systemName: "chevron.right", withConfiguration: UIImage.SymbolConfiguration(weight: .medium)))
        arrow.tintColor = DesignSystem.Colors.lightText
        stack.addArrangedSubview(icon); stack.addArrangedSubview(label); stack.addArrangedSubview(UIView()); stack.addArrangedSubview(arrow)
        btn.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: btn.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: btn.trailingAnchor, constant: -16),
            stack.topAnchor.constraint(equalTo: btn.topAnchor), stack.bottomAnchor.constraint(equalTo: btn.bottomAnchor),
            icon.widthAnchor.constraint(equalToConstant: 20), arrow.widthAnchor.constraint(equalToConstant: 10)
        ]); return btn
    }()
    
    let savingsBanner: UIView = {
        let view = UIView(); view.backgroundColor = DesignSystem.Colors.primary; view.layer.cornerRadius = 10
        view.translatesAutoresizingMaskIntoConstraints = false; view.isHidden = true
        let label = UILabel(); label.textColor = .white; label.font = DesignSystem.Typography.header(12)
        label.textAlignment = .center; label.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(label); label.centerXAnchor.constraint(equalTo: view.centerXAnchor).isActive = true
        label.centerYAnchor.constraint(equalTo: view.centerYAnchor).isActive = true
        view.heightAnchor.constraint(equalToConstant: 36).isActive = true; return view
    }()
    
    let bookButton: UIButton = {
        let btn = UIButton(type: .system); btn.backgroundColor = DesignSystem.Colors.primary; btn.setTitleColor(.white, for: .normal)
        btn.titleLabel?.font = DesignSystem.Typography.semibold(17); btn.layer.cornerRadius = DesignSystem.Radius.card
        btn.translatesAutoresizingMaskIntoConstraints = false; DesignSystem.Shadows.applyCard(btn); btn.heightAnchor.constraint(equalToConstant: 56).isActive = true
        return btn
    }()
    
    let centerPinView: UIImageView = {
        let iv = UIImageView(image: UIImage(systemName: "mappin.and.ellipse", withConfiguration: UIImage.SymbolConfiguration(pointSize: 40, weight: .bold)))
        iv.tintColor = DesignSystem.Colors.dropoff; iv.translatesAutoresizingMaskIntoConstraints = false; iv.isHidden = true
        DesignSystem.Shadows.applyFloating(iv); return iv
    }()
    
    let confirmLocationButton: UIButton = {
        let btn = UIButton(type: .system); btn.setTitle("Confirm Drop-off Point", for: .normal)
        btn.backgroundColor = DesignSystem.Colors.primaryText; btn.setTitleColor(.white, for: .normal)
        btn.titleLabel?.font = DesignSystem.Typography.header(16); btn.layer.cornerRadius = DesignSystem.Radius.rounded
        btn.translatesAutoresizingMaskIntoConstraints = false; btn.isHidden = true; DesignSystem.Shadows.applyFloating(btn)
        return btn
    }()
    
    let activityIndicator: UIActivityIndicatorView = {
        let spinner = UIActivityIndicatorView(style: .medium); spinner.color = .white
        spinner.hidesWhenStopped = true; spinner.translatesAutoresizingMaskIntoConstraints = false; return spinner
    }()

    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        performSetupUI()
        setupLocation()
        setupSearch()
        setupGestures()
        setupBindings()
        
        // Ensure UI is clean on launch
        bookingContainer.isHidden = true
        savingsBanner.isHidden = true
        
        presenter?.viewDidLoad()
    }
    
    private func setupLocation() {
        locationManager.delegate = self; locationManager.requestWhenInUseAuthorization(); locationManager.startUpdatingLocation()
    }
    
    private func setupSearch() {
        searchCompleter.delegate = self; searchCompleter.resultTypes = [.address, .pointOfInterest]
    }
    
    private func setupGestures() {
        let tap = UITapGestureRecognizer(target: self, action: #selector(dismissUI))
        tap.cancelsTouchesInView = false; tap.delegate = self; view.addGestureRecognizer(tap)
        
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePanGesture))
        bookingContainer.addGestureRecognizer(pan)
        
        voucherButton.addTarget(self, action: #selector(handleVoucherTap), for: .touchUpInside)
        confirmLocationButton.addTarget(self, action: #selector(handleConfirmLocation), for: .touchUpInside)
        backButton.addTarget(self, action: #selector(handleBackTap), for: .touchUpInside)
    }
    
    @objc private func handlePanGesture(_ gesture: UIPanGestureRecognizer) {
        let translation = gesture.translation(in: view)
        let velocity = gesture.velocity(in: view)
        let screenHeight = view.frame.height
        
        // Measure current full content height
        let fullHeight = contentStackView.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize).height + 40 + view.safeAreaInsets.bottom
        
        switch gesture.state {
        case .changed:
            let newHeight = fullHeight - translation.y
            if newHeight > 0 && newHeight < screenHeight * 0.9 {
                bottomSheetHeightConstraint?.constant = newHeight
                view.layoutIfNeeded()
            }
        case .ended:
            if velocity.y > 500 {
                updateSheetState(.collapsed)
            } else if velocity.y < -500 {
                updateSheetState(.expanded)
            } else {
                let currentHeight = bottomSheetHeightConstraint?.constant ?? 0
                if currentHeight > fullHeight * 0.7 {
                    updateSheetState(.expanded)
                } else {
                    updateSheetState(.collapsed)
                }
            }
        default: break
        }
    }
    
    @objc private func handleBackTap() { presenter?.didTapEditLocation() }
    
    private func setupBindings() {
        destinationTextField.rx.text.orEmpty.throttle(.milliseconds(300), scheduler: MainScheduler.instance).distinctUntilChanged()
            .subscribe(onNext: { [weak self] query in
                guard let self = self, !self.isProcessingSelection else { return }
                if !query.isEmpty { self.hideBookingPanel() }
                if query.isEmpty {
                    self.searchResults.removeAll(); self.searchResultsTableView.reloadData()
                    self.searchResultsTableView.isHidden = true; self.updateTopUI(isExpanded: false)
                } else {
                    self.searchCompleter.region = self.mapView.region; self.searchCompleter.queryFragment = query
                }
            }).disposed(by: disposeBag)
        bookButton.rx.tap.subscribe(onNext: { [weak self] in self?.presenter?.didTapBook() }).disposed(by: disposeBag)
    }
    
    @objc private func handleVoucherTap() { presenter?.didTapVoucherButton() }
    @objc private func handleConfirmLocation() { presenter?.didConfirmLocation() }
    @objc private func dismissUI() { view.endEditing(true); searchResultsTableView.isHidden = true }
    
    // MARK: - FareViewProtocol
    func showVoucherList(_ vouchers: [Voucher]) {
        let vc = VoucherModalViewController(); vc.vouchers = vouchers
        vc.onVoucherSelected = { [weak self] voucher in self?.presenter?.didSelectVoucher(voucher) }
        if let sheet = vc.sheetPresentationController {
            if #available(iOS 16.0, *) {
                sheet.detents = [.custom(identifier: .init("fareHeight")) { _ in return 480 }]
            } else { sheet.detents = [.medium()] }
            sheet.prefersGrabberVisible = true; sheet.preferredCornerRadius = DesignSystem.Radius.container
        }
        present(vc, animated: true)
    }
    
    func updateVoucherState(isApplied: Bool, message: String?, currentVoucher: Voucher?) {
        let stack = voucherButton.subviews.compactMap { $0 as? UIStackView }.first
        let titleLabel = stack?.arrangedSubviews.compactMap { $0 as? UILabel }.first
        self.selectedVoucher = currentVoucher
        
        if isApplied, let voucher = currentVoucher {
            voucherButton.backgroundColor = DesignSystem.Colors.primarySubtle
            voucherButton.layer.borderColor = DesignSystem.Colors.primary.cgColor
            titleLabel?.text = "Code: \(voucher.code)"
            titleLabel?.textColor = DesignSystem.Colors.primary
            
            if let msg = message, let bannerLabel = savingsBanner.subviews.compactMap({ $0 as? UILabel }).first {
                bannerLabel.text = msg
                self.savingsBanner.isHidden = false
                self.savingsBanner.alpha = 1
            }
        } else {
            voucherButton.backgroundColor = DesignSystem.Colors.background
            voucherButton.layer.borderColor = DesignSystem.Colors.border.cgColor
            titleLabel?.text = "Apply Promo Code"
            titleLabel?.textColor = DesignSystem.Colors.primaryText
            self.savingsBanner.alpha = 0
            self.savingsBanner.isHidden = true
        }
        
        updateSheetState(currentSheetState)
        UISelectionFeedbackGenerator().selectionChanged()
    }
    
    func showAvailableServices(_ services: [ServiceOption]) {
        servicesStackView.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for (index, option) in services.enumerated() {
            let serviceView = ServiceOptionView(id: option.id, title: option.title, price: option.formattedPrice, iconName: option.iconName)
            if let original = option.formattedOriginalPrice { serviceView.setOriginalPrice(original) }
            serviceView.onTap = { [weak self] in self?.presenter?.didSelectService(at: index) }
            servicesStackView.addArrangedSubview(serviceView)
        }
        
        if let currentIdx = presenter?.getSelectedIndex() {
            updateSelection(at: currentIdx)
        }
        
        if bottomSheetHeightConstraint?.constant == 0 {
            updateSheetState(.collapsed)
        }
    }
    
    func updateSelection(at index: Int) {
        for (idx, view) in servicesStackView.arrangedSubviews.enumerated() {
            if let serviceView = view as? ServiceOptionView {
                serviceView.isSelectedOption = (idx == index)
            }
        }
        
        let isCollapsed = (bottomSheetHeightConstraint?.constant ?? 0) < 300
        refreshServiceVisibility(isCollapsed: isCollapsed)
        
        let services = presenter?.getAvailableServices() ?? []
        if index < services.count {
            let service = services[index]
            bookButton.setTitle("Book \(service.title)", for: .normal)
            bookButton.isEnabled = true
            bookButton.backgroundColor = DesignSystem.Colors.primary
        }
    }
    
    func showLoading(_ isLoading: Bool) {
        if isLoading { bookButton.setTitle("", for: .normal); bookButton.isEnabled = false; activityIndicator.startAnimating() } else { activityIndicator.stopAnimating() }
    }
    
    func updateTopUI(isExpanded: Bool) {
        UIView.animate(withDuration: DesignSystem.Animation.duration, delay: 0, usingSpringWithDamping: DesignSystem.Animation.springDamping, initialSpringVelocity: DesignSystem.Animation.springVelocity, options: .curveEaseInOut) {
            self.searchContainerHeightConstraint?.constant = isExpanded ? 92 : 56
            self.destTopConstraint?.constant = isExpanded ? 46 : 12; self.searchIcon.alpha = isExpanded ? 0 : 1
            self.backButton.alpha = isExpanded ? 1 : 0
            self.routeLineView.alpha = isExpanded ? 1 : 0; self.sourceTextField.alpha = isExpanded ? 1 : 0
            self.separatorLine.alpha = isExpanded ? 1 : 0; self.searchContainer.layer.shadowOpacity = isExpanded ? 0.05 : 0.12; self.view.layoutIfNeeded()
        }
    }
    
    func showSuggestedDropOffs(_ points: [DropOffSuggestion]) {
        mapView.removeAnnotations(mapView.annotations.filter { $0 is DropOffSuggestionAnnotation })
        for point in points {
            let anno = DropOffSuggestionAnnotation(suggestion: point)
            mapView.addAnnotation(anno)
        }
        if let first = points.first {
            isMapProgrammaticallyMoving = true
            let region = MKCoordinateRegion(center: first.coordinate, latitudinalMeters: 500, longitudinalMeters: 500)
            mapView.setRegion(region, animated: true)
        }
    }
    
    func showLocationRefinement(isVisible: Bool) {
        if isVisible {
            centerPinView.isHidden = false; confirmLocationButton.isHidden = false
            centerPinView.alpha = 1; confirmLocationButton.alpha = 1
            searchContainer.alpha = 0.5
            mapView.removeAnnotations(mapView.annotations.filter { $0 is DropOffAnnotation })
        } else {
            UIView.animate(withDuration: 0.3) {
                self.centerPinView.alpha = 0; self.confirmLocationButton.alpha = 0; self.searchContainer.alpha = 1.0
            } completion: { _ in
                self.centerPinView.isHidden = true; self.confirmLocationButton.isHidden = true
            }
            mapView.removeAnnotations(mapView.annotations.filter { $0 is DropOffSuggestionAnnotation })
        }
    }
    
    func updateDestinationAddress(_ address: String) { destinationTextField.text = address }
    
    func displayRoutePreview(to coordinate: CLLocationCoordinate2D, shouldZoom: Bool) {
        if let userCoord = locationManager.location?.coordinate {
            self.calculateRoute(from: userCoord, to: coordinate, shouldZoom: shouldZoom)
        }
    }
    
    func updateSheetState(_ state: SheetState) {
        self.currentSheetState = state
        let bottomSafeBar = view.safeAreaInsets.bottom
        
        // Refresh visibility before measuring content
        self.refreshServiceVisibility(isCollapsed: state == .collapsed)
        self.voucherButton.isHidden = (state == .collapsed)
        
        // Measure exact content height needed (Stack + handle/padding + safe area)
        let contentHeight = contentStackView.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize).height
        let headerHeight: CGFloat = 40 
        
        let targetHeight: CGFloat
        switch state {
        case .hidden: targetHeight = 0
        case .collapsed, .expanded:
            targetHeight = contentHeight + headerHeight + bottomSafeBar
        }
        
        if state != .hidden {
            bookingContainer.isHidden = false; bookingContainer.transform = .identity
        }
        
        UIView.animate(withDuration: 0.5, delay: 0, usingSpringWithDamping: 0.8, initialSpringVelocity: 0.5, options: .curveEaseOut) {
            self.bottomSheetHeightConstraint?.constant = targetHeight
            self.contentStackView.spacing = (state == .collapsed) ? 8 : 16
            self.view.layoutIfNeeded()
        } completion: { _ in
            if state == .hidden { self.bookingContainer.isHidden = true }
        }
    }
    
    private func refreshServiceVisibility(isCollapsed: Bool) {
        for view in self.servicesStackView.arrangedSubviews {
            if let serviceView = view as? ServiceOptionView {
                view.isHidden = isCollapsed ? !serviceView.isSelectedOption : false
            }
        }
    }
    
    func resetUI() {
        updateSheetState(.hidden); showLocationRefinement(isVisible: false)
        destinationTextField.text = ""; sourceTextField.text = "Current Location"
        mapView.removeOverlays(mapView.overlays); mapView.removeAnnotations(mapView.annotations)
        savingsBanner.alpha = 0; savingsBanner.isHidden = true; updateTopUI(isExpanded: false)
        isMapProgrammaticallyMoving = false
    }
    
    func hideBookingPanel() { updateSheetState(.hidden) }
}
