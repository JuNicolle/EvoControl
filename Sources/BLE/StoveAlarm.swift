import Foundation

/// What an alarm number means.
///
/// The number read from the stove is the "Axx" code of the manual: the official app
/// numbers its alarms the same way. Texts come from the Cherie 9/11 Evo manual
/// ("Signalement d'éventuelles causes de blocage"); the codes that manual does not
/// list are named after the official app, and get no advice of their own.
struct StoveAlarm: Equatable, Sendable {
    let code: UInt8
    let title: String
    let cause: String?
    let actions: [String]

    /// As displayed by the stove: "A04".
    var label: String { String(format: "A%02d", code) }

    private static let technician = "Contactez le technicien."

    init(code: UInt8) {
        self.code = code
        (title, cause, actions) = Self.manual(code) ?? Self.appOnly(code)
    }

    private typealias Text = (title: String, cause: String?, actions: [String])

    private static func manual(_ code: UInt8) -> Text? {
        switch code {
        case 1:
            ("Débit d'air insuffisant",
             "Le débit d'air de combustion en entrée est inférieur au niveau prévu.",
             ["Vérifiez que la porte du foyer est bien fermée.",
              "Vérifiez que l'entretien du poêle est à jour.",
              "Vérifiez la propreté de l'évacuation des fumées et du conduit d'arrivée d'air."])
        case 2:
            ("Ventilateur de fumées",
             "La carte ne détecte pas la bonne vitesse de rotation du ventilateur de fumées.",
             [technician])
        case 3:
            ("Absence de flamme",
             "La température des fumées est trop basse : le poêle considère qu'il n'y a plus de flamme.",
             ["Vérifiez qu'il reste des granulés dans le réservoir.", technician])
        case 4:
            ("Échec de l'allumage",
             "L'allumage n'a pas abouti dans le délai prévu.",
             ["Si la flamme n'est pas apparue, contrôlez la position et la propreté du creuset.",
              "Contrôlez la présence de granulés dans le réservoir et le creuset.",
              "Avant tout essai avec un allume-feu, contactez le technicien."])
        case 5:
            ("Capteur de débit d'air", "Le capteur qui mesure le débit d'air est cassé.", [technician])
        case 6:
            ("Sonde des fumées",
             "La sonde de température des fumées est cassée ou débranchée.",
             [technician])
        case 7:
            ("Fumées trop chaudes",
             "La température maximale des fumées est dépassée.",
             ["Contrôlez le type de granulés.", technician])
        case 8:
            ("Surchauffe du poêle",
             "La température dans le poêle est excessive.",
             ["Contrôlez le type de granulés.", technician])
        case 9:
            ("Motoréducteur en panne", "Le motoréducteur est cassé.", [technician])
        case 10:
            ("Carte électronique en surchauffe", "La carte électronique est trop chaude.", [technician])
        case 11:
            ("Pressostat de sécurité",
             "Le pressostat de sécurité s'est déclenché.",
             ["Vérifiez la propreté du poêle et du tuyau d'évacuation des fumées.", technician])
        case 12:
            ("Sonde d'ambiance",
             "La sonde de température ambiante est en panne. Le poêle fonctionne en manuel.",
             [technician])
        case 14:
            ("Sonde de la canalisation",
             "La sonde de température de la pièce canalisée est en panne. Le poêle fonctionne en manuel.",
             [technician])
        case 20:
            ("Motoréducteur en panne", "Extinction sur panne du motoréducteur.", [technician])
        default:
            nil
        }
    }

    private static func appOnly(_ code: UInt8) -> Text {
        let title =
            switch code {
            case 13: "Sonde de la pièce 2"
            case 15: "Sécurité thermique de l'eau"
            case 16: "Capteur de pression d'eau"
            case 17: "Sonde extérieure"
            case 18: "Sonde du ballon tampon"
            case 19: "Nettoyage du creuset"
            case 21: "Coupure de courant"
            case 22: "Porte ouverte"
            case 23: "Panneau de cheminée en surchauffe"
            case 24: "Fusible de la carte électronique"
            default: "Alarme inconnue"
            }
        return (title, nil, ["Consultez la notice ou contactez le technicien."])
    }
}
