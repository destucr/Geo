import UIKit
import MapKit

extension FareViewController {
    
    // MARK: - Component Factory
    func createMapView() -> MKMapView {
        let map = MKMapView()
        map.translatesAutoresizingMaskIntoConstraints = false
        map.showsUserLocation = true
        map.isRotateEnabled = true
        map.isPitchEnabled = true
        map.isScrollEnabled = true
        map.isZoomEnabled = true
        return map
    }
    
    func createSearchContainer() -> UIView {
        let view = UIView()
        view.backgroundColor = DesignSystem.Colors.surface
        view.translatesAutoresizingMaskIntoConstraints = false
        view.layer.cornerRadius = DesignSystem.Radius.card
        DesignSystem.Shadows.applyFloating(view)
        return view
    }
    
    func createBookingContainer() -> UIView {
        let view = UIView()
        view.backgroundColor = DesignSystem.Colors.surface
        view.translatesAutoresizingMaskIntoConstraints = false
        view.layer.cornerRadius = DesignSystem.Radius.container
        view.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        DesignSystem.Shadows.applyFloating(view)
        view.isHidden = true // Hide by default until first search
        return view
    }
    
    func createBlurView() -> UIVisualEffectView {
        let blur = UIBlurEffect(style: .systemMaterial)
        let view = UIVisualEffectView(effect: blur)
        view.translatesAutoresizingMaskIntoConstraints = false
        view.layer.cornerRadius = DesignSystem.Radius.container
        view.layer.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        view.clipsToBounds = true
        return view
    }
    
    // MARK: - Layout Setup
    func performSetupUI() {
        setupHierarchy()
        setupMainConstraints()
        setupSearchConstraints()
        setupBottomSheetConstraints()
        setupMiscConstraints()
    }
    
    private func setupHierarchy() {
        view.addSubview(mapView)
        view.addSubview(centerPinView)
        view.addSubview(confirmLocationButton)
        view.addSubview(searchContainer)
        view.addSubview(backButton) // Floating on top
        
        searchContainer.addSubview(searchIcon)
        searchContainer.addSubview(routeLineView)
        routeLineView.addSubview(sourceDot)
        routeLineView.addSubview(connectorLine)
        routeLineView.addSubview(destDot)
        searchContainer.addSubview(sourceTextField)
        searchContainer.addSubview(separatorLine)
        searchContainer.addSubview(destinationTextField)
        
        view.addSubview(searchResultsTableView)
        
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
    }
    
    private func setupMainConstraints() {
        searchContainerHeightConstraint = searchContainer.heightAnchor.constraint(equalToConstant: 56)
        destTopConstraint = destinationTextField.topAnchor.constraint(equalTo: searchContainer.topAnchor, constant: 12)
        
        NSLayoutConstraint.activate([
            mapView.topAnchor.constraint(equalTo: view.topAnchor),
            mapView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            mapView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            mapView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            
            searchContainer.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            searchContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            searchContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            searchContainerHeightConstraint!
        ])
    }
    
    private func setupSearchConstraints() {
        NSLayoutConstraint.activate([
            searchIcon.leadingAnchor.constraint(equalTo: searchContainer.leadingAnchor, constant: 16),
            searchIcon.centerYAnchor.constraint(equalTo: destinationTextField.centerYAnchor),
            searchIcon.widthAnchor.constraint(equalToConstant: 18),
            searchIcon.heightAnchor.constraint(equalToConstant: 18), // Fixed height to prevent skewing
            
            backButton.leadingAnchor.constraint(equalTo: searchContainer.leadingAnchor, constant: -8),
            backButton.topAnchor.constraint(equalTo: searchContainer.topAnchor, constant: -8),
            backButton.widthAnchor.constraint(equalToConstant: 44),
            backButton.heightAnchor.constraint(equalToConstant: 44),
            
            routeLineView.leadingAnchor.constraint(equalTo: searchContainer.leadingAnchor, constant: 16),
            routeLineView.topAnchor.constraint(equalTo: searchContainer.topAnchor, constant: 16),
            routeLineView.bottomAnchor.constraint(equalTo: searchContainer.bottomAnchor, constant: -16),
            routeLineView.widthAnchor.constraint(equalToConstant: 16),
            
            sourceDot.topAnchor.constraint(equalTo: routeLineView.topAnchor, constant: 4),
            sourceDot.centerXAnchor.constraint(equalTo: routeLineView.centerXAnchor),
            sourceDot.widthAnchor.constraint(equalToConstant: 6),
            sourceDot.heightAnchor.constraint(equalToConstant: 6),
            
            destDot.bottomAnchor.constraint(equalTo: routeLineView.bottomAnchor, constant: -4),
            destDot.centerXAnchor.constraint(equalTo: routeLineView.centerXAnchor),
            destDot.widthAnchor.constraint(equalToConstant: 6),
            destDot.heightAnchor.constraint(equalToConstant: 6),
            
            connectorLine.topAnchor.constraint(equalTo: sourceDot.bottomAnchor, constant: 4),
            connectorLine.bottomAnchor.constraint(equalTo: destDot.topAnchor, constant: -4),
            connectorLine.centerXAnchor.constraint(equalTo: routeLineView.centerXAnchor),
            connectorLine.widthAnchor.constraint(equalToConstant: 1),
            
            sourceTextField.topAnchor.constraint(equalTo: searchContainer.topAnchor, constant: 14),
            sourceTextField.leadingAnchor.constraint(equalTo: searchContainer.leadingAnchor, constant: 44), // Fixed leading
            sourceTextField.trailingAnchor.constraint(equalTo: searchContainer.trailingAnchor, constant: -16),
            sourceTextField.heightAnchor.constraint(equalToConstant: 24),
            
            separatorLine.topAnchor.constraint(equalTo: sourceTextField.bottomAnchor, constant: 8),
            separatorLine.leadingAnchor.constraint(equalTo: sourceTextField.leadingAnchor),
            separatorLine.trailingAnchor.constraint(equalTo: searchContainer.trailingAnchor, constant: -16),
            separatorLine.heightAnchor.constraint(equalToConstant: 1),
            
            destTopConstraint!,
            destinationTextField.leadingAnchor.constraint(equalTo: sourceTextField.leadingAnchor), // Use shared leading
            destinationTextField.trailingAnchor.constraint(equalTo: searchContainer.trailingAnchor, constant: -16),
            destinationTextField.heightAnchor.constraint(equalToConstant: 32)
        ])
    }
    
    private func setupBottomSheetConstraints() {
        bottomSheetHeightConstraint = bookingContainer.heightAnchor.constraint(equalToConstant: 0)
        
        NSLayoutConstraint.activate([
            searchResultsTableView.topAnchor.constraint(equalTo: searchContainer.bottomAnchor, constant: 8),
            searchResultsTableView.leadingAnchor.constraint(equalTo: searchContainer.leadingAnchor),
            searchResultsTableView.trailingAnchor.constraint(equalTo: searchContainer.trailingAnchor),
            searchResultsTableView.heightAnchor.constraint(equalToConstant: 320),
            
            bookingContainer.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bookingContainer.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bookingContainer.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            bottomSheetHeightConstraint!, // Use dynamic height
            
            blurEffectView.topAnchor.constraint(equalTo: bookingContainer.topAnchor),
            blurEffectView.leadingAnchor.constraint(equalTo: bookingContainer.leadingAnchor),
            blurEffectView.trailingAnchor.constraint(equalTo: bookingContainer.trailingAnchor),
            blurEffectView.bottomAnchor.constraint(equalTo: bookingContainer.bottomAnchor),
            
            panelHandle.topAnchor.constraint(equalTo: bookingContainer.topAnchor, constant: 12),
            panelHandle.centerXAnchor.constraint(equalTo: bookingContainer.centerXAnchor),
            panelHandle.widthAnchor.constraint(equalToConstant: 40),
            panelHandle.heightAnchor.constraint(equalToConstant: 5),
            
            contentStackView.leadingAnchor.constraint(equalTo: bookingContainer.leadingAnchor, constant: 20),
            contentStackView.trailingAnchor.constraint(equalTo: bookingContainer.trailingAnchor, constant: -20),
            contentStackView.bottomAnchor.constraint(equalTo: bookingContainer.safeAreaLayoutGuide.bottomAnchor, constant: -16)
        ])
        
        let topConstraint = contentStackView.topAnchor.constraint(equalTo: panelHandle.bottomAnchor, constant: 20)
        topConstraint.priority = .defaultLow // Allow stack to be smaller than container
        topConstraint.isActive = true
    }
    
    private func setupMiscConstraints() {
        NSLayoutConstraint.activate([
            activityIndicator.centerXAnchor.constraint(equalTo: bookButton.centerXAnchor),
            activityIndicator.centerYAnchor.constraint(equalTo: bookButton.centerYAnchor),
            
            centerPinView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            centerPinView.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: -20),
            
            confirmLocationButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            confirmLocationButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -32),
            confirmLocationButton.widthAnchor.constraint(equalTo: view.widthAnchor, multiplier: 0.8),
            confirmLocationButton.heightAnchor.constraint(equalToConstant: 50)
        ])
    }
}
