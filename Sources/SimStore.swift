import AppKit
import Foundation
import ServiceManagement
import SwiftUI

struct ToastMessage: Equatable {
    enum Kind {
        case success
        case error
        case info
    }

    let id = UUID()
    let text: String
    let kind: Kind
}

@MainActor
final class SimStore: ObservableObject {
    @Published var devices: [SimDevice] = []
    @Published var deviceTypes: [SimDeviceType] = []
    @Published var runtimes: [SimRuntime] = []
    @Published var isRefreshing = false
    @Published var busyDeviceIDs = Set<String>()
    @Published var statusBarOverridden = Set<String>()
    @Published var selection = Set<String>()
    @Published var toast: ToastMessage?
    @Published var launchAtLogin = false

    private var toastDismissTask: Task<Void, Never>?

    init() {
        refreshLaunchAtLoginState()
    }

    var bootedDevices: [SimDevice] {
        devices.filter(\.isBooted).sorted(by: deviceSort)
    }

    var bootedCount: Int {
        devices.reduce(0) { $0 + ($1.isBooted ? 1 : 0) }
    }

    var unavailableCount: Int {
        devices.reduce(0) { $0 + ($1.isAvailable ? 0 : 1) }
    }

    var totalSize: Int64 {
        devices.reduce(0) { $0 + $1.dataPathSize }
    }

    /// Inactive (shutdown/unavailable) devices grouped by runtime, newest runtime first.
    var groupedInactive: [(runtime: String, devices: [SimDevice])] {
        let inactive = devices.filter { !$0.isBooted }
        let groups = Dictionary(grouping: inactive, by: \.runtimeName)
        return groups
            .sorted { $0.key.localizedStandardCompare($1.key) == .orderedDescending }
            .map { (runtime: $0.key, devices: $0.value.sorted(by: deviceSort)) }
    }

    private func deviceSort(_ a: SimDevice, _ b: SimDevice) -> Bool {
        if a.isAvailable != b.isAvailable { return a.isAvailable }
        let ad = a.lastBootedAt ?? .distantPast
        let bd = b.lastBootedAt ?? .distantPast
        if ad != bd { return ad > bd }
        return a.name.localizedStandardCompare(b.name) == .orderedAscending
    }

    // MARK: - Refresh & Options

    func refresh() {
        Task { await refreshAsync() }
    }

    func refreshAsync() async {
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            let fetched = try await Task.detached(priority: .userInitiated) {
                try SimCtl.listDevices()
            }.value
            withAnimation(Theme.springSmooth) {
                self.devices = fetched
                let valid = Set(fetched.map(\.udid))
                self.selection = self.selection.intersection(valid)
                let bootedIDs = Set(fetched.filter(\.isBooted).map(\.udid))
                self.statusBarOverridden = self.statusBarOverridden.intersection(bootedIDs)
            }
        } catch {
            showToast(error.localizedDescription, kind: .error)
        }
    }

    func loadCreateOptions() async {
        do {
            async let types = Task.detached(priority: .userInitiated) {
                try SimCtl.listDeviceTypes()
            }.value
            async let runtimes = Task.detached(priority: .userInitiated) {
                try SimCtl.listRuntimes()
            }.value
            self.deviceTypes = try await types
            self.runtimes = try await runtimes.filter(\.isAvailable)
        } catch {
            showToast(error.localizedDescription, kind: .error)
        }
    }

    // MARK: - Device Actions

    private func perform(
        deviceID: String? = nil,
        successMessage: String,
        shouldRefresh: Bool = true,
        _ work: @escaping @Sendable () throws -> Void
    ) {
        Task {
            if let deviceID { busyDeviceIDs.insert(deviceID) }
            defer {
                if let deviceID { busyDeviceIDs.remove(deviceID) }
            }
            do {
                try await Task.detached(priority: .userInitiated, operation: work).value
                showToast(successMessage, kind: .success)
            } catch {
                showToast(error.localizedDescription, kind: .error)
            }
            if shouldRefresh {
                await refreshAsync()
            }
        }
    }

    func boot(_ d: SimDevice) {
        perform(deviceID: d.udid, successMessage: "Booted \(d.name)") {
            try SimCtl.boot(d.udid)
        }
    }

    func focus(_ d: SimDevice) {
        SimCtl.openSimulatorApp(udid: d.udid)
    }

    func shutdown(_ d: SimDevice) {
        perform(deviceID: d.udid, successMessage: "Shut down \(d.name)") {
            try SimCtl.shutdown(d.udid)
        }
    }

    func shutdownAll() {
        perform(successMessage: "Shut down all simulators") {
            try SimCtl.shutdownAll()
        }
    }

    func erase(_ d: SimDevice) {
        perform(deviceID: d.udid, successMessage: "Erased \(d.name)") {
            try SimCtl.erase(d.udid)
        }
    }

    func delete(_ d: SimDevice) {
        perform(deviceID: d.udid, successMessage: "Deleted \(d.name)") {
            try SimCtl.delete([d.udid])
        }
    }

    func deleteSelected() {
        let udids = Array(selection)
        guard !udids.isEmpty else { return }
        selection.removeAll()
        perform(successMessage: "Deleted \(udids.count) simulator\(udids.count == 1 ? "" : "s")") {
            try SimCtl.delete(udids)
        }
    }

    func deleteUnavailable() {
        perform(successMessage: "Cleaned unavailable simulators") {
            try SimCtl.deleteUnavailable()
        }
    }

    func create(name: String, deviceType: String, runtime: String, bootAfter: Bool = false) {
        perform(successMessage: bootAfter ? "Created & booted \(name)" : "Created \(name)") {
            let udid = try SimCtl.create(name: name, deviceType: deviceType, runtime: runtime)
            if bootAfter, !udid.isEmpty {
                try SimCtl.boot(udid)
            }
        }
    }

    func clone(_ d: SimDevice) {
        let cloneName = "\(d.name) Copy"
        perform(deviceID: d.udid, successMessage: "Cloned to \(cloneName)") {
            try SimCtl.clone(d.udid, name: cloneName)
        }
    }

    func screenshot(_ d: SimDevice) {
        Task {
            busyDeviceIDs.insert(d.udid)
            defer { busyDeviceIDs.remove(d.udid) }
            do {
                let url = try await Task.detached(priority: .userInitiated) {
                    try SimCtl.screenshot(d.udid, deviceName: d.name)
                }.value
                if let image = NSImage(contentsOf: url) {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.writeObjects([image])
                }
                showToast("Saved & copied screenshot", kind: .success)
            } catch {
                showToast(error.localizedDescription, kind: .error)
            }
        }
    }

    func toggleAppearance(_ d: SimDevice) {
        Task {
            busyDeviceIDs.insert(d.udid)
            defer { busyDeviceIDs.remove(d.udid) }
            do {
                let next = try await Task.detached(priority: .userInitiated) {
                    try SimCtl.toggleAppearance(d.udid)
                }.value
                showToast("\(d.name) → \(next == .dark ? "Dark" : "Light") Mode", kind: .info)
            } catch {
                showToast(error.localizedDescription, kind: .error)
            }
        }
    }

    func openClipboardURL(_ d: SimDevice) {
        guard let raw = NSPasteboard.general.string(forType: .string)?
            .trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty,
              !raw.hasPrefix("-"),
              let url = URL(string: raw),
              let scheme = url.scheme,
              !scheme.isEmpty else {
            showToast("Clipboard has no valid URL", kind: .error)
            return
        }
        perform(deviceID: d.udid, successMessage: "Opened URL in \(d.name)", shouldRefresh: false) {
            try SimCtl.openURL(d.udid, urlString: raw)
        }
    }

    func toggleStatusBar(_ d: SimDevice) {
        let isOverridden = statusBarOverridden.contains(d.udid)
        Task {
            busyDeviceIDs.insert(d.udid)
            defer { busyDeviceIDs.remove(d.udid) }
            do {
                try await Task.detached(priority: .userInitiated) {
                    if isOverridden {
                        try SimCtl.clearStatusBar(d.udid)
                    } else {
                        try SimCtl.overrideStatusBar(d.udid)
                    }
                }.value
                if isOverridden {
                    statusBarOverridden.remove(d.udid)
                    showToast("Cleared status bar override", kind: .info)
                } else {
                    statusBarOverridden.insert(d.udid)
                    showToast("Clean status bar (9:41) applied", kind: .success)
                }
            } catch {
                showToast(error.localizedDescription, kind: .error)
            }
        }
    }

    func copyUDID(_ d: SimDevice) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(d.udid, forType: .string)
        showToast("Copied \(d.shortUDID)…", kind: .info)
    }

    func copyName(_ d: SimDevice) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(d.name, forType: .string)
        showToast("Copied \"\(d.name)\"", kind: .info)
    }

    func revealInFinder(_ d: SimDevice) {
        guard UUID(uuidString: d.udid) != nil else {
            showToast("Invalid simulator UDID", kind: .error)
            return
        }
        let path = ("~/Library/Developer/CoreSimulator/Devices/\(d.udid)" as NSString).expandingTildeInPath
        guard FileManager.default.fileExists(atPath: path) else {
            showToast("Simulator data folder not found", kind: .error)
            return
        }
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }

    // MARK: - Launch at Login

    func refreshLaunchAtLoginState() {
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    func toggleLaunchAtLogin() {
        do {
            if launchAtLogin {
                try SMAppService.mainApp.unregister()
                launchAtLogin = false
                showToast("Launch at login disabled", kind: .info)
            } else {
                try SMAppService.mainApp.register()
                launchAtLogin = true
                showToast("Launch at login enabled", kind: .success)
            }
        } catch {
            refreshLaunchAtLoginState()
            showToast("Login item failed: \(error.localizedDescription)", kind: .error)
        }
    }

    // MARK: - Toast

    func dismissToast() {
        toastDismissTask?.cancel()
        withAnimation(Theme.springSnappy) {
            toast = nil
        }
    }

    private func showToast(_ text: String, kind: ToastMessage.Kind) {
        toastDismissTask?.cancel()
        let msg = ToastMessage(text: text, kind: kind)
        withAnimation(Theme.springSnappy) {
            toast = msg
        }
        guard kind != .error else { return }
        toastDismissTask = Task {
            try? await Task.sleep(nanoseconds: 2_400_000_000)
            guard !Task.isCancelled, toast?.id == msg.id else { return }
            withAnimation(Theme.springSnappy) {
                toast = nil
            }
        }
    }
}

// MARK: - Formatting

enum Format {
    @MainActor
    private static let byteFormatter: ByteCountFormatter = {
        let fmt = ByteCountFormatter()
        fmt.countStyle = .file
        return fmt
    }()

    @MainActor
    private static let relativeFormatter: RelativeDateTimeFormatter = {
        let fmt = RelativeDateTimeFormatter()
        fmt.unitsStyle = .abbreviated
        return fmt
    }()

    @MainActor
    static func bytes(_ n: Int64) -> String {
        guard n > 0 else { return "—" }
        return byteFormatter.string(fromByteCount: n)
    }

    @MainActor
    static func relative(_ date: Date?) -> String {
        guard let date else { return "never booted" }
        return relativeFormatter.localizedString(for: date, relativeTo: Date())
    }

    static func filenameTimestamp(_ date: Date) -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        return fmt.string(from: date)
    }
}
