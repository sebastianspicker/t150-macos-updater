import Foundation
import T150Core

enum EngineClient {
    static func tool(_ name: String) throws -> URL {
        guard let resources = Bundle.main.resourceURL else { throw UpdaterError.missingTool(name) }
        let url = resources.appendingPathComponent("Tools").appendingPathComponent(name)
        guard FileManager.default.isExecutableFile(atPath: url.path) else { throw UpdaterError.missingTool(name) }
        return url
    }

    static func run(_ operation: String, session: URL, extra: [String] = []) throws -> EngineResult {
        let engine: URL
        do { engine = try tool("t150-engine") } catch { throw EngineRefusal(code: "not_started", message: error.localizedDescription) }
        return try run(operation, session: session, extra: extra, engine: engine)
    }

    static func run(_ operation: String, session: URL, extra: [String], engine: URL) throws -> EngineResult {
        let identifier = UUID().uuidString
        let resultURL = session.appendingPathComponent("\(operation)-\(identifier)-result.json")
        let logURL = session.appendingPathComponent("\(operation)-\(identifier)-console.log")
        let args = operation == "status" ? [operation] : [operation, "--session", session.path]
        let status: Int32
        // Without a timeout, ChildProcess only fails before the tool runs: the wheel was not touched by this call.
        do { status = try ChildProcess.run(executable: engine, arguments: args + extra + ["--result", resultURL.path], log: logURL) }
        catch { throw EngineRefusal(code: "not_started", message: error.localizedDescription) }
        // A missing, cut-off or contradictory result is one and the same case: no result.
        guard let data = try? PrivateFiles.readRegular(resultURL, maximum: 128 * 1024),
              let result = try? JSONDecoder().decode(EngineResult.self, from: data),
              result.schema == 1, result.operation == operation, !result.ok || status == 0 else {
            throw EngineRefusal(code: "no_result", message: "The device tool ended without a complete result (exit \(status)). See \(logURL.lastPathComponent).")
        }
        return result
    }
}
