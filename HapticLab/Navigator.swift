import Combine
import CoreLocation
import MapKit
import os

// Follows a walking route and sends a Signal (plus an optional spoken line)
// as each turn approaches. Keeps running with the screen locked.
final class HapticNavigator: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var location: CLLocation?
    @Published var route: MKRoute?
    @Published var steps: [MKRoute.Step] = []
    @Published var stepIndex = 0
    @Published var status = "Type or say a place, then tap Start"
    @Published var nextText = ""
    @Published var nextDirection: Direction = .straight
    @Published var distance: Double = 0
    @Published var isNavigating = false
    @Published var demoLabel = ""
    @Published var locationDenied = false
    @Published var metresFromRoute = 0       // how far you are from the route line, shown while walking

    var onSignal: ((Signal) -> Void)?
    var speakTurns = true

    private let manager = CLLocationManager()
    private let announcer = Announcer()
    private var liveOn = true
    private var prepared = false
    private var firedFar = false
    private var closestToTurn = Double.infinity   // nearest you have been to the next turn point
    private var startLocation: CLLocation?
    private var demoIndex = 1
    private var lastFire = Date.distantPast
    private var destination: MKMapItem?      // kept so we can find a new route if you go the wrong way
    private var destinationName = ""
    private var offRouteCount = 0            // how many GPS readings in a row were off the route
    private var rerouting = false
    private var lastReroute = Date.distantPast

    // Distances in metres.
    private let farRadius: Double = 80
    private let offRouteRadius: Double = 30  // this far from the route line (after GPS error) counts as off route

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.activityType = .fitness
    }

    // Ask for location the first time the Navigate tab opens, not at app launch.
    func prepare() {
        guard !prepared else { return }
        prepared = true
        manager.requestWhenInUseAuthorization()
        manager.startUpdatingLocation()
    }

    static func direction(for instructions: String) -> Direction {
        Direction.from(instructions: instructions)
    }

    // MARK: Route

    func start(to query: String, live: Bool) {
        prepare()
        liveOn = live
        let place = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !place.isEmpty else {
            status = "Type or say where you want to go"
            return
        }
        guard !locationDenied else {
            status = "Location is off for HapticLab. Turn it on in Settings."
            return
        }
        guard let here = location else {
            status = "Waiting for GPS. Step outside and try again."
            return
        }
        status = "Searching..."
        let req = MKLocalSearch.Request()
        req.naturalLanguageQuery = place
        req.region = MKCoordinateRegion(center: here.coordinate, latitudinalMeters: 5000, longitudinalMeters: 5000)
        MKLocalSearch(request: req).start { [weak self] resp, error in
            DispatchQueue.main.async {
                guard let self else { return }
                guard let item = resp?.mapItems.first else {
                    // No response at all usually means no internet; an empty one means no match.
                    self.status = resp == nil && error != nil
                        ? "Search failed. Check your internet connection."
                        : "Couldn't find \"\(place)\" nearby"
                    return
                }
                self.destination = item
                self.destinationName = item.name ?? place
                self.findRoute(to: item) { route in
                    guard let route else {
                        self.status = "No walking route found"
                        return
                    }
                    self.load(route, to: self.destinationName, live: live)
                }
            }
        }
    }

    // Asks Apple Maps for a walking route from where you are now.
    private func findRoute(to item: MKMapItem, done: @escaping (MKRoute?) -> Void) {
        let d = MKDirections.Request()
        d.source = MKMapItem.forCurrentLocation()
        d.destination = item
        d.transportType = .walking
        MKDirections(request: d).calculate { r, _ in
            DispatchQueue.main.async { done(r?.routes.first) }
        }
    }

    private func load(_ route: MKRoute, to name: String, live: Bool, isReroute: Bool = false) {
        self.route = route
        steps = route.steps.filter { !$0.instructions.isEmpty }
        stepIndex = steps.count > 1 ? 1 : 0
        demoIndex = stepIndex
        demoLabel = ""
        startLocation = location
        firedFar = false
        lastFire = .distantPast
        offRouteCount = 0
        metresFromRoute = 0
        closestToTurn = .infinity
        if live {
            isNavigating = true
            setBackground(true)
            status = "Walking to \(name)"
            say(isReroute ? "New route found." : "Starting route to \(name).")
        } else {
            status = "SIMULATED route to \(name) loaded. Tap Next turn to feel each one."
        }
        check()
    }

    func stop() {
        isNavigating = false
        setBackground(false)
        route = nil
        steps = []
        nextText = ""
        distance = 0
        demoLabel = ""
        rerouting = false
        offRouteCount = 0
        status = "Route ended"
    }

    private func setBackground(_ on: Bool) {
        // Needs the "location" background mode in Info.plist.
        manager.allowsBackgroundLocationUpdates = on
        manager.pausesLocationUpdatesAutomatically = !on
        manager.showsBackgroundLocationIndicator = on
    }

    private func say(_ text: String) {
        if speakTurns { announcer.speak(text) }
    }

    // MARK: Live GPS

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        location = locations.last
        check()
    }

    // Track the permission so the screen can explain what to do if it's off.
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        locationDenied = status == .denied || status == .restricted
        if locationDenied {
            self.status = "Location is off for HapticLab. Turn it on in Settings."
        } else if status == .authorizedWhenInUse || status == .authorizedAlways {
            // Start GPS as soon as permission is given, even if it was off when the app opened.
            manager.startUpdatingLocation()
            if self.status.hasPrefix("Location is off") { self.status = "Type or say a place, then tap Start" }
        }
    }

    // Where a step "happens": the turn point at its start, or the destination for the last step.
    private func targetPoint(of step: MKRoute.Step, isLast: Bool) -> CLLocation? {
        let count = step.polyline.pointCount
        guard count > 0 else { return nil }
        let c = step.polyline.points()[isLast ? count - 1 : 0].coordinate
        return CLLocation(latitude: c.latitude, longitude: c.longitude)
    }

    func check() {
        guard let loc = location, stepIndex < steps.count else { return }
        let step = steps[stepIndex]
        let isLast = stepIndex == steps.count - 1
        guard let target = targetPoint(of: step, isLast: isLast) else { return }
        let dist = loc.distance(from: target)
        let dir = Self.direction(for: step.instructions)
        distance = dist
        nextText = step.instructions
        nextDirection = dir

        guard liveOn, isNavigating else { return }
        if isOffRoute(loc) {
            reroute()
            return
        }
        // Remember how close you have got to this turn, to notice when you walk past it.
        let wasClosest = closestToTurn
        closestToTurn = min(closestToTurn, dist)
        if let s0 = startLocation, loc.distance(from: s0) < 20 { return }
        if Date().timeIntervalSince(lastFire) < 4 { return }

        // Inside the turn circle (grown for GPS error), or got close and now walking away: see TurnRule.
        if TurnRule.shouldFireNow(distance: dist, accuracy: loc.horizontalAccuracy,
                                  closestSoFar: wasClosest, firedFar: firedFar) {
            Logger(subsystem: "HapticLab", category: "nav").notice("Turn now at \(Int(dist)) m: \(step.instructions)")
            lastFire = Date()
            // Turn now = the urgent version (the one the quiz trains); on the final step the confirm taps mean "arrived".
            onSignal?(Signal(direction: dir, urgent: !isLast, far: false, confirm: isLast))
            stepIndex += 1
            firedFar = false
            closestToTurn = .infinity
            if isLast {
                say("You have arrived.")
                status = "You have arrived"
                nextText = ""
                distance = 0
                isNavigating = false
                setBackground(false)
            } else {
                say(step.instructions)
            }
        } else if dist < farRadius && !firedFar {
            firedFar = true
            lastFire = Date()
            Logger(subsystem: "HapticLab", category: "nav").notice("Far warning at \(Int(dist)) m: \(step.instructions)")
            onSignal?(Signal(direction: dir, urgent: false, far: true))
            let metres = Int((dist / 10).rounded() * 10)
            say("In \(metres) metres, \(step.instructions)")
        }
    }

    // MARK: Off route

    // Off route = 3 GPS readings in a row that are clearly away from the route line,
    // even after allowing for GPS error. One bad reading is ignored.
    private func isOffRoute(_ loc: CLLocation) -> Bool {
        guard let route, !rerouting, loc.horizontalAccuracy >= 0 else { return false }
        let fromRoute = Self.distance(from: loc, to: route.polyline)
        metresFromRoute = Int(fromRoute)
        // A very blurry reading (worse than 50 m) can't tell us anything: skip it without resetting the count.
        guard loc.horizontalAccuracy <= 50, Date().timeIntervalSince(lastReroute) > 15 else { return false }
        // Allow for GPS error, but at most 15 m, so a blurry city signal can't hide a real wrong turn.
        let gap = fromRoute - min(loc.horizontalAccuracy, 15)
        offRouteCount = gap > offRouteRadius ? offRouteCount + 1 : 0
        return offRouteCount >= 3
    }

    // Warn with the off-route rattle, then ask Apple Maps for a new route from here.
    private func reroute() {
        guard let destination else { return }
        rerouting = true
        offRouteCount = 0
        lastReroute = Date()
        lastFire = Date()
        onSignal?(Signal(direction: .straight, urgent: false, offRoute: true))
        say("You're off the route. Finding a new one.")
        Logger(subsystem: "HapticLab", category: "nav").notice("Off route: finding a new route")
        status = "Off route. Finding a new route..."
        findRoute(to: destination) { [weak self] route in
            guard let self, self.isNavigating else { return }   // ignore if the route was ended meanwhile
            self.rerouting = false
            guard let route else {
                self.status = "Couldn't find a new route. Will try again in a moment."
                return
            }
            self.load(route, to: self.destinationName, live: true, isReroute: true)
        }
    }

    // Shortest distance in metres from a point to a route line.
    // Checks each straight piece of the line and keeps the closest.
    static func distance(from loc: CLLocation, to line: MKPolyline) -> Double {
        let p = MKMapPoint(loc.coordinate)
        let pts = line.points()
        guard line.pointCount > 0 else { return .infinity }
        var best = p.distance(to: pts[0])
        for i in 1..<line.pointCount {
            let a = pts[i - 1], b = pts[i]
            let dx = b.x - a.x, dy = b.y - a.y
            let len2 = dx * dx + dy * dy
            // How far along the piece the closest point is: 0 = at a, 1 = at b.
            let t = len2 == 0 ? 0 : max(0, min(1, ((p.x - a.x) * dx + (p.y - a.y) * dy) / len2))
            best = min(best, p.distance(to: MKMapPoint(x: a.x + t * dx, y: a.y + t * dy)))
        }
        return best
    }

    // MARK: Demo

    func demoNext() {
        liveOn = false
        guard !steps.isEmpty else {
            demoLabel = "Load a route first"
            return
        }
        guard demoIndex < steps.count else {
            demoLabel = "Demo finished. Load the route again to restart."
            return
        }
        let step = steps[demoIndex]
        let isLast = demoIndex == steps.count - 1
        let dir = Self.direction(for: step.instructions)
        nextText = step.instructions
        nextDirection = dir
        demoLabel = "SIMULATED · Coming up: " + step.instructions
        onSignal?(Signal(direction: dir, urgent: false, far: true))
        say("Coming up, \(step.instructions)")
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
            guard let self else { return }
            self.onSignal?(Signal(direction: dir, urgent: !isLast, far: false, confirm: isLast))
            self.demoLabel = (isLast ? "SIMULATED · Arrived: " : "SIMULATED · Now: ") + step.instructions
            self.say(isLast ? "You have arrived." : step.instructions)
        }
        demoIndex += 1
    }
}
