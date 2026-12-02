import Foundation

/// The things SlimeGoo knows how to clean. Everything here is data that apps
/// or macOS rebuild or re-download on their own. Nothing needs admin rights.
enum Target: String, CaseIterable, Identifiable, Sendable {
    case wallpaper, developer, apps, logs

    var id: String { rawValue }

    var title: String {
        switch self {
        case .wallpaper: "Wallpaper videos"
        case .developer: "Developer caches"
        case .apps: "App caches"
        case .logs: "Old logs"
        }
    }

    var detail: String {
        switch self {
        case .wallpaper: "Aerial videos macOS downloaded"
        case .developer: "Unused for 30+ days"
        case .apps: "Apps not used for 3+ days"
        case .logs: "Older than 30 days"
        }
    }

    var help: String {
        switch self {
        case .wallpaper: "Aerial videos for the wallpaper and screen saver. macOS downloads them again if you pick an aerial."
        case .developer: "Package download caches only (Homebrew, npm, Yarn, Bun, pip, uv, Go, zig, cargo). Your projects, installed tools and environments are never touched. Automatic cleaning removes only caches unused for 30+ days."
        case .apps: "Cache folders of apps that aren't running and haven't touched them in 3+ days, plus caches left behind by apps you've deleted. Apple's caches are never touched."
        case .logs: "Log files in your Library that are older than 30 days."
        }
    }
}

/// One developer cache (or one npx package) with how recently it was used.
struct DevItem: Identifiable, Sendable {
    let id: String          // path relative to home, or "homebrew"
    let name: String
    let size: Int64
    let staleSize: Int64    // what the 30-day rule would remove
    let lastUsed: Date
    let inUse: Bool
}

/// What a clean did: bytes deleted for good, and bytes moved to the Trash.
struct Removed: Sendable {
    var freed: Int64 = 0
    var trashed: Int64 = 0

    static func += (a: inout Removed, b: Removed) {
        a.freed += b.freed
        a.trashed += b.trashed
    }
}

struct ScanResult: Sendable {
    let sizes: [Target: Int64]
    let dev: [DevItem]
}

/// A snapshot of what is running, so SlimeGoo never deletes something in use.
struct Running: Sendable {
    let tokens: Set<String>      // lowercased names of running apps and processes
    let commandLines: [String]

    static func capture(appIDs: [String], appNames: [String]) -> Running {
        let lines = Shell.run("/bin/ps", ["-axww", "-o", "args="]).output
            .split(separator: "\n").map(String.init)
        let generic: Set<String> = ["com", "org", "net", "app", "apps", "apple", "desktop", "client",
                                    "helper", "macos", "agent", "service", "beta", "software"]
        var tokens = Set<String>()
        func add(_ s: Substring) {
            let t = s.lowercased()
            if t.count >= 4 && !generic.contains(t) { tokens.insert(t) }
        }
        for id in appIDs { id.split(separator: ".").forEach(add) }
        for name in appNames { if let first = name.split(separator: " ").first { add(first) } }
        for line in lines {
            if let exe = line.split(separator: " ").first, let base = exe.split(separator: "/").last { add(base) }
        }
        return Running(tokens: tokens, commandLines: lines)
    }

    /// True if any process is one of `tools` (e.g. `node …/bin/npm install`) or mentions `path`.
    func uses(tools: [String], path: String) -> Bool {
        commandLines.contains { line in
            line.contains(path) || line.split(separator: " ").prefix(3).contains { word in
                tools.contains(String(word.split(separator: "/").last ?? word))
            }
        }
    }
}

enum Cleaner {
    static let home = FileManager.default.homeDirectoryForCurrentUser
    static let aerials = home.appending(path: "Library/Application Support/com.apple.wallpaper/aerials/videos")
    static let caches = home.appending(path: "Library/Caches")
    static let logs = home.appending(path: "Library/Logs")
    static let brew = ["/opt/homebrew/bin/brew", "/usr/local/bin/brew"]
        .first { FileManager.default.isExecutableFile(atPath: $0) }

    static let staleAge: TimeInterval = 30 * 86_400

    /// Package-manager download caches. Each tool rebuilds its cache when needed.
    /// `perChild`: each subfolder is its own item (one per npx package).
    static let devCaches: [(path: String, name: String, tools: [String], perChild: Bool)] = [
        (".npm/_cacache", "npm downloads", ["npm", "npx"], false),
        (".npm/_npx", "npx", ["npm", "npx"], true),
        ("Library/Caches/pip", "pip downloads", ["pip", "pip3"], false),
        (".cache/pip", "pip downloads", ["pip", "pip3"], false),
        (".cache/uv", "uv cache", ["uv", "uvx"], false),
        (".cache/zig", "zig build cache", ["zig"], false),
        (".cargo/registry/cache", "cargo downloads", ["cargo", "rustc"], false),
        ("Library/Caches/Yarn", "Yarn cache", ["yarn"], false),
        ("Library/Caches/go-build", "Go build cache", ["go"], false),
        (".bun/install/cache", "Bun cache", ["bun"], false),
    ]

    /// Cache folders "App caches" never touches: Apple's own, and ones handled above.
    static let appCacheSkip: Set<String> = ["CloudKit", "GameKit", "GeoServices", "PassKit", "familycircled",
                                            "Homebrew", "pip", "Yarn", "go-build"]

    static let appSupport = home.appending(path: "Library/Application Support")

    /// Folder names (lowercased) that only ever hold rebuildable data: browser-engine caches
    /// that Electron/Chromium apps keep in Application Support, and launcher download caches.
    static let leftoverCacheNames: Set<String> = [
        "cache", "caches", "code cache", "gpucache", "shadercache", "grshadercache",
        "dawncache", "dawngraphitecache", "dawnwebgpucache", "graphitedawncache",
        "cacheddata", "cachedextensionvsixs", "download-cache", "appcache", "depotcache", "htmlcache",
    ]

    /// Cache folders in Application Support whose app is no longer installed.
    /// Only the cache subfolders are removed; the app's other data stays.
    static func leftoverCaches(_ running: Running) -> [URL] {
        let installed = InstalledApps.capture()
        return children(appSupport).filter { dir in
            let name = dir.lastPathComponent, lower = name.lowercased()
            return !name.hasPrefix(".") && !lower.hasPrefix("com.apple.") && !isFile(dir)
                && !installed.owns(folder: name)
                && !running.tokens.contains(where: { $0.count >= 5 && lower.contains($0) })
        }.flatMap { dir in
            children(dir).filter {
                leftoverCacheNames.contains($0.lastPathComponent.lowercased()) && !isFile($0)
                    && newestChange($0) < .now - 600
            }
        }
    }

    // MARK: What would be deleted

    /// Everything a target would delete right now, after every safety check.
    static func items(_ target: Target, _ running: Running) -> [URL] {
        switch target {
        case .wallpaper:
            // Skip anything touched in the last 10 minutes (may still be downloading).
            return children(aerials).filter { isFile($0) && newestChange($0) < .now - 600 }

        case .developer:
            return devItems(running)
                .filter { $0.staleSize > 0 && !$0.inUse && $0.id != "homebrew" }
                .map { home.appending(path: $0.id) }

        case .apps:
            return children(caches).filter { url in
                let name = url.lastPathComponent, lower = name.lowercased()
                guard !name.hasPrefix("."), !lower.hasPrefix("com.apple."),
                      !appCacheSkip.contains(name),
                      !running.tokens.contains(where: { lower.contains($0) })
                else { return false }
                return newestChange(url) < .now - 3 * 86_400
            } + leftoverCaches(running)

        case .logs:
            return allFiles(logs).filter { newestChange($0) < .now - 30 * 86_400 }
        }
    }

    static func scan(_ running: Running) -> ScanResult {
        let dev = devItems(running)
        var sizes: [Target: Int64] = [:]
        for t in [Target.wallpaper, .apps, .logs] { sizes[t] = items(t, running).reduce(0) { $0 + size($1) } }
        sizes[.developer] = dev.filter { !$0.inUse }.reduce(0) { $0 + $1.staleSize }
        return ScanResult(sizes: sizes, dev: dev)
    }

    /// Every developer cache that exists, with size and last use.
    static func devItems(_ running: Running) -> [DevItem] {
        let recent = Date.now - 600, cutoff = Date.now - staleAge
        var out: [DevItem] = []
        for cache in devCaches {
            let root = home.appending(path: cache.path)
            guard exists(root) else { continue }
            let toolRunning = running.uses(tools: cache.tools, path: cache.path)
            let units = cache.perChild ? children(root).filter { !$0.lastPathComponent.hasPrefix(".") } : [root]
            for unit in units {
                let rel = String(unit.path.dropFirst(home.path.count + 1))
                let used = newestChange(unit), bytes = size(unit)
                // In use: its tool is running, a process is running from it, or it changed in the last 10 minutes.
                let inUse = (!cache.perChild && toolRunning) || used > recent
                    || running.commandLines.contains { $0.contains(rel) }
                out.append(DevItem(id: rel, name: cache.perChild ? "npx · " + npxName(unit) : cache.name,
                                   size: bytes, staleSize: used < cutoff ? bytes : 0, lastUsed: used, inUse: inUse))
            }
        }
        if brew != nil {
            let dir = caches.appending(path: "Homebrew")
            let stale = allFiles(dir).filter { newestChange($0) < cutoff }.reduce(0) { $0 + size($1) }
            out.append(DevItem(id: "homebrew", name: "Homebrew downloads", size: size(dir), staleSize: stale,
                               lastUsed: newestChange(dir),
                               inUse: running.uses(tools: ["brew"], path: "Homebrew/Library/Homebrew")))
        }
        return out.sorted { $0.size > $1.size }
    }

    /// The package an npx folder holds, from its package.json.
    static func npxName(_ dir: URL) -> String {
        if let data = try? Data(contentsOf: dir.appending(path: "package.json")),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let deps = json["dependencies"] as? [String: Any], !deps.isEmpty {
            return deps.keys.sorted().joined(separator: ", ")
        }
        return String(dir.lastPathComponent.prefix(8))
    }

    // MARK: Cleaning

    /// Items this big go to the Trash instead of being deleted, so the person can still get them back.
    static let trashSize: Int64 = 100_000_000   // 100 MB

    /// Deletes a target's items. Large ones go to the Trash.
    static func clean(_ target: Target, _ running: Running) -> Removed {
        // While an aerial is selected, macOS re-downloads deleted videos within minutes.
        if target == .wallpaper && aerialsInUse() { return Removed() }
        var result = Removed()
        if target == .developer, let brew,
           !running.uses(tools: ["brew"], path: "Homebrew/Library/Homebrew") {
            // Homebrew's own cleanup (it deletes directly): old versions, and downloads unused for 30+ days.
            result.freed += brewFreed(Shell.run(brew, ["cleanup", "--prune=30"]).output)
        }
        for url in items(target, running) { result += remove(url) }
        return result
    }

    /// Removes one developer cache the person picked from the review list.
    static func removeDev(_ id: String, _ running: Running) -> Removed {
        guard devItems(running).contains(where: { $0.id == id && !$0.inUse }) else { return Removed() }
        if id == "homebrew" {
            guard let brew else { return Removed() }
            return Removed(freed: brewFreed(Shell.run(brew, ["cleanup", "--prune=all"]).output))
        }
        return remove(home.appending(path: id))
    }

    /// Moves an item to the Trash if it's 100 MB or more, otherwise deletes it.
    static func remove(_ url: URL) -> Removed {
        let before = size(url)
        if before >= trashSize {
            try? FileManager.default.trashItem(at: url, resultingItemURL: nil)
            if !exists(url) { return Removed(trashed: before) }
            // Couldn't use the Trash (rare): leave it alone rather than delete something big for good.
            return Removed()
        }
        try? FileManager.default.removeItem(at: url)
        return Removed(freed: before - (exists(url) ? size(url) : 0))
    }

    /// Parses "…freed approximately 69.3MB of disk space."
    static func brewFreed(_ output: String) -> Int64 {
        guard let m = output.firstMatch(of: /approximately ([0-9.]+)([KMGT]?)B/),
              let n = Double(m.1) else { return 0 }
        let powers: [String: Double] = ["": 0, "K": 1, "M": 2, "G": 3, "T": 4]
        let power = powers[String(m.2)] ?? 0
        return Int64(n * pow(1024, power))
    }

    // MARK: Info

    static func volume() -> (free: Int64, total: Int64) {
        let v = try? home.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey,
                                                   .volumeTotalCapacityKey])
        return (v?.volumeAvailableCapacityForImportantUsage ?? 0, Int64(v?.volumeTotalCapacity ?? 0))
    }

    /// True when the wallpaper or screen saver is set to aerials, so macOS will download more.
    static func aerialsInUse() -> Bool {
        let index = home.appending(path: "Library/Application Support/com.apple.wallpaper/Store/Index.plist")
        guard let data = try? Data(contentsOf: index),
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let all = plist["AllSpacesAndDisplays"] as? [String: Any] else { return false }
        return ["Idle", "Desktop"].contains { key in
            let choices = ((all[key] as? [String: Any])?["Content"] as? [String: Any])?["Choices"] as? [[String: Any]]
            return choices?.contains { ($0["Provider"] as? String)?.contains("aerials") == true } == true
        }
    }

    // MARK: File helpers

    static func exists(_ url: URL) -> Bool { FileManager.default.fileExists(atPath: url.path) }

    static func isFile(_ url: URL) -> Bool {
        (try? url.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true
    }

    static func children(_ dir: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
    }

    static func allFiles(_ dir: URL) -> [URL] {
        let e = FileManager.default.enumerator(at: dir, includingPropertiesForKeys: [.isRegularFileKey])
        return (e?.allObjects as? [URL] ?? []).filter(isFile)
    }

    /// Allocated size of a file or a whole folder.
    static func size(_ url: URL) -> Int64 {
        let keys: Set<URLResourceKey> = [.totalFileAllocatedSizeKey, .isRegularFileKey]
        if isFile(url) {
            return Int64((try? url.resourceValues(forKeys: keys))?.totalFileAllocatedSize ?? 0)
        }
        var total: Int64 = 0
        let e = FileManager.default.enumerator(at: url, includingPropertiesForKeys: Array(keys))
        while let f = e?.nextObject() as? URL {
            total += Int64((try? f.resourceValues(forKeys: keys))?.totalFileAllocatedSize ?? 0)
        }
        return total
    }

    /// The most recent modification anywhere inside a file or folder.
    static func newestChange(_ url: URL) -> Date {
        let key: URLResourceKey = .contentModificationDateKey
        var newest = (try? url.resourceValues(forKeys: [key]))?.contentModificationDate ?? .distantPast
        let e = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [key])
        while let f = e?.nextObject() as? URL {
            if let d = (try? f.resourceValues(forKeys: [key]))?.contentModificationDate, d > newest { newest = d }
        }
        return newest
    }
}

/// Every app on this Mac, as normalized names, to tell whether an Application Support
/// folder still has its app. When in doubt it says "installed", so caches are kept.
struct InstalledApps {
    let names: Set<String>

    static let folders = ["/Applications", "/Applications/Utilities", "/System/Applications",
                          "/System/Applications/Utilities", Cleaner.home.appending(path: "Applications").path]
    static let generic: Set<String> = ["apple", "desktop", "client", "helper", "macos", "agent", "service",
                                       "beta", "software", "launcher", "installer", "games", "studio"]

    /// Lowercased letters and digits only: "Riot Client" → "riotclient".
    static func normalize<S: StringProtocol>(_ s: S) -> String {
        String(s.lowercased().unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) })
    }

    static func capture() -> InstalledApps {
        var bundles = Set<String>()
        // Standard app folders, one level of subfolders deep (e.g. "Utilities", "PlayCover").
        for folder in folders {
            for url in Cleaner.children(URL(fileURLWithPath: folder)) {
                if url.pathExtension == "app" { bundles.insert(url.path) }
                else { Cleaner.children(url).filter { $0.pathExtension == "app" }.forEach { bundles.insert($0.path) } }
            }
        }
        // Spotlight also finds apps installed anywhere else.
        Shell.run("/usr/bin/mdfind", ["kMDItemContentType == 'com.apple.application-bundle'"]).output
            .split(separator: "\n").forEach { bundles.insert(String($0)) }

        var names = Set<String>()
        func add(_ s: String?) {
            guard let s else { return }
            let n = normalize(s)
            if n.count >= 3 { names.insert(n) }
        }
        for path in bundles {
            let url = URL(fileURLWithPath: path)
            // Only real apps: a stray folder that merely ends in ".app" has no Info.plist.
            guard let info = NSDictionary(contentsOf: url.appending(path: "Contents/Info.plist")) as? [String: Any]
            else { continue }
            add(url.deletingPathExtension().lastPathComponent)
            add(info["CFBundleName"] as? String)
            add(info["CFBundleDisplayName"] as? String)
            add((info["CFBundleExecutable"] as? String)?.split(separator: "/").last.map(String.init))
            if let id = info["CFBundleIdentifier"] as? String {
                add(id)
                for part in id.split(separator: ".") where part.count >= 4 && !generic.contains(part.lowercased()) {
                    add(String(part))
                }
            }
        }
        return InstalledApps(names: names)
    }

    /// True if an Application Support folder plausibly belongs to an installed app.
    /// "Code" ↔ Visual Studio Code, "Riot Client" ↔ com.riotgames.RiotClient, "discord" ↔ Discord.
    /// Partial matches need 5+ letters, so "Docker Desktop" isn't mistaken for the Dock.
    func owns(folder: String) -> Bool {
        var keys = [Self.normalize(folder)]
        for part in folder.split(separator: ".") where part.count >= 4 && !Self.generic.contains(part.lowercased()) {
            keys.append(Self.normalize(part))
        }
        if keys[0].count < 3 { return true }
        return keys.contains { key in
            names.contains { name in
                key == name || (name.count >= 5 && key.contains(name)) || (key.count >= 5 && name.contains(key))
            }
        }
    }
}

enum Shell {
    static func run(_ path: String, _ args: [String]) -> (status: Int32, output: String) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        env["HOMEBREW_NO_AUTO_UPDATE"] = "1"
        env["HOMEBREW_NO_ENV_HINTS"] = "1"
        p.environment = env
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe
        p.standardInput = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return (-1, "") }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return (p.terminationStatus, String(decoding: data, as: UTF8.self))
    }
}

enum Fmt {
    static func bytes(_ n: Int64) -> String {
        n == 0 ? "—" : ByteCountFormatter.string(fromByteCount: n, countStyle: .file)
    }

    static func age(_ date: Date) -> String {
        let days = Int(Date.now.timeIntervalSince(date) / 86_400)
        return days == 0 ? "today" : days == 1 ? "1 day ago" : "\(days) days ago"
    }
}
