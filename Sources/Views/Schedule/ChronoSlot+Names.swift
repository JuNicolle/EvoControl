extension ChronoSlot {
    /// In manual mode the two settings are power levels instead of temperatures.
    func name(in program: ChronoProgram) -> String {
        switch (self, program) {
        case (.off, _): "Éteint"
        case (.economy, .temperature): "Éco"
        case (.comfort, .temperature): "Confort"
        case (.economy, .power): "Puissance 1"
        case (.comfort, .power): "Puissance 5"
        }
    }

    var systemImage: String {
        switch self {
        case .off: "moon.fill"
        case .economy: "leaf.fill"
        case .comfort: "flame.fill"
        }
    }
}
