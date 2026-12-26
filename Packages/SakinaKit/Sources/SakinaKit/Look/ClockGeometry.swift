import Foundation

public enum ClockGeometry {
    private static let lunarMonth = 29.53

    public static func hands(hour: Int, minute: Int) -> (hour: Double, minute: Double) {
        (Double(hour % 12) * 30 + Double(minute) / 2, Double(minute) * 6)
    }

    public static func dayAngle(hour: Int, minute: Int) -> Double {
        (Double(hour * 60 + minute) / 4 + 180).truncatingRemainder(dividingBy: 360)
    }

    public static func sun(at now: Date, in day: SkyDay) -> (isDay: Bool, progress: Double) {
        if now < day.sunrise {
            return (false, now.share(from: day.previousMaghrib, to: day.sunrise))
        }
        if now < day.maghrib {
            return (true, now.share(from: day.sunrise, to: day.maghrib))
        }
        return (false, now.share(from: day.maghrib, to: day.nextSunrise))
    }

    public static func moonPhase(hijriDay: Int) -> Double {
        Double(hijriDay - 1) / lunarMonth
    }

    public static func beads(hour: Int, minute: Int) -> (done: Int, current: Double) {
        ((hour + 11) % 12, Double(minute) / 60)
    }
}
