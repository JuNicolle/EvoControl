import Foundation

enum StoveBLEError: LocalizedError, CustomLocalizedStringResourceConvertible, Equatable {
    case notConnected
    case timeout
    case unexpectedResponse
    case rejected(String)
    /// The stove understood the command but refused it; the value is the exception code.
    case modbusException(UInt8)

    var localizedStringResource: LocalizedStringResource { "\(errorDescription ?? "")" }

    var errorDescription: String? {
        switch self {
        case .notConnected: "Non connecté au poêle."
        case .timeout: "Le poêle n'a pas répondu à temps."
        case .unexpectedResponse: "Réponse du poêle illisible."
        case .rejected(let reason): reason
        case .modbusException(let code): "Le poêle a refusé la commande (code Modbus \(code))."
        }
    }
}
