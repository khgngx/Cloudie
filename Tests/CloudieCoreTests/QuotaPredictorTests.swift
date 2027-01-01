import XCTest
@testable import CloudieCore

final class QuotaPredictorTests: XCTestCase {
    private let base = Date(timeIntervalSince1970: 1_700_000_000)

    private func sample(_ percent: Int, minutesAfterBase: Double) -> UsageSample {
        UsageSample(
            date: base.addingTimeInterval(minutesAfterBase * 60),
            provider: ProviderID.claude.rawValue,
            group: "Default",
            window: "Session",
            percent: percent
        )
    }

    func testPredictsFullBeforeResetWithControlledClock() {
        let now = base.addingTimeInterval(30 * 60)
        let resetsAt = base.addingTimeInterval(180 * 60)
        // +20% in 30 min => 40%/hr => remaining 60% takes 90 min => full at base + 120 min
        let samples = [
            sample(20, minutesAfterBase: 0),
            sample(40, minutesAfterBase: 30)
        ]

        let prediction = QuotaPredictor.predict(samples: samples, resetsAt: resetsAt, now: now)
        XCTAssertNotNil(prediction)
        XCTAssertEqual(prediction?.fullAt, base.addingTimeInterval(120 * 60))
        XCTAssertEqual(prediction?.percentPerHour ?? 0, 40, accuracy: 0.01)
    }

    func testReturnsNilWhenNotEnoughData() {
        let now = base.addingTimeInterval(10 * 60)
        let resetsAt = base.addingTimeInterval(180 * 60)
        let single = [sample(20, minutesAfterBase: 0)]

        XCTAssertNil(QuotaPredictor.predict(samples: single, resetsAt: resetsAt, now: now))
    }

    func testReturnsNilWhenLimitIsReachedAfterReset() {
        let now = base.addingTimeInterval(30 * 60)
        let resetsAt = base.addingTimeInterval(60 * 60)
        // Slow pace: +5% in 30 min => 10%/hr => won't hit 100% before reset
        let samples = [
            sample(10, minutesAfterBase: 0),
            sample(15, minutesAfterBase: 30)
        ]

        XCTAssertNil(QuotaPredictor.predict(samples: samples, resetsAt: resetsAt, now: now))
    }

    func testIgnoresSamplesBeforeResetDrop() {
        let now = base.addingTimeInterval(60 * 60)
        let resetsAt = base.addingTimeInterval(240 * 60)
        let samples = [
            sample(80, minutesAfterBase: 0),
            sample(90, minutesAfterBase: 10),
            sample(10, minutesAfterBase: 30),
            sample(30, minutesAfterBase: 60)
        ]

        let prediction = QuotaPredictor.predict(samples: samples, resetsAt: resetsAt, now: now)
        XCTAssertNotNil(prediction)
        // After reset: +20% in 30 min => 40%/hr => remaining 70% takes 105 min => base + 165 min
        XCTAssertEqual(prediction?.fullAt, base.addingTimeInterval(165 * 60))
    }

    func testLabelFormatsInGivenTimeZone() {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let prediction = QuotaPredictor.Prediction(fullAt: date, percentPerHour: 40)
        let label = prediction.label(timeZone: TimeZone(secondsFromGMT: 0)!)
        XCTAssertTrue(label.hasPrefix("at this pace, full at "))
    }

    func testSessionForecastUsesOnlyItsOwnLineAndTheCurrentReading() {
        func snapshot(_ session: Double, _ weekly: Double) -> UsageSnapshot {
            UsageSnapshot(groups: [UsageGroup(
                name: "Claude", session: UsageMeter(percent: session, resetsAt: base.addingTimeInterval(4 * 3600)),
                weekly: UsageMeter(percent: weekly, resetsAt: nil))])
        }
        var history = UsageHistory()
        history.record(snapshot(20, 90), provider: .claude, at: base)
        history.record(snapshot(95, 95), provider: .antigravity, at: base)
        let now = base.addingTimeInterval(30 * 60)
        let forecast = QuotaPredictor.sessionForecast(history: history, provider: .claude,
                                                      group: snapshot(40, 91).groups[0], updatedAt: now, now: now)
        XCTAssertEqual(forecast?.fullAt, base.addingTimeInterval(120 * 60))
        // A single reading is not enough.
        XCTAssertNil(QuotaPredictor.sessionForecast(history: UsageHistory(), provider: .claude,
                                                    group: snapshot(40, 91).groups[0], updatedAt: now, now: now))
    }
}
