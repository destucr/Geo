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
    var isProcessingSelection = false
    var isInitialLocationSet = false
    private var selectedVoucher: Voucher?

    // MARK: - UI Components
    let mapView: MKMapView = {
        let map = MKMapView()
        map.translatesAutoresizingMaskIntoConstraints = false
        map.showsUserLocation = true
        map.isRotateEnabled = true
        map.isPitchEnabled = true
        map.isScrollEnabled = true
        map.isZoomEnabled = true
        return map
    }()
    
    // Premium Search Container
    let searchContainer: UIView = {
        let view = UIView()
        view.backgroundColor = DesignSystem.Colors.surface
        view.translatesAutoresizingMaskIntoConstraints = false
        view.layer.cornerRadius = DesignSystem.Radius.card
        DesignSystem.Shadows.applyFloating(view)
        return view
    }()
    
    let routeLineView: UIView = {
        let view = UIView()
        view.translatesAutoresizingMaskIntoConstraints = false
        view.alpha = 0
        return view
    }()
    
    private let sourceDot: UIView = {
        let view = UIView()
        view.backgroundColor = DesignSystem.Colors.accentBlue
        view.layer.cornerRadius = 3
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    private let destDot: UIView = {
        let view = UIView()
        view.backgroundColor = DesignSystem.Colors.accentRed
        view.layer.cornerRadius = 1.5
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    private let connectorLine: UIView = {
        let view = UIView()
        view.backgroundColor = DesignSystem.Colors.border
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    let sourceTextField: UITextField = {
        let tf = UITextField()
        tf.text = "Current Location"
        tf.textColor = DesignSystem.Colors.accentBlue
        tf.font = DesignSystem.Typography.primary(15)
        tf.isUserInteractionEnabled = false
        tf.translatesAutoresizingMaskIntoConstraints = false
        tf.alpha = 0
        return tf
    }()
    
    let separatorLine: UIView = {
        let view = UIView()
        view.backgroundColor = DesignSystem.Colors.border.withAlphaComponent(0.1)
        view.translatesAutoresizingMaskIntoConstraints = false
        view.alpha = 0
        return view
    }()
    
    let destinationTextField: UITextField = {
        let tf = UITextField()
        tf.placeholder = "Where to?"
        tf.borderStyle = .none
        tf.translatesAutoresizingMaskIntoConstraints = false
        tf.returnKeyType = .search
        tf.font = DesignSystem.Typography.primary(15)
        tf.textColor = DesignSystem.Colors.primaryText
        return tf
    }()
    
    let searchIcon: UIImageView = {
        let iv = UIImageView(image: UIImage(systemName: "magnifyingglass", withConfiguration: UIImage.SymbolConfiguration(weight: .bold)))
        iv.tintColor = DesignSystem.Colors.primary
        iv.translatesAutoresizingMaskIntoConstraints = false
        return iv
    }()
    
    let searchResultsTableView: UITableView = {
        let table = UITableView()
        table.translatesAutoresizingMaskIntoConstraints = false
        table.isHidden = true
        table.backgroundColor = DesignSystem.Colors.surface
        table.layer.cornerRadius = DesignSystem.Radius.card
        DesignSystem.Shadows.applyFloating(table)
        table.separatorStyle = .none
        table.contentInset = UIEdgeInsets(top: 8, left: 0, bottom: 8, right: 0)
        return table
    }()
    
    // Bottom Booking Panel (Sheet)
    let bookingContainer: UIView = {
        let view = UIView()
        view.backgroundColor = DesignSystem.Colors.surface // Explicit color
        view.translatesAutoresizingMaskIntoConstraints = false
        view.layer.cornerRadius = DesignSystem.Radius.container
        view.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        DesignSystem.Shadows.applyFloating(view)
        view.transform = CGAffineTransform(translationX: 0, y: 1000) // Start off-screen
        return view
    }()
    
    private let blurEffectView: UIVisualEffectView = {
        let blur = UIBlurEffect(style: .systemMaterial)
        let view = UIVisualEffectView(effect: blur)
        view.translatesAutoresizingMaskIntoConstraints = false
        view.layer.cornerRadius = DesignSystem.Radius.container
        view.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        view.clipsToBounds = true
        return view
    }()
    
    private let panelHandle: UIView = {
        let view = UIView()
        view.backgroundColor = DesignSystem.Colors.lightText.withAlphaComponent(0.4)
        view.layer.cornerRadius = 2.5
        view.translatesAutoresizingMaskIntoConstraints = false
        return view
    }()
    
    // Internal Stack for Bottom Sheet Content
    private let contentStackView: UIStackView = {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = DesignSystem.Spacing.s16
        stack.translatesAutoresizingMaskIntoConstraints = false
        return stack
    }()
    
    let servicesStackView: UIStackView = {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = DesignSystem.Spacing.s8
        stack.translatesAutoresizingMaskIntoConstraints = false
        return stack
    }()
    
    let voucherButton: UIButton = {
        let btn = UIButton(type: .system)
        btn.backgroundColor = DesignSystem.Colors.background
        btn.layer.cornerRadius = DesignSystem.Radius.rounded
        btn.layer.borderWidth = 1
        btn.layer.borderColor = DesignSystem.Colors.border.cgColor
        btn.translatesAutoresizingMaskIntoConstraints = false
        
        let stack = UIStackView()
        stack.axis = .horizontal
        stack.spacing = DesignSystem.Spacing.s12
        stack.alignment = .center
        stack.isUserInteractionEnabled = false
        stack.translatesAutoresizingMaskIntoConstraints = false
        
        let icon = UIImageView(image: UIImage(systemName: "ticket.fill", withConfiguration: UIImage.SymbolConfiguration(weight: .bold)))
        icon.tintColor = DesignSystem.Colors.primary
        
        let label = UILabel()
        label.text = "Apply Promo Code"
        label.font = DesignSystem.Typography.primary(14)
        label.textColor = DesignSystem.Colors.primaryText
        
        let arrow = UIImageView(image: UIImage(systemName: "chevron.right", withConfiguration: UIImage.SymbolConfiguration(weight: .medium)))
        arrow.tintColor = DesignSystem.Colors.lightText
        
        stack.addArrangedSubview(icon)
        stack.addArrangedSubview(label)
        stack.addArrangedSubview(UIView())
        stack.addArrangedSubview(arrow)
        
        btn.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: btn.leadingAnchor, constant: 16),
            stack.trailingAnchor.constraint(equalTo: btn.trailingAnchor, constant: -16),
            stack.topAnchor.constraint(equalTo: btn.topAnchor),
            stack.bottomAnchor.constraint(equalTo: btn.bottomAnchor),
            icon.widthAnchor.constraint(equalToConstant: 20),
            arrow.widthAnchor.constraint(equalToConstant: 10)
        ])
        return btn
    }()
    
    let savingsBanner: UIView = {
        let view = UIView()
        view.backgroundColor = DesignSystem.Colors.primary
        view.layer.cornerRadius = 10
        view.translatesAutoresizingMaskIntoConstraints = false
        view.isHidden = true // Hidden by default
        
        let label = UILabel()
        label.textColor = .white
        label.font = DesignSystem.Typography.header(12)
        label.textAlignment = .center
        label.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(label)
        label.centerXAnchor.constraint(equalTo: view.centerXAnchor).isActive = true
        label.centerYAnchor.constraint(equalTo: view.centerYAnchor).isActive = true
        view.heightAnchor.constraint(equalToConstant: 36).isActive = true
        return view
    }()
    
    let bookButton: UIButton = {
        let btn = UIButton(type: .system)
        btn.backgroundColor = DesignSystem.Colors.primary
        btn.setTitleColor(.white, for: .normal)
        btn.titleLabel?.font = DesignSystem.Typography.semibold(17)
        btn.layer.cornerRadius = DesignSystem.Radius.card
        btn.translatesAutoresizingMaskIntoConstraints = false
        DesignSystem.Shadows.applyCard(btn)
        btn.heightAnchor.constraint(equalToConstant: 56).isActive = true
        return btn
    }()
    
    let activityIndicator: UIActivityIndicatorView = {
        let spinner = UIActivityIndicatorView(style: .medium)
        spinner.color = .white
        spinner.hidesWhenStopped = true
        spinner.translatesAutoresizingMaskIntoConstraints = false
        return spinner
    }()

    // MARK: - Lifecycle
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = DesignSystem.Colors.background
        setupUI()
        setupLocation()
        setupSearch()
        setupGestures()
        setupBindings()
        presenter?.viewDidLoad()
    }
    
    // MARK: - Setup
    private func setupUI() {
        view.addSubview(mapView)
        view.addSubview(searchContainer)
        searchContainer.addSubview(searchIcon)
        searchContainer.addSubview(routeLineView)
        routeLineView.addSubview(sourceDot)
        routeLineView.addSubview(connectorLine)
        routeLineView.addSubview(destDot)
        searchContainer.addSubview(sourceTextField)
        searchContainer.addSubview(separatorLine)
        searchContainer.addSubview(destinationTextField)
        
        view.addSubview(searchResultsTableView)
        
        // Assemble Bottom Sheet
        view.addSubview(bookingContainer)
        bookingContainer.addSubview(blurEffectView)
        bookingContainer.addSubview(panelHandle)
        bookingContainer.addSubview(contentStackView)
        
        contentStackView.addArrangedSubview(servicesStackView)
        contentStackView.addArrangedSubview(voucherButton)
        contentStackView.addArrangedSubview(savingsBanner)
        contentStackView.addArrangedSubview(bookButton)
        bookButton.addSubview(activityIndicator)
        
        view.bringSubviewToFront(searchResultsTableView)
        
        destinationTextField.delegate = self
        searchResultsTableView.delegate = self
        searchResultsTableView.dataSource = self
        mapView.delegate = self
        
        searchContainerHeightConstraint = searchContainer.heightAnchor.constraint(equalToConstant: 56)
        destTopConstraint = destinationTextField.topAnchor.constraint(equalTo: searchContainer.topAnchor, constant: 12)
        
        NSLayoutConstraint.activate([
            mapView.topAnchor.constraint(equalTo: view.topAnchor),
            mapView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            mapView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            mapView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            
            searchContainer.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: DesignSystem.Spacing.s12),
            searchContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: DesignSystem.Spacing.s16),
            searchContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -DesignSystem.Spacing.s16),
            searchContainerHeightConstraint!,
            
            searchIcon.leadingAnchor.constraint(equalTo: searchContainer.leadingAnchor, constant: DesignSystem.Spacing.s16),
            searchIcon.centerYAnchor.constraint(equalTo: destinationTextField.centerYAnchor),
            searchIcon.widthAnchor.constraint(equalToConstant: 18),
            
            routeLineView.leadingAnchor.constraint(equalTo: searchContainer.leadingAnchor, constant: DesignSystem.Spacing.s16),
            routeLineView.topAnchor.constraint(equalTo: searchContainer.topAnchor, constant: DesignSystem.Spacing.s16),
            routeLineView.bottomAnchor.constraint(equalTo: searchContainer.bottomAnchor, constant: -DesignSystem.Spacing.s16),
            routeLineView.widthAnchor.constraint(equalToConstant: 16),
            
            sourceDot.topAnchor.constraint(equalTo: routeLineView.topAnchor, constant: DesignSystem.Spacing.s4),
            sourceDot.centerXAnchor.constraint(equalTo: routeLineView.centerXAnchor),
            sourceDot.widthAnchor.constraint(equalToConstant: 6),
            sourceDot.heightAnchor.constraint(equalToConstant: 6),
            
            destDot.bottomAnchor.constraint(equalTo: routeLineView.bottomAnchor, constant: -DesignSystem.Spacing.s4),
            destDot.centerXAnchor.constraint(equalTo: routeLineView.centerXAnchor),
            destDot.widthAnchor.constraint(equalToConstant: 6),
            destDot.heightAnchor.constraint(equalToConstant: 6),
            
            connectorLine.topAnchor.constraint(equalTo: sourceDot.bottomAnchor, constant: DesignSystem.Spacing.s4),
            connectorLine.bottomAnchor.constraint(equalTo: destDot.topAnchor, constant: -DesignSystem.Spacing.s4),
            connectorLine.centerXAnchor.constraint(equalTo: routeLineView.centerXAnchor),
            connectorLine.widthAnchor.constraint(equalToConstant: 1),
            
            sourceTextField.topAnchor.constraint(equalTo: searchContainer.topAnchor, constant: 14),
            sourceTextField.leadingAnchor.constraint(equalTo: routeLineView.trailingAnchor, constant: DesignSystem.Spacing.s12),
            sourceTextField.trailingAnchor.constraint(equalTo: searchContainer.trailingAnchor, constant: -DesignSystem.Spacing.s16),
            sourceTextField.heightAnchor.constraint(equalToConstant: 24),
            
            separatorLine.topAnchor.constraint(equalTo: sourceTextField.bottomAnchor, constant: 8),
            separatorLine.leadingAnchor.constraint(equalTo: sourceTextField.leadingAnchor),
            separatorLine.trailingAnchor.constraint(equalTo: searchContainer.trailingAnchor, constant: -DesignSystem.Spacing.s16),
            separatorLine.heightAnchor.constraint(equalToConstant: 1),
            
            destTopConstraint!,
            destinationTextField.leadingAnchor.constraint(equalTo: sourceTextField.leadingAnchor),
            destinationTextField.trailingAnchor.constraint(equalTo: searchContainer.trailingAnchor, constant: -DesignSystem.Spacing.s16),
            destinationTextField.heightAnchor.constraint(equalToConstant: 32),
            
            searchResultsTableView.topAnchor.constraint(equalTo: searchContainer.bottomAnchor, constant: DesignSystem.Spacing.s8),
            searchResultsTableView.leadingAnchor.constraint(equalTo: searchContainer.leadingAnchor),
            searchResultsTableView.trailingAnchor.constraint(equalTo: searchContainer.trailingAnchor),
            searchResultsTableView.heightAnchor.constraint(equalToConstant: 320),
            
            // Bottom Sheet Layout
            bookingContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bookingContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bookingContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            
            blurEffectView.topAnchor.constraint(equalTo: bookingContainer.topAnchor),
            blurEffectView.leadingAnchor.constraint(equalTo: bookingContainer.leadingAnchor),
            blurEffectView.trailingAnchor.constraint(equalTo: bookingContainer.trailingAnchor),
            blurEffectView.bottomAnchor.constraint(equalTo: bookingContainer.bottomAnchor),
            
            panelHandle.topAnchor.constraint(equalTo: bookingContainer.topAnchor, constant: DesignSystem.Spacing.s12),
            panelHandle.centerXAnchor.constraint(equalTo: bookingContainer.centerXAnchor),
            panelHandle.widthAnchor.constraint(equalToConstant: 40),
            panelHandle.heightAnchor.constraint(equalToConstant: 5),
            
            contentStackView.topAnchor.constraint(equalTo: panelHandle.bottomAnchor, constant: DesignSystem.Spacing.s20),
            contentStackView.leadingAnchor.constraint(equalTo: bookingContainer.leadingAnchor, constant: DesignSystem.Spacing.s20),
            contentStackView.trailingAnchor.constraint(equalTo: bookingContainer.trailingAnchor, constant: -DesignSystem.Spacing.s20),
            contentStackView.bottomAnchor.constraint(equalTo: bookingContainer.safeAreaLayoutGuide.bottomAnchor, constant: -DesignSystem.Spacing.s16),
            
            activityIndicator.centerXAnchor.constraint(equalTo: bookButton.centerXAnchor),
            activityIndicator.centerYAnchor.constraint(equalTo: bookButton.centerYAnchor)
        ])
    }
    
    private func setupLocation() {
        locationManager.delegate = self
        locationManager.requestWhenInUseAuthorization()
        locationManager.startUpdatingLocation()
    }
    
    private func setupSearch() {
        searchCompleter.delegate = self
        searchCompleter.resultTypes = [.address, .pointOfInterest]
    }
    
    private func setupGestures() {
        let tap = UITapGestureRecognizer(target: self, action: #selector(dismissUI))
        tap.cancelsTouchesInView = false
        tap.delegate = self
        view.addGestureRecognizer(tap)
        voucherButton.addTarget(self, action: #selector(handleVoucherTap), for: .touchUpInside)
    }
    
    private func setupBindings() {
        // Search text binding
        destinationTextField.rx.text.orEmpty
            .throttle(.milliseconds(300), scheduler: MainScheduler.instance)
            .distinctUntilChanged()
            .subscribe(onNext: { [weak self] query in
                guard let self = self, !self.isProcessingSelection else { return }
                if !query.isEmpty { self.hideBookingPanel() }
                if query.isEmpty {
                    self.searchResults.removeAll()
                    self.searchResultsTableView.reloadData()
                    self.searchResultsTableView.isHidden = true
                    self.updateTopUI(isExpanded: false)
                } else {
                    self.searchCompleter.region = self.mapView.region
                    self.searchCompleter.queryFragment = query
                }
            })
            .disposed(by: disposeBag)
            
        bookButton.rx.tap.subscribe(onNext: { [weak self] in self?.presenter?.didTapBook() }).disposed(by: disposeBag)
    }
    
    @objc private func handleVoucherTap() { presenter?.didTapVoucherButton() }
    
    @objc private func dismissUI() {
        view.endEditing(true)
        searchResultsTableView.isHidden = true
    }
    
    // MARK: - FareViewProtocol
    func showVoucherList(_ vouchers: [Voucher]) {
        let vc = VoucherModalViewController()
        vc.vouchers = vouchers
        vc.onVoucherSelected = { [weak self] voucher in
            self?.presenter?.didSelectVoucher(voucher)
        }
        
        if let sheet = vc.sheetPresentationController {
            sheet.detents = [.medium()]
            sheet.prefersGrabberVisible = true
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
                UIView.animate(withDuration: 0.4) {
                    self.savingsBanner.isHidden = false
                    self.savingsBanner.alpha = 1
                }
            }
        } else {
            voucherButton.backgroundColor = DesignSystem.Colors.background
            voucherButton.layer.borderColor = DesignSystem.Colors.border.cgColor
            titleLabel?.text = "Apply Promo Code"
            titleLabel?.textColor = DesignSystem.Colors.primaryText
            
            UIView.animate(withDuration: 0.3) {
                self.savingsBanner.alpha = 0
                self.savingsBanner.isHidden = true
            }
        }
        
        // Haptic integration
        let feedback = UISelectionFeedbackGenerator()
        feedback.selectionChanged()
    }
    
    func showAvailableServices(_ services: [ServiceOption]) {
        servicesStackView.arrangedSubviews.forEach { $0.removeFromSuperview() }
        for (index, option) in services.enumerated() {
            let serviceView = ServiceOptionView(id: option.id, title: option.title, price: option.formattedPrice, iconName: option.iconName)
            if let original = option.formattedOriginalPrice { serviceView.setOriginalPrice(original) }
            serviceView.onTap = { [weak self] in self?.presenter?.didSelectService(at: index) }
            servicesStackView.addArrangedSubview(serviceView)
        }
        showBookingPanel()
    }
    
    func updateSelection(at index: Int) {
        for (idx, view) in servicesStackView.arrangedSubviews.enumerated() {
            if let serviceView = view as? ServiceOptionView {
                serviceView.isSelectedOption = (idx == index)
            }
        }
        let services = presenter?.getAvailableServices() ?? []
        if index < services.count {
            let service = services[index]
            bookButton.setTitle("Book \(service.title)", for: .normal)
            bookButton.isEnabled = true
            bookButton.backgroundColor = DesignSystem.Colors.primary
        }
    }
    
    func showLoading(_ isLoading: Bool) {
        if isLoading {
            bookButton.setTitle("", for: .normal)
            bookButton.isEnabled = false
            activityIndicator.startAnimating()
        } else {
            activityIndicator.stopAnimating()
        }
    }
    
    func updateTopUI(isExpanded: Bool) {
        UIView.animate(withDuration: DesignSystem.Animation.duration, delay: 0, usingSpringWithDamping: DesignSystem.Animation.springDamping, initialSpringVelocity: DesignSystem.Animation.springVelocity, options: .curveEaseInOut) {
            self.searchContainerHeightConstraint?.constant = isExpanded ? 92 : 56
            self.destTopConstraint?.constant = isExpanded ? 46 : 12
            self.searchIcon.alpha = isExpanded ? 0 : 1
            self.routeLineView.alpha = isExpanded ? 1 : 0
            self.sourceTextField.alpha = isExpanded ? 1 : 0
            self.separatorLine.alpha = isExpanded ? 1 : 0
            self.searchContainer.layer.shadowOpacity = isExpanded ? 0.05 : 0.12
            self.view.layoutIfNeeded()
        }
    }
    
    func resetUI() {
        hideBookingPanel()
        destinationTextField.text = ""
        mapView.removeOverlays(mapView.overlays)
        mapView.removeAnnotations(mapView.annotations)
        savingsBanner.alpha = 0
        savingsBanner.isHidden = true
        updateTopUI(isExpanded: false)
    }
    
    func hideBookingPanel() {
        UIView.animate(withDuration: 0.4, delay: 0, usingSpringWithDamping: 0.8, initialSpringVelocity: 0.5, options: .curveEaseIn) {
            self.bookingContainer.transform = CGAffineTransform(translationX: 0, y: 1000)
        }
    }
    
    private func showBookingPanel() {
        self.view.layoutIfNeeded()
        UIView.animate(withDuration: 0.6, delay: 0, usingSpringWithDamping: 0.8, initialSpringVelocity: 0.2, options: .curveEaseOut) {
            self.bookingContainer.transform = .identity
        }
    }
}
