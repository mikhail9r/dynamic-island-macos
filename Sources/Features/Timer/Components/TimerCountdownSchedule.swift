import Foundation

nonisolated enum TimerCountdownSchedule {

    static func start(endDate: Date, now: Date) -> Date {
        let remaining = endDate.timeIntervalSince(now)
        guard remaining > 0 else { return endDate }

        let wholeSeconds = remaining.rounded()
        let offset = abs(remaining - wholeSeconds) < 0.000_001 ? wholeSeconds : remaining.rounded(.up)

        let start = endDate.addingTimeInterval(-offset)

        return min(start, now)
    }

    static func displayedSeconds(remaining: TimeInterval, flipOffset: TimeInterval) -> Int {

        max(0, Int(((remaining - flipOffset) - 0.000_001).rounded(.up)))
    }
}
