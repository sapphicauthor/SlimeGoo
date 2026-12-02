import AppKit
import ServiceManagement

/// App state plus the schedule: clean checked items at launch, hourly, and when space runs low.
@MainActor
final class Slime: ObservableObject {
    @Published private(set) var sizes: [Target: Int64] = [:]
    @Published private(set) var free: Int64 = 0
    @Published private(set) var total: Int64 = 0
    @Published private(set) var busy = false
    @Published private(set) var status = ""
    @Published private(set) var trashed: Int64 = 0   // moved to the Trash by the last clean
    @Published private(set) var aerialsInUse = Cleaner.aerialsInUse()
    @Published private(set) var devItems: [DevItem] = []
    @Published var showDev = false   // developer review list expanded

    private let lowSpace: Int64 = 10_000_000_000   // 10 GB
    private var lastAutoClean = Date.distantPast
    private var lastScan = Date.distantPast
    private var scanning = false

    init() {
        refreshVolume()
        // Right after login, give the Mac two minutes to settle before cleaning.
        let delay: Double = ProcessInfo.processInfo.systemUptime < 600 ? 120 : 3
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            self?.autoClean()
            while true {
                try? await Task.sleep(for: .seconds(300), tolerance: .seconds(60))
                self?.tick()
            }
        }
    }

    // MARK: Checkboxes

    func isOn(_ t: Target) -> Bool { UserDefaults.standard.bool(forKey: "clean." + t.rawValue) }

    func set(_ t: Target, _ on: Bool) {
        objectWillChange.send()
        UserDefaults.standard.set(on, forKey: "clean." + t.rawValue)
    }

    var anyOn: Bool { Target.allCases.contains(where: isOn) }

    var opensAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            objectWillChange.send()
            do {
                if newValue { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            } catch {
                status = "Couldn't change login item"
            }
            if SMAppService.mainApp.status == .requiresApproval {
                status = "Allow SlimeGoo in Login Items"
                SMAppService.openSystemSettingsLoginItems()
            }
        }
    }

    // MARK: Schedule

    private func tick() {
        refreshVolume()
        let since = Date.now.timeIntervalSince(lastAutoClean)
        if since >= 3600 || (free < lowSpace && since >= 900) { autoClean() }
    }

    private func autoClean() {
        lastAutoClean = .now
        aerialsInUse = Cleaner.aerialsInUse()
        // Deleting aerials while one is selected just makes macOS download them again.
        let chosen = Target.allCases.filter { isOn($0) && !($0 == .wallpaper && aerialsInUse) }
        if !chosen.isEmpty { clean(chosen) }
    }

    // MARK: Aerials

    @Published private(set) var watchingAerials = false

    /// Opens Wallpaper settings (where the screen saver lives in current macOS), then checks every 2 seconds (for up to 10 minutes) until
    /// aerials are off. Then it clears the videos right away if that box is checked.
    func openScreenSaverSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Wallpaper-Settings.extension")!)
        guard !watchingAerials else { return }
        watchingAerials = true
        Task { [weak self] in
            for _ in 0..<300 {
                try? await Task.sleep(for: .seconds(2))
                guard let self else { return }
                if !Cleaner.aerialsInUse() {
                    self.aerialsInUse = false
                    self.watchingAerials = false
                    self.status = "Aerials are off"
                    if self.isOn(.wallpaper) { self.clean([.wallpaper]) } else { self.lastScan = .distantPast; self.refresh() }
                    return
                }
            }
            self?.watchingAerials = false
        }
    }

    // MARK: Work (file work runs off the main thread)

    func clean(_ targets: [Target]) {
        guard !busy else { return }
        busy = true
        status = "Cleaning…"
        let apps = Self.runningApps()
        Task.detached(priority: .utility) {
            let running = Running.capture(appIDs: apps.ids, appNames: apps.names)
            var result = Removed()
            for t in targets { result += Cleaner.clean(t, running) }
            let scan = Cleaner.scan(running)
            let time = Date.now.formatted(date: .omitted, time: .shortened)
            await self.show(scan, result, time: time)
        }
    }

    /// Deletes one developer cache picked from the review list.
    func deleteDev(_ id: String) {
        guard !busy else { return }
        busy = true
        status = "Cleaning…"
        let apps = Self.runningApps()
        Task.detached(priority: .utility) {
            let running = Running.capture(appIDs: apps.ids, appNames: apps.names)
            let result = Cleaner.removeDev(id, running)
            let scan = Cleaner.scan(running)
            await self.show(scan, result, time: nil)
        }
    }

    /// Re-measures sizes when the panel opens (at most every 20 seconds).
    func refresh() {
        refreshVolume()
        guard !busy, !scanning, Date.now.timeIntervalSince(lastScan) > 20 else { return }
        scanning = true
        let apps = Self.runningApps()
        Task.detached(priority: .userInitiated) {
            let running = Running.capture(appIDs: apps.ids, appNames: apps.names)
            await self.show(Cleaner.scan(running), status: nil)
        }
    }

    /// Shows what a clean did, in plain words.
    private func show(_ scan: ScanResult, _ result: Removed, time: String?) {
        let what = result.freed > 0 ? "Freed \(Fmt.bytes(result.freed))"
            : result.trashed > 0 ? "Moved to Trash" : "Nothing to clean"
        trashed = result.trashed
        show(scan, status: time.map { "\(what) · \($0)" } ?? what)
    }

    private func show(_ scan: ScanResult, status: String?) {
        sizes = scan.sizes
        devItems = scan.dev
        if let status { self.status = status }
        aerialsInUse = Cleaner.aerialsInUse()
        busy = false
        scanning = false
        lastScan = .now
        refreshVolume()
    }

    private func refreshVolume() {
        (free, total) = Cleaner.volume()
    }

    private static func runningApps() -> (ids: [String], names: [String]) {
        let apps = NSWorkspace.shared.runningApplications
        return (apps.compactMap(\.bundleIdentifier), apps.compactMap(\.localizedName))
    }
}
