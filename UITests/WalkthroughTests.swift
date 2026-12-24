import XCTest

/// Uses the app the way a person would, on the simulator's sample photos.
/// Each step keeps a screenshot in the test report.
@MainActor
final class WalkthroughTests: XCTestCase {
    private let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
        app.launchArguments = ["-camera", "weekender"]
        app.launch()
        XCTAssertTrue(shutter.waitForExistence(timeout: 20))
    }

    private var shutter: XCUIElement { app.buttons["Take picture"] }
    private var record: XCUIElement { app.buttons["Start recording"] }
    private var roll: XCUIElement { app.buttons["Open the roll"] }

    private func keep(_ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func pick(_ camera: String) {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Camera: '")).firstMatch.tap()
        let cell = app.buttons[camera]
        for _ in 0..<8 where !cell.isHittable { app.swipeUp() }
        cell.tap()
        XCTAssertTrue(app.buttons["Camera: \(camera)"].waitForExistence(timeout: 5))
    }

    private func waitForPrints(_ count: Int) {
        let done = NSPredicate(format: "value == %@", "\(count)")
        expectation(for: done, evaluatedWith: roll)
        // The simulator encodes only a few frames of video a second.
        waitForExpectations(timeout: 90)
    }

    private var printCount: Int { Int(roll.value as? String ?? "") ?? 0 }

    func testTakeDevelopAndDelete() {
        let before = printCount
        shutter.tap()
        waitForPrints(before + 1)
        keep("camera")
        roll.tap()
        app.scrollViews.buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["Darkroom"].waitForExistence(timeout: 5))
        sleep(1)
        keep("print")
        app.buttons["Darkroom"].tap()
        XCTAssertTrue(app.buttons["Print"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Print"].isEnabled, "Nothing has changed yet")
        sleep(1)
        keep("darkroom film")
        app.buttons["Light"].tap()
        keep("darkroom light")
        app.buttons["Curves"].tap()
        let curve = app.otherElements["Tone curve"].firstMatch
        if curve.exists {
            curve.coordinate(withNormalizedOffset: .init(dx: 0.3, dy: 0.7))
                .press(forDuration: 0.1, thenDragTo: curve.coordinate(withNormalizedOffset: .init(dx: 0.3, dy: 0.5)))
        }
        sleep(1)
        keep("darkroom curves")
        app.buttons["Hues"].tap()
        keep("darkroom hues")
        app.buttons["Film"].tap()
        app.buttons["Shuffle grain, dust and leaks"].tap()
        app.buttons["Print"].tap()
        XCTAssertTrue(app.buttons["Darkroom"].waitForExistence(timeout: 40))
        sleep(1)
        keep("second print")
        app.buttons["Delete"].tap()
        app.buttons.matching(identifier: "Delete").allElementsBoundByIndex.last?.tap()
        sleep(1)
        app.launch()
        XCTAssertTrue(shutter.waitForExistence(timeout: 20))
        waitForPrints(before)
    }

    func testHalfFrameNeedsTwoPictures() {
        pick("Twosome")
        let before = printCount
        shutter.tap()
        XCTAssertTrue(app.buttons["1 of 2 pictures taken"].waitForExistence(timeout: 10))
        keep("half frame waiting")
        app.buttons["Switch between front and back camera"].tap()
        XCTAssertTrue(shutter.waitForExistence(timeout: 5))
        shutter.tap()
        waitForPrints(before + 1)
        roll.tap()
        app.scrollViews.buttons.firstMatch.tap()
        sleep(1)
        keep("half frame print")
    }

    func testDoubleExposure() {
        pick("Paloma")
        let before = printCount
        app.buttons["Double exposure"].tap()
        shutter.tap()
        sleep(1)
        app.buttons["Switch between front and back camera"].tap()
        sleep(1)
        keep("double exposure ghost")
        shutter.tap()
        waitForPrints(before + 1)
        roll.tap()
        app.scrollViews.buttons.firstMatch.tap()
        sleep(1)
        keep("double exposure print")
    }

    func testFourLensesAndWiggle() {
        pick("Quartet")
        let before = printCount
        shutter.tap()
        waitForPrints(before + 1)
        keep("four lenses")
        pick("Rocker")
        shutter.tap()
        waitForPrints(before + 2)
        roll.tap()
        app.scrollViews.buttons.firstMatch.tap()
        sleep(2)
        keep("wiggle")
    }

    func testClips() {
        for camera in ["Reel 8", "Cassette"] {
            pick(camera)
            XCTAssertTrue(record.waitForExistence(timeout: 5))
            let before = printCount
            sleep(1)
            record.tap()
            sleep(3)
            keep("recording \(camera)")
            app.buttons["Stop recording"].tap()
            waitForPrints(before + 1)
        }
        roll.tap()
        sleep(1)
        keep("roll")
        app.scrollViews.buttons.firstMatch.tap()
        sleep(2)
        keep("clip")
    }

    /// Leaving ends the clip and keeps it, and the camera is ready again on return.
    func testLeavingWhileRecording() {
        pick("Handout")
        XCTAssertTrue(record.waitForExistence(timeout: 5))
        var count = printCount
        for pause in [0, 3] {
            record.tap()
            sleep(2)
            XCUIDevice.shared.press(.home)
            sleep(UInt32(pause))
            app.activate()
            XCTAssertTrue(record.waitForExistence(timeout: 10))
            count += 1
            waitForPrints(count)
        }
        record.tap()
        sleep(2)
        app.buttons["Stop recording"].tap()
        waitForPrints(count + 1)
        keep("back from the home screen")
    }

    /// Held sideways with the home button side on the right, the top of the phone
    /// points left. Whatever is at the top of the screen belongs on the left of the clip.
    func testClipHeldSideways() {
        pick("Handout")
        XCTAssertTrue(record.waitForExistence(timeout: 5))
        let before = printCount
        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(1)
        keep("sideways finder")
        record.tap()
        sleep(2)
        app.buttons["Stop recording"].tap()
        waitForPrints(before + 1)
        XCUIDevice.shared.orientation = .portrait
        roll.tap()
        app.scrollViews.buttons.firstMatch.tap()
        sleep(2)
        keep("sideways clip")
    }

    func testShelfFilmAndSettings() {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Camera: '")).firstMatch.tap()
        sleep(1)
        keep("shelf")
        app.swipeUp()
        keep("shelf lower")
        app.buttons["Close"].tap()
        pick("Magpie")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Film: '")).firstMatch.tap()
        sleep(1)
        keep("film door")
        app.buttons["Done"].tap()
        let wheel = app.descendants(matching: .any)["wheel"].firstMatch
        wheel.swipeLeft()
        sleep(1)
        keep("exposure turned")
        app.buttons["Settings"].tap()
        sleep(1)
        keep("settings")
    }
}
