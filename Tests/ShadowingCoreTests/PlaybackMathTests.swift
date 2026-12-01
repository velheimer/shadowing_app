import XCTest
#if SWIFT_PACKAGE
@testable import ShadowingCore
#else
@testable import Shadowing
#endif

final class PlaybackMathTests: XCTestCase {
    func testSeekClampsAtBothEndsAndRejectsInvalidValues() {
        XCTAssertEqual(PlaybackMath.clampedTime(-10, duration: 60), 0)
        XCTAssertEqual(PlaybackMath.clampedTime(85, duration: 60), 60)
        XCTAssertEqual(PlaybackMath.clampedTime(12.5, duration: 60), 12.5)
        XCTAssertEqual(PlaybackMath.clampedTime(.nan, duration: 60), 0)
        XCTAssertEqual(PlaybackMath.clampedTime(.infinity, duration: 60), 0)
        XCTAssertEqual(PlaybackMath.clampedTime(10, duration: 0), 0)
        XCTAssertEqual(PlaybackMath.clampedTime(10, duration: -.infinity), 0)
    }

    func testTimeLabelsHandleLongAudioAndInvalidDurations() {
        XCTAssertEqual(PlaybackMath.timeLabel(0), "0:00")
        XCTAssertEqual(PlaybackMath.timeLabel(65.9), "1:05")
        XCTAssertEqual(PlaybackMath.timeLabel(3_661), "1:01:01")
        XCTAssertEqual(PlaybackMath.timeLabel(-3), "0:00")
        XCTAssertEqual(PlaybackMath.timeLabel(.nan), "0:00")
        XCTAssertEqual(PlaybackMath.timeLabel(.infinity), "0:00")
    }
}

