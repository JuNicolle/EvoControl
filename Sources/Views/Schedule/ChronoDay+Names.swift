extension ChronoDay {
    var name: String {
        switch self {
        case .monday: "Lundi"
        case .tuesday: "Mardi"
        case .wednesday: "Mercredi"
        case .thursday: "Jeudi"
        case .friday: "Vendredi"
        case .saturday: "Samedi"
        case .sunday: "Dimanche"
        }
    }

    var shortName: String { String(name.prefix(3)) }
}
