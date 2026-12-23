import Adhan

public enum PrayerMethodPreset: String, CaseIterable, Codable, Sendable {
    case egypt, saudi, kuwait, jordan, algeria, turkey, muslimWorldLeague

    public static func forCountry(_ isoCode: String?) -> PrayerMethodPreset {
        switch isoCode?.uppercased() {
        case "EG": .egypt
        case "SA": .saudi
        case "KW": .kuwait
        case "JO": .jordan
        case "DZ": .algeria
        case "TR": .turkey
        default: .muslimWorldLeague
        }
    }

    var parameters: CalculationParameters {
        switch self {
        case .egypt: CalculationMethod.egyptian.params
        case .saudi: CalculationMethod.ummAlQura.params
        case .kuwait: CalculationMethod.kuwait.params
        case .jordan: Self.custom(fajrAngle: 18, ishaAngle: 18)
        case .algeria: Self.custom(fajrAngle: 18, ishaAngle: 17)
        case .turkey: CalculationMethod.turkey.params
        case .muslimWorldLeague: CalculationMethod.muslimWorldLeague.params
        }
    }

    private static func custom(fajrAngle: Double, ishaAngle: Double) -> CalculationParameters {
        var parameters = CalculationMethod.other.params
        parameters.fajrAngle = fajrAngle
        parameters.ishaAngle = ishaAngle
        return parameters
    }
}
