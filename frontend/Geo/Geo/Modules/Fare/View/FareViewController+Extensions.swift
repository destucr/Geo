import UIKit
import MapKit
import CoreLocation

// MARK: - CLLocationManagerDelegate
extension FareViewController: CLLocationManagerDelegate {
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard !isInitialLocationSet, let location = locations.last else { return }
        
        isInitialLocationSet = true
        let region = MKCoordinateRegion(center: location.coordinate, latitudinalMeters: 1000, longitudinalMeters: 1000)
        mapView.setRegion(region, animated: true)
    }
}

// MARK: - MKMapViewDelegate
extension FareViewController: MKMapViewDelegate {
    func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
        if let polyline = overlay as? MKPolyline {
            let renderer = MKPolylineRenderer(polyline: polyline)
            renderer.strokeColor = DesignSystem.Colors.primary
            renderer.lineWidth = 5
            return renderer
        }
        return MKOverlayRenderer(overlay: overlay)
    }
}

// MARK: - MKLocalSearchCompleterDelegate
extension FareViewController: MKLocalSearchCompleterDelegate {
    func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        if isProcessingSelection { return }
        
        DispatchQueue.main.async {
            self.searchResults = completer.results
            self.searchResultsTableView.reloadData()
            self.searchResultsTableView.isHidden = self.searchResults.isEmpty
        }
    }
    
    func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        print("Search error: \(error.localizedDescription)")
    }
}

// MARK: - UITableViewDelegate & DataSource
extension FareViewController: UITableViewDelegate, UITableViewDataSource {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return searchResults.count
    }
    
    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let identifier = "SearchResultCell"
        var cell = tableView.dequeueReusableCell(withIdentifier: identifier)
        
        if cell == nil {
            cell = UITableViewCell(style: .subtitle, reuseIdentifier: identifier)
            cell?.backgroundColor = .clear
            cell?.selectionStyle = .default
        }
        
        guard indexPath.row < searchResults.count else { return cell ?? UITableViewCell() }
        let result = searchResults[indexPath.row]
        
        cell?.textLabel?.text = result.title
        cell?.textLabel?.font = DesignSystem.Typography.semibold(16)
        cell?.textLabel?.textColor = DesignSystem.Colors.primaryText
        
        cell?.detailTextLabel?.text = result.subtitle
        cell?.detailTextLabel?.font = DesignSystem.Typography.regular(13)
        cell?.detailTextLabel?.textColor = DesignSystem.Colors.secondaryText
        
        cell?.imageView?.image = UIImage(systemName: "mappin.and.ellipse")
        cell?.imageView?.tintColor = DesignSystem.Colors.primary
        
        return cell ?? UITableViewCell()
    }
    
    func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let completion = searchResults[indexPath.row]
        
        let searchRequest = MKLocalSearch.Request(completion: completion)
        let search = MKLocalSearch(request: searchRequest)
        
        // Hide list immediately
        self.searchResultsTableView.isHidden = true
        self.view.endEditing(true)
        
        search.start { [weak self] (response, _) in
            guard let self = self, let coordinate = response?.mapItems.first?.placemark.coordinate else { 
                print("Could not find coordinate for POI")
                return 
            }
            
            self.isProcessingSelection = true
            self.destinationTextField.text = completion.title
            
            self.processDestination(completion.title, coordinate: coordinate)
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                self.isProcessingSelection = false
            }
        }
    }
    
    func processDestination(_ title: String, coordinate: CLLocationCoordinate2D) {
        // Fallback coordinate handling if user location is nil
        let userCoord = locationManager.location?.coordinate ?? mapView.userLocation.coordinate
        
        // Update Map
        self.mapView.removeAnnotations(self.mapView.annotations)
        let annotation = MKPointAnnotation()
        annotation.coordinate = coordinate
        annotation.title = title
        self.mapView.addAnnotation(annotation)
        
        self.presenter?.didSelectDestination(title)
        self.calculateRoute(from: userCoord, to: coordinate)
    }
    
    private func calculateRoute(from source: CLLocationCoordinate2D, to destination: CLLocationCoordinate2D) {
        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: source))
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: destination))
        request.transportType = .automobile
        
        let directions = MKDirections(request: request)
        directions.calculate { [weak self] response, error in
            guard let self = self else { return }
            
            if let error = error {
                print("Routing error: \(error.localizedDescription)")
                self.presenter?.didFailWithError("Could not calculate route: \(error.localizedDescription)")
                return
            }
            
            guard let route = response?.routes.first else { return }
            
            self.mapView.removeOverlays(self.mapView.overlays)
            self.mapView.addOverlay(route.polyline)
            
            let rect = route.polyline.boundingMapRect
            self.mapView.setVisibleMapRect(rect, edgePadding: UIEdgeInsets(top: 100, left: 60, bottom: 500, right: 60), animated: true)
            
            let distanceKm = route.distance / 1000.0
            self.presenter?.didCalculateRouteDistance(distanceKm)
        }
    }
}

// MARK: - UITextFieldDelegate
extension FareViewController: UITextFieldDelegate {
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        if textField == destinationTextField, let text = textField.text, !text.isEmpty {
            let geocoder = CLGeocoder()
            geocoder.geocodeAddressString(text) { [weak self] placemarks, _ in
                guard let self = self, let coordinate = placemarks?.first?.location?.coordinate else { return }
                self.processDestination(text, coordinate: coordinate)
            }
            textField.resignFirstResponder()
            return true
        }
        return false
    }
}

// MARK: - UIGestureRecognizerDelegate
extension FareViewController: UIGestureRecognizerDelegate {
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        return !touch.view!.isDescendant(of: searchResultsTableView)
    }
}
