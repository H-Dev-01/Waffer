//
//  LocationService.swift
//  Waffer
//
//  F06 – Nearby-Deals Map and List (advanced feature)
//  Developer: Ali Khalifa (202303526) · Tester: Hussain Mohammed (202402183)
//
//  Wraps Core Location. Location is used only while the app is open
//  ("When In Use"), to show distances and pins – it is never shared with sellers.
//

import Foundation
import CoreLocation
import Observation

@Observable
final class LocationService: NSObject {
    private(set) var authorizationStatus: CLAuthorizationStatus
    private(set) var location: CLLocation?

    /// True once the customer has seen the explanation screen (6.1) and made a choice.
    var hasSeenExplanation: Bool {
        didSet { UserDefaults.standard.set(hasSeenExplanation, forKey: "location.hasSeenExplanation") }
    }

    @ObservationIgnored private let manager: CLLocationManager

    override init() {
        let manager = CLLocationManager()
        self.manager = manager
        authorizationStatus = manager.authorizationStatus
        hasSeenExplanation = UserDefaults.standard.bool(forKey: "location.hasSeenExplanation")
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        if isAuthorized { manager.requestLocation() }
    }

    var isAuthorized: Bool {
        authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways
    }

    var isDenied: Bool {
        authorizationStatus == .denied || authorizationStatus == .restricted
    }

    /// Shows the iOS permission prompt (screen 6.1, "Allow location").
    func requestPermission() {
        hasSeenExplanation = true
        if authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        } else if isAuthorized {
            manager.requestLocation()
        }
    }

    func refresh() {
        if isAuthorized { manager.requestLocation() }
    }
}

extension LocationService: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            self.authorizationStatus = status
            if self.isAuthorized { self.manager.requestLocation() }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }
        Task { @MainActor in self.location = latest }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // A failed one-off request just leaves the chosen area as the reference point.
    }
}
