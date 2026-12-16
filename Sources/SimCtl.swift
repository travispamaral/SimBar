import AppKit
import Foundation

// MARK: - Models

struct SimDevice: Identifiable, Hashable, Sendable {
    let udid: String
    let name: String
    let state: String            // "Booted" / "Shutdown" / "Booting" / "Shutting Down"
    let isAvailable: Bool
    let dataPathSize: Int64
    let lastBootedAt: Date?
    let runtimeName: String      // e.g. "iOS 26.2"

    var id: String { udid }
    var isBooted: Bool { state == "Booted" }
    var shortUDID: String { String(udid.prefix(8)) }
}

struct SimDeviceType: Identifiable, Hashable, Sendable {
    let identifier: String
    let name: String
    var id: String { identifier }
}

struct SimRuntime: Identifiable, Hashable, Sendable {
    let identifier: String
    let name: String
    let isAvailable: Bool
    var id: String { identifier }
}

enum SimAppearance: String, Sendable {
    case light
    case dark

    var toggled: SimAppearance {
        self == .dark ? .light : .dark
    }
}

// MARK: - simctl wrapper

enum SimCtl {
    struct CommandError: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    @discardableResult
    static func run(_ args: [String]) throws -> Data {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/xcrun")
        process.arguments = ["simctl"] + args

        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errPipe

        try process.run()

        // Read stdout and stderr concurrently to avoid pipe buffer deadlocks.
        var outData = Data()
        var errData = Data()
        let group = DispatchGroup()

        group.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            outData = outPipe.fileHandleForReading.readDataToEndOfFile()
            group.leave()
        }

        group.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            errData = errPipe.fileHandleForReading.readDataToEndOfFile()
            group.leave()
        }

        group.wait()
        process.waitUntilExit()

        guard process.terminationStatus == 0 else {
            let msg = String(data: errData, encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            throw CommandError(message: (msg?.isEmpty == false ? msg! : "simctl failed (exit \(process.terminationStatus))"))
        }
        return outData
    }

    static func runtimeDisplayName(_ key: String) -> String {
        // com.apple.CoreSimulator.SimRuntime.iOS-26-2 -> iOS 26.2
        let raw = key.components(separatedBy: ".").last ?? key
        let parts = raw.components(separatedBy: "-")
        guard parts.count >= 2 else { return raw }
        return parts[0] + " " + parts.dropFirst().joined(separator: ".")
    }

    static func listDevices() throws -> [SimDevice] {
        let data = try run(["list", "devices", "--json"])
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let devices = root["devices"] as? [String: [[String: Any]]] else { return [] }
        let iso = ISO8601DateFormatter()
        var result: [SimDevice] = []
        for (runtimeKey, list) in devices {
            let runtimeName = runtimeDisplayName(runtimeKey)
            for d in list {
                result.append(SimDevice(
                    udid: d["udid"] as? String ?? "",
                    name: d["name"] as? String ?? "Unknown",
                    state: d["state"] as? String ?? "Unknown",
                    isAvailable: d["isAvailable"] as? Bool ?? false,
                    dataPathSize: (d["dataPathSize"] as? NSNumber)?.int64Value ?? 0,
                    lastBootedAt: (d["lastBootedAt"] as? String).flatMap { iso.date(from: $0) },
                    runtimeName: runtimeName
                ))
            }
        }
        return result
    }

    static func listDeviceTypes() throws -> [SimDeviceType] {
        let data = try run(["list", "devicetypes", "--json"])
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let types = root["devicetypes"] as? [[String: Any]] else { return [] }
        return types.compactMap { t in
            guard let id = t["identifier"] as? String, let name = t["name"] as? String else { return nil }
            return SimDeviceType(identifier: id, name: name)
        }
    }

    static func listRuntimes() throws -> [SimRuntime] {
        let data = try run(["list", "runtimes", "--json"])
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let runtimes = root["runtimes"] as? [[String: Any]] else { return [] }
        return runtimes.compactMap { r in
            guard let id = r["identifier"] as? String, let name = r["name"] as? String else { return nil }
            return SimRuntime(identifier: id, name: name, isAvailable: r["isAvailable"] as? Bool ?? false)
        }
    }

    static func openSimulatorApp(udid: String? = nil) {
        let open = Process()
        open.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        if let udid {
            open.arguments = ["-a", "Simulator", "--args", "-CurrentDeviceUDID", udid]
        } else {
            open.arguments = ["-a", "Simulator"]
        }
        try? open.run()
    }

    static func boot(_ udid: String) throws {
        try run(["boot", udid])
        openSimulatorApp(udid: udid)
    }

    static func shutdown(_ udid: String) throws {
        try run(["shutdown", udid])
    }

    static func shutdownAll() throws {
        try run(["shutdown", "all"])
    }

    static func erase(_ udid: String) throws {
        try run(["erase", udid])
    }

    static func delete(_ udids: [String]) throws {
        try run(["delete"] + udids)
    }

    static func deleteUnavailable() throws {
        try run(["delete", "unavailable"])
    }

    @discardableResult
    static func create(name: String, deviceType: String, runtime: String) throws -> String {
        let data = try run(["create", name, deviceType, runtime])
        return String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    @discardableResult
    static func clone(_ udid: String, name: String) throws -> String {
        let data = try run(["clone", udid, name])
        return String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }

    static func screenshot(_ udid: String, deviceName: String) throws -> URL {
        let safeName = deviceName
            .replacingOccurrences(of: "..", with: "-")
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
            .filter { !$0.isNewline }
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let label = safeName.isEmpty ? "Simulator" : safeName
        let stamp = Format.filenameTimestamp(Date())
        let desktop = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Desktop")
        let destination = desktop.appendingPathComponent("SimBar \(label) \(stamp).png")
        try run(["io", udid, "screenshot", destination.path])
        return destination
    }

    static func getAppearance(_ udid: String) throws -> SimAppearance {
        let data = try run(["ui", udid, "appearance"])
        let raw = String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased() ?? "light"
        return raw == "dark" ? .dark : .light
    }

    @discardableResult
    static func toggleAppearance(_ udid: String) throws -> SimAppearance {
        let next = try getAppearance(udid).toggled
        try run(["ui", udid, "appearance", next.rawValue])
        return next
    }

    static func openURL(_ udid: String, urlString: String) throws {
        try run(["openurl", udid, urlString])
    }

    static func overrideStatusBar(_ udid: String) throws {
        try run([
            "status_bar", udid, "override",
            "--time", "9:41",
            "--batteryState", "charged",
            "--batteryLevel", "100",
            "--wifiBars", "3",
            "--cellularBars", "4",
            "--operatorName", ""
        ])
    }

    static func clearStatusBar(_ udid: String) throws {
        try run(["status_bar", udid, "clear"])
    }
}
