//
//  FindMyUltraTests.swift
//  FindMyUltraTests
//
//  Created by Johnny Peterson on 10/5/23.
//

import XCTest
import MapKit
@testable import FindMyUltra

@MainActor
final class FindMyUltraTests: XCTestCase {

    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    func testExample() throws {
        // This is an example of a functional test case.
        // Use XCTAssert and related functions to verify your tests produce the correct results.
        // Any test you write for XCTest can be annotated as throws and async.
        // Mark your test throws to produce an unexpected failure when your test encounters an uncaught error.
        // Mark your test async to allow awaiting for asynchronous code to complete. Check the results with assertions afterwards.
    }

    func testPerformanceExample() throws {
        // This is an example of a performance test case.
        self.measure {
            // Put the code you want to measure the time of here.
        }
    }

    func testRequestIncludesAnnotationQueryItems() throws {
        let viewModel = MapViewModel()
        let latitude = 37.0
        let longitude = -122.0
        viewModel.annotationItems = [AnnotationItem(latitude: latitude, longitude: longitude)]
        viewModel.searchRadius = .twoHundred

        let request = viewModel.request()
        guard let url = request.url,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let queryItems = components.queryItems else {
            XCTFail("Missing url or query items")
            return
        }

        let queryDictionary = Dictionary(uniqueKeysWithValues: queryItems.map { ($0.name, $0.value) })

        XCTAssertEqual(queryDictionary["lat"], String(describing: latitude))
        XCTAssertEqual(queryDictionary["lng"], String(describing: longitude))
        XCTAssertEqual(queryDictionary["mi"], viewModel.searchRadius.network)
    }

    /// Test that the request uses the region's center coordinate after a location update, 
    /// instead of the default starting location.
    func testRequestUsesRegionCenterAfterLocationUpdate() throws {
        let viewModel = MapViewModel()
        let updatedLatitude = 34.0
        let updatedLongitude = -81.0
        viewModel.region = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: updatedLatitude, longitude: updatedLongitude),
            span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
        )
        viewModel.searchRadius = .twoHundred

        let request = viewModel.request()
        guard let url = request.url,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let queryItems = components.queryItems else {
            XCTFail("Missing url or query items")
            return
        }

        let queryDictionary = Dictionary(uniqueKeysWithValues: queryItems.map { ($0.name, $0.value) })

        XCTAssertEqual(queryDictionary["lat"], String(describing: updatedLatitude))
        XCTAssertEqual(queryDictionary["lng"], String(describing: updatedLongitude))
    }

}

final class RunSignupTests: XCTestCase {
    func testConfiguredReferral() throws {
        XCTAssertFalse(RunSignup.token.isEmpty)
        let url = try XCTUnwrap(RunSignup.registration("https://runsignup.com/Race/Test", token: RunSignup.token))
        let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
        XCTAssertEqual(query?.first?.name, "aflt_token")
        XCTAssertEqual(query?.first?.value, RunSignup.token)
    }

    func testReferralAndDestination() throws {
        let link = "https://runsignup.com/Race/CA/Test?race=2&aflt_token=old"
        let url = try XCTUnwrap(RunSignup.registration(link, token: "demo&test"))
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
        XCTAssertEqual(items, [URLQueryItem(name: "race", value: "2"),
                               URLQueryItem(name: "aflt_token", value: "demo&test")])
        XCTAssertEqual(RunSignup.registration(link, token: "")?.query, "race=2")
        XCTAssertNil(RunSignup.registration("https://runsignup.com.example.org", token: "demo"))
    }

    func testRaceMappingAndFilters() throws {
        let json = """
        {"races":[{"race":{"race_id":42,"name":"Trail","url":"https://runsignup.com/Race/Test",
        "next_date":"05/30/2027","is_registration_open":"T",
        "address":{"zipcode":"94602-1234","country_code":"US","city":"Oakland"},
        "events":[{"distance":"50K","event_type":"trail_race"},{"distance":"100 Miles","event_type":"bike_ride"},
        {"distance":"26.2 Miles","event_type":"running_race"}]}}]}
        """
        let page = try JSONDecoder().decode(RunSignup.Page.self, from: Data(json.utf8))
        let race = try XCTUnwrap(page.races.first?.race)
        let points = RunSignup.points
        let center = try XCTUnwrap(points["94602"])
        let event = try XCTUnwrap(race.event(points: points, center: center, radius: 25, month: 5, bucket: 3))
        XCTAssertEqual(event.id, -42)
        XCTAssertEqual(event.provider, "RunSignup")
        XCTAssertEqual(event.distances, "50K")
        XCTAssertNil(race.event(points: points, center: center, radius: 25, month: 4, bucket: 0))
        XCTAssertNil(race.event(points: points, center: center, radius: 25, month: 0, bucket: 6))
        XCTAssertNil(race.event(points: points, center: .init(lat: 40, lon: -75), radius: 25, month: 0, bucket: 0))
    }
}

final class RaceMergeTests: XCTestCase {
    private func race(_ id: Int, _ name: String, date: String = "04/17/2027", city: String = "Reedley",
                      latitude: String = "36.658709") -> Event {
        Event(bannerID: "", cancelled: false, city: city, distanceCategories: .ultra,
              distances: "100 Miles", eventDate: date, eventDateEnd: nil, eventDateID: id,
              eventDateOriginal: date, eventDistances: nil, id: id, eventImages: [],
              eventName: name, eventType: 0, eventWebsite: "https://runsignup.com/Race/CA/Reedley/SilverMoonRace",
              groupID: 0, groupName: nil, latitude: latitude, location: "", longitude: "-119.401274",
              postponed: false, state: "CA", virtualEvent: false)
    }

    func testOnePinWithBothDestinations() throws {
        let ultra = race(42, "Silver Moon Race", date: "4/17/2027", latitude: "36.6141")
        let run = race(-42, "2027 Silver Moon Race: Kings River")
        let result = Event.merged(ultra: [ultra], run: [run])
        XCTAssertEqual(result.count, 1)
        let merged = try XCTUnwrap(result.first)
        XCTAssertEqual(merged.id, ultra.id)
        XCTAssertEqual(merged.latitude, ultra.latitude)
        XCTAssertTrue(merged.matchesSearch("Kings River"))
        XCTAssertEqual(merged.ultraSignupURL?.absoluteString, "https://ultrasignup.com/register.aspx?eid=42")
        XCTAssertEqual(merged.runSignupURL, run.runSignupURL)
        XCTAssertTrue(merged.runSignupURL?.query?.contains("aflt_token=") == true)
        XCTAssertNil(ultra.runSignupURL)
        XCTAssertNil(run.ultraSignupURL)
    }

    func testRegistrationClicksSeparateChoiceFromAvailability() throws {
        let ultra = race(42, "Silver Moon Race")
        let run = race(-99, "Silver Moon Race: Kings River")
        let merged = try XCTUnwrap(Event.merged(ultra: [ultra], run: [run]).first)
        var clicks = [[String: String]]()
        func record(_ name: String, _ values: [String: Any]) {
            XCTAssertEqual(name, "registration_click")
            clicks.append(values.compactMapValues { $0 as? String })
        }
        RegistrationAnalytics.click(merged, provider: .runSignup, log: record)
        RegistrationAnalytics.click(merged, provider: .ultraSignup, log: record)
        RegistrationAnalytics.click(ultra, provider: .ultraSignup, log: record)
        RegistrationAnalytics.click(run, provider: .runSignup, log: record)
        RegistrationAnalytics.click(ultra, provider: .runSignup, log: record)
        XCTAssertEqual(clicks.map { $0["provider_options"] }, ["both", "both", "single", "single"])
        XCTAssertEqual(clicks.map { $0["registration_provider"] }, ["RunSignup", "UltraSignup", "UltraSignup", "RunSignup"])
        XCTAssertEqual(clicks.map { $0["race_id"] }, ["us_42", "us_42", "us_42", "rs_99"])
        XCTAssertEqual(clicks.map { $0["affiliate_link"] }, ["yes", "no", "no", "yes"])
        XCTAssertEqual(clicks.first?["race_name"], ultra.eventName)
        XCTAssertFalse(clicks.description.contains("aflt_token"))
        XCTAssertFalse(clicks.description.contains(RunSignup.token))
    }

    func testSeparateAndAmbiguousRacesStayVisible() {
        let ultra = race(1, "Silver Moon Race")
        let others = [race(-1, "Silver Moon Race", date: "04/18/2027"),
                      race(-2, "Silver Moon Race", city: "Oakland", latitude: "37.8"),
                      race(-3, "Silver Moon Relay")]
        XCTAssertEqual(Event.merged(ultra: [ultra], run: others).count, 4)
        let a = race(-4, "SILVER-MOON RACE")
        let b = race(-5, "Silver Moon Race: Kings River")
        XCTAssertEqual(Event.merged(ultra: [ultra], run: [a]).count, 1)
        XCTAssertEqual(Event.merged(ultra: [ultra], run: [a, b]).count, 3)
        XCTAssertEqual(Event.merged(ultra: [ultra, race(2, "Silver Moon Race")], run: [a]).count, 3)
    }
}
