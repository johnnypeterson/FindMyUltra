//
//  FindMyUltraUITests.swift
//  FindMyUltraUITests
//
//  Created by Johnny Peterson on 10/5/23.
//

import XCTest

final class FindMyUltraUITests: XCTestCase {

    override func setUpWithError() throws {
        // Put setup code here. This method is called before the invocation of each test method in the class.

        // In UI tests it is usually best to stop immediately when a failure occurs.
        continueAfterFailure = false

        // In UI tests it’s important to set the initial state - such as interface orientation - required for your tests before they run. The setUp method is a good place to do this.
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    @MainActor func testExample() throws {
        // UI tests must launch the application that they test.
        let app = XCUIApplication()
        app.launch()

        // Use XCTAssert and related functions to verify your tests produce the correct results.
    }

    @MainActor func testLaunchPerformance() throws {
        if #available(macOS 10.15, iOS 13.0, tvOS 13.0, watchOS 7.0, *) {
            // This measures how long it takes to launch your application.
            measure(metrics: [XCTApplicationLaunchMetric()]) {
                XCUIApplication().launch()
            }
        }
    }
}

#if compiler(>=6.4) && targetEnvironment(simulator)
extension FindMyUltraUITests {
    @MainActor
    func testDuoFiltersAndList() throws {
        guard #available(iOS 27.0, *), let hinge = XCUIDevice.shared.hinge else {
            throw XCTSkip("Requires the iPhone Duo simulator")
        }
        let initialAngle = hinge.angle
        defer { hinge.angle = initialAngle }
        let app = XCUIApplication()
        app.launch()
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow Once"]
        if allow.waitForExistence(timeout: 3) { allow.tap() }
        let filters = app.buttons["Filters"].firstMatch
        XCTAssertTrue(filters.waitForExistence(timeout: 8))
        hinge.angle = 0
        func waitForDisplay(expanded: Bool) {
            let predicate = NSPredicate { _, _ in
                let frame = app.windows.firstMatch.frame
                return frame.width > 0 && (frame.width >= 600) == expanded
            }
            let resized = XCTNSPredicateExpectation(predicate: predicate, object: app)
            XCTAssertEqual(XCTWaiter.wait(for: [resized], timeout: 10), .completed)
        }
        waitForDisplay(expanded: false)
        filters.tap()
        let field = app.textFields["City or address"]
        XCTAssertTrue(field.waitForExistence(timeout: 4))
        hinge.angle = .pi
        waitForDisplay(expanded: true)
        XCTAssertTrue(field.exists)
        app.buttons["Cancel"].firstMatch.tap()
        app.buttons["List"].firstMatch.tap()
        XCTAssertTrue(app.searchFields.firstMatch.waitForExistence(timeout: 5))
        hinge.angle = 0
        waitForDisplay(expanded: false)
        XCTAssertTrue(filters.waitForExistence(timeout: 5))
        filters.tap()
        XCTAssertTrue(field.waitForExistence(timeout: 4))
        app.buttons["Apply"].firstMatch.tap()
        XCTAssertTrue(app.searchFields.firstMatch.waitForExistence(timeout: 5))
    }
}
#endif
