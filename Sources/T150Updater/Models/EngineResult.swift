import Foundation

struct EngineResult: Decodable {
    struct Device: Decodable {
        let pid: Int?
        let applicationVersion: Int?
    }
    struct Run: Decodable {
        let address: Int
        let length: Int
    }
    let schema: Int
    let operation: String
    let ok: Bool
    let code: String
    let message: String
    let state: String?
    let profile: String?
    /// "unchanged", "uncertain" or "verified"; see UpdateOutcome.
    let flash: String?
    let device: Device?
    let plan: [Run]?
    let restartIssued: Bool?
}

/// The engine refused or stopped. `code` selects the text; `message` is shown as a detail.
struct EngineRefusal: LocalizedError {
    let code: String
    let message: String
    var errorDescription: String? { message }
}
