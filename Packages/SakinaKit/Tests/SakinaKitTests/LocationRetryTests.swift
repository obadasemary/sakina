import SakinaKit
import Testing

struct LocationRetryTests {
    @Test func waitsLongerAfterEachFailureUpToAQuarterHour() {
        var retry = LocationRetry()
        let delays = (0..<5).map { _ in retry.nextDelay() }
        #expect(delays == [.seconds(60), .seconds(300), .seconds(900), .seconds(900), .seconds(900)])
    }

    @Test func startsOverAfterAReset() {
        var retry = LocationRetry()
        _ = retry.nextDelay()
        _ = retry.nextDelay()
        retry.reset()
        #expect(retry.nextDelay() == .seconds(60))
    }
}
