import UIKit
import MapKit
import CoreLocation

// MARK: - Custom Annotations
class PickupAnnotation: MKPointAnnotation {}
class DropOffAnnotation: MKPointAnnotation {}

class DropOffSuggestionAnnotation: NSObject, MKAnnotation {
    let suggestion: DropOffSuggestion
    var coordinate: CLLocationCoordinate2D { suggestion.coordinate }
    var title: String? { suggestion.name }
    
    init(suggestion: DropOffSuggestion) {
        self.suggestion = suggestion
    }
}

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
    
    func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
        if annotation is MKUserLocation { return nil }
        
        if annotation is PickupAnnotation {
            let identifier = "Pickup"
            var view = mapView.dequeueReusableAnnotationView(withIdentifier: identifier)
            if view == nil {
                view = MKAnnotationView(annotation: annotation, reuseIdentifier: identifier)
                view?.canShowCallout = true
                
                // Professional Pickup Dot
                let inner = UIView(frame: CGRect(x: 0, y: 0, width: 16, height: 16))
                inner.backgroundColor = .white
                inner.layer.cornerRadius = 8
                
                let dot = UIView(frame: CGRect(x: 3, y: 3, width: 10, height: 10))
                dot.backgroundColor = DesignSystem.Colors.pickup
                dot.layer.cornerRadius = 5
                
                inner.addSubview(dot)
                view?.addSubview(inner)
                view?.frame = inner.frame
                
                // Shadow for depth
                view?.layer.shadowColor = UIColor.black.cgColor
                view?.layer.shadowOpacity = 0.2
                view?.layer.shadowOffset = CGSize(width: 0, height: 2)
                view?.layer.shadowRadius = 4
            }
            return view
        }
        
        if annotation is DropOffAnnotation {
            let identifier = "DropOff"
            var view = mapView.dequeueReusableAnnotationView(withIdentifier: identifier) as? MKMarkerAnnotationView
            if view == nil {
                view = MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: identifier)
                view?.markerTintColor = DesignSystem.Colors.dropoff
                view?.glyphImage = UIImage(systemName: "mappin", withConfiguration: UIImage.SymbolConfiguration(weight: .bold))
                view?.animatesWhenAdded = true
            }
            return view
        }
        
        if let suggestionAnno = annotation as? DropOffSuggestionAnnotation {
            let identifier = "Suggestion"
            var view = mapView.dequeueReusableAnnotationView(withIdentifier: identifier) as? MKMarkerAnnotationView
            if view == nil {
                view = MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: identifier)
                view?.markerTintColor = .white
                view?.glyphImage = UIImage(systemName: "figure.walk", withConfiguration: UIImage.SymbolConfiguration(weight: .bold))
                view?.glyphTintColor = DesignSystem.Colors.primary
                view?.displayPriority = .required
            }
            return view
        }
        
        return nil
    }
    
    func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
        if let suggestionAnno = view.annotation as? DropOffSuggestionAnnotation {
            mapView.setCenter(suggestionAnno.coordinate, animated: true)
            presenter?.didTapSuggestedPoint(suggestionAnno.suggestion)
        }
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
        
        self.searchResultsTableView.isHidden = true
        self.view.endEditing(true)
        
        search.start { [weak self] (response, _) in
            guard let self = self, let coordinate = response?.mapItems.first?.placemark.coordinate else { return }
            
            self.isProcessingSelection = true
            self.destinationTextField.text = completion.title
            
            // UX Revamp: Trigger Refinement + Live Suggestions
            self.presenter?.didSelectDestination(completion.title, coordinate: coordinate)
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                self.isProcessingSelection = false
            }
        }
    }
    
    func processDestination(_ title: String, coordinate: CLLocationCoordinate2D) {
        let userCoord = locationManager.location?.coordinate ?? mapView.userLocation.coordinate
        
        // Remove suggestions and any old pins
        self.mapView.removeAnnotations(self.mapView.annotations)
        
        let pickup = PickupAnnotation(); pickup.coordinate = userCoord; pickup.title = "Pickup"
        self.mapView.addAnnotation(pickup)
        
        let dropoff = DropOffAnnotation(); dropoff.coordinate = coordinate; dropoff.title = title
        self.mapView.addAnnotation(dropoff)
        
        self.calculateRoute(from: userCoord, to: coordinate, shouldZoom: true)
    }
    
    func calculateRoute(from source: CLLocationCoordinate2D, to destination: CLLocationCoordinate2D, shouldZoom: Bool = false) {
        let sourcePlacemark = MKPlacemark(coordinate: source)
        let destPlacemark = MKPlacemark(coordinate: destination)
        
        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: sourcePlacemark)
        request.destination = MKMapItem(placemark: destPlacemark)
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
            
            let pickupName = response?.source.name ?? "Current Location"
            let dropOffName = response?.destination.name ?? "Dropped off nearby"
            
            self.mapView.removeOverlays(self.mapView.overlays)
            self.mapView.addOverlay(route.polyline)
            
            if shouldZoom {
                let rect = route.polyline.boundingMapRect
                self.mapView.setVisibleMapRect(rect, edgePadding: UIEdgeInsets(top: 120, left: 60, bottom: 520, right: 60), animated: true)
            }
            
            let distanceKm = route.distance / 1000.0
            self.presenter?.didCalculateRouteDistance(distanceKm, pickupName: pickupName, dropOffName: dropOffName)
        }
    }
    
    func mapView(_ mapView: MKMapView, regionDidChangeAnimated animated: Bool) {
        // If the movement was programmatic (like initial POI zoom), we ignore it
        if isMapProgrammaticallyMoving {
            isMapProgrammaticallyMoving = false
            return
        }
        
        // If in refinement mode (center pin visible), the center of the map is the physical drop-off
        guard !centerPinView.isHidden else { return }
        
        let center = mapView.centerCoordinate
        presenter?.didUpdateDropOffLocation(coordinate: center)
    }
}

// MARK: - UITextFieldDelegate
extension FareViewController: UITextFieldDelegate {
    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        if textField == destinationTextField, let text = textField.text, !text.isEmpty {
            let geocoder = CLGeocoder()
            geocoder.geocodeAddressString(text) { [weak self] placemarks, _ in
                guard let self = self, let coordinate = placemarks?.first?.location?.coordinate else { return }
                self.presenter?.didSelectDestination(text, coordinate: coordinate)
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
