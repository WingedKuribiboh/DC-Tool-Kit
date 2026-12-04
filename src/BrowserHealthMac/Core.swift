// Browser Health (macOS) - scanning and clean-up logic (no UI). Mirrors src/BrowserHealth/Core.cs.
import Foundation
import SQLite3

struct Failure: LocalizedError { let errorDescription: String?; init(_ m: String) { errorDescription = m } }

// ---------------------------------------------------------------- JSON
// Objects keep their key order and numbers keep their original text: Chromium signs some preference values,
// so anything we do not mean to change has to be written back with the same value and type.
struct JNum { let raw: String }

final class JObj {
    var keys: [String] = []
    private var map: [String: Any] = [:]
    subscript(_ k: String) -> Any? {
        get { map[k] }
        set {
            if let v = newValue { if map[k] == nil { keys.append(k) }; map[k] = v }
            else if map.removeValue(forKey: k) != nil { keys.removeAll { $0 == k } }
        }
    }
    func at(_ path: String) -> Any? {
        var cur: Any? = self
        for part in path.split(separator: ".") { cur = (cur as? JObj)?[String(part)] }
        return cur
    }
    func obj(_ p: String) -> JObj? { at(p) as? JObj }
    func str(_ p: String) -> String? { at(p) as? String }
    func num(_ p: String, _ fallback: Int) -> Int {
        if let n = at(p) as? JNum, let d = Double(n.raw), d.isFinite, abs(d) < 1e15 { return Int(d) }
        return fallback
    }
    func flag(_ p: String) -> Bool { at(p) as? Bool == true }
    @discardableResult func remove(at path: String) -> Bool {
        var parts = path.split(separator: ".").map(String.init)
        let leaf = parts.removeLast()
        var o: JObj? = self
        for p in parts { o = o?[p] as? JObj }
        guard let target = o, target[leaf] != nil else { return false }
        target[leaf] = nil
        return true
    }
}

struct JSONText {
    private var s: [UInt8]; private var i = 0
    static func parse(_ data: Data) throws -> Any {
        var p = JSONText(s: [UInt8](data))
        if p.s.starts(with: [0xEF, 0xBB, 0xBF]) { p.i = 3 }
        return try p.value(0)
    }
    static func load(_ path: String) throws -> JObj? {
        guard FileManager.default.fileExists(atPath: path) else { return nil }
        return try parse(Data(contentsOf: URL(fileURLWithPath: path))) as? JObj
    }
    private mutating func ws() { while i < s.count && (s[i] == 32 || s[i] == 9 || s[i] == 10 || s[i] == 13) { i += 1 } }
    private mutating func peek() throws -> UInt8 {
        ws()
        guard i < s.count else { throw Failure("Unexpected end of JSON") }
        return s[i]
    }
    private mutating func expect(_ c: Character) throws {
        guard try peek() == c.asciiValue! else { throw Failure("Bad JSON at byte \(i)") }
        i += 1
    }
    private mutating func value(_ depth: Int) throws -> Any {
        guard depth <= 200 else { throw Failure("JSON is nested too deeply") }
        let c = try peek()
        if c == UInt8(ascii: "{") {
            i += 1
            let o = JObj()
            if try peek() == UInt8(ascii: "}") { i += 1; return o }
            while true {
                let k = try text()
                try expect(":")
                o[k] = try value(depth + 1)
                if try peek() == UInt8(ascii: ",") { i += 1; continue }
                try expect("}")
                return o
            }
        }
        if c == UInt8(ascii: "[") {
            i += 1
            var a: [Any] = []
            if try peek() == UInt8(ascii: "]") { i += 1; return a }
            while true {
                a.append(try value(depth + 1))
                if try peek() == UInt8(ascii: ",") { i += 1; continue }
                try expect("]")
                return a
            }
        }
        if c == UInt8(ascii: "\"") { return try text() }
        for (word, v) in [("true", true as Any), ("false", false as Any), ("null", NSNull() as Any)] where s[i...].starts(with: Array(word.utf8)) {
            i += word.utf8.count
            return v
        }
        let start = i
        while i < s.count && "+-0123456789.eE".utf8.contains(s[i]) { i += 1 }
        guard i > start else { throw Failure("Bad JSON at byte \(i)") }
        return JNum(raw: String(decoding: s[start..<i], as: UTF8.self))
    }
    // Finds the closing quote, then lets Foundation decode any escapes.
    private mutating func text() throws -> String {
        try expect("\"")
        let start = i
        var escaped = false
        while i < s.count && s[i] != UInt8(ascii: "\"") {
            if s[i] == UInt8(ascii: "\\") { escaped = true; i += 1 }
            i += 1
        }
        guard i < s.count else { throw Failure("Unterminated string in JSON") }
        let body = s[start..<i]
        i += 1
        if !escaped { return String(decoding: body, as: UTF8.self) }
        var quoted = Data([34]); quoted.append(contentsOf: body); quoted.append(34)
        if let v = try? JSONSerialization.jsonObject(with: quoted, options: .fragmentsAllowed) as? String { return v }
        return String(decoding: body, as: UTF8.self)   // e.g. a lone surrogate
    }
    static func write(_ v: Any) -> String { var out = ""; put(v, &out); return out }
    private static func put(_ v: Any, _ out: inout String) {
        switch v {
        case let b as Bool: out += b ? "true" : "false"
        case let n as JNum: out += n.raw
        case let t as String: quote(t, &out)
        case let o as JObj:
            out += "{"
            for (n, k) in o.keys.enumerated() { if n > 0 { out += "," }; quote(k, &out); out += ":"; put(o[k]!, &out) }
            out += "}"
        case let a as [Any]:
            out += "["
            for (n, x) in a.enumerated() { if n > 0 { out += "," }; put(x, &out) }
            out += "]"
        default: out += "null"
        }
    }
    private static func quote(_ t: String, _ out: inout String) {
        out += "\""
        for u in t.unicodeScalars {
            if u == "\"" || u == "\\" { out += "\\"; out.unicodeScalars.append(u) }
            else if u == "\n" { out += "\\n" }
            else if u.value < 32 || u.value == 0x2028 || u.value == 0x2029 { out += String(format: "\\u%04x", u.value) }
            else { out.unicodeScalars.append(u) }
        }
        out += "\""
    }
}

// ---------------------------------------------------------------- Mozilla LZ4 (search.json.mozlz4)
enum MozLz4 {
    static let magic = Array("mozLz40\0".utf8)
    static func decode(_ data: Data) throws -> Data {
        let s = [UInt8](data)
        guard s.count >= 12, s.starts(with: magic) else { throw Failure("Not a mozLz4 file") }
        let size = Int(s[8]) | Int(s[9]) << 8 | Int(s[10]) << 16 | Int(s[11]) << 24
        guard size <= 64 * 1024 * 1024 else { throw Failure("mozLz4 size is not plausible") }
        var d: [UInt8] = []; d.reserveCapacity(size)
        var i = 12
        func byte() throws -> Int { guard i < s.count else { throw Failure("mozLz4 data is truncated") }; i += 1; return Int(s[i - 1]) }
        func extend(_ n: Int) throws -> Int { var n = n; if n == 15 { var x = 0; repeat { x = try byte(); n += x } while x == 255 }; return n }
        while i < s.count {
            let token = try byte()
            let lit = try extend(token >> 4)
            guard i + lit <= s.count, d.count + lit <= size else { throw Failure("mozLz4 data is corrupt") }
            d.append(contentsOf: s[i..<i + lit]); i += lit
            if i >= s.count { break }
            let low = try byte(), high = try byte()
            let off = low | high << 8
            let len = try extend(token & 15) + 4
            guard off > 0, off <= d.count, d.count + len <= size else { throw Failure("mozLz4 data is corrupt") }
            for _ in 0..<len { d.append(d[d.count - off]) }
        }
        guard d.count == size else { throw Failure("mozLz4 data is truncated") }
        return Data(d)
    }
    // A single literal-only block: valid LZ4, just not compressed.
    static func encode(_ data: Data) -> Data {
        var out = Data(magic)
        let n = data.count
        for shift in [0, 8, 16, 24] { out.append(UInt8((n >> shift) & 255)) }
        if n < 15 { out.append(UInt8(n << 4)) }
        else {
            out.append(0xF0)
            var rest = n - 15
            while rest >= 255 { out.append(255); rest -= 255 }
            out.append(UInt8(rest))
        }
        out.append(data)
        return out
    }
}

// ---------------------------------------------------------------- SQLite
enum Db {
    @discardableResult
    static func query(_ path: String, _ sql: String, _ args: [String] = []) throws -> [[String]] {
        var db: OpaquePointer?
        defer { sqlite3_close(db) }
        guard sqlite3_open_v2(path, &db, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK else { throw Failure("Cannot open \((path as NSString).lastPathComponent)") }
        func error() -> Failure { Failure("SQLite: " + String(cString: sqlite3_errmsg(db))) }
        var st: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &st, nil) == SQLITE_OK else { throw error() }
        defer { sqlite3_finalize(st) }
        for (n, a) in args.enumerated() { sqlite3_bind_text(st, Int32(n + 1), a, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self)) }
        var rows: [[String]] = []
        while true {
            let rc = sqlite3_step(st)
            if rc == SQLITE_DONE { return rows }
            guard rc == SQLITE_ROW else { throw error() }
            rows.append((0..<sqlite3_column_count(st)).map { c in sqlite3_column_text(st, c).map { String(cString: $0) } ?? "" })
        }
    }
    // Reads from a temporary copy so a running browser's lock does not get in the way.
    static func readCopy(_ path: String, _ sql: String) throws -> [[String]] {
        let fm = FileManager.default
        let tmp = NSTemporaryDirectory() + "bh-" + UUID().uuidString
        try fm.createDirectory(atPath: tmp, withIntermediateDirectories: true)
        defer { try? fm.removeItem(atPath: tmp) }
        for suffix in ["", "-wal", "-journal"] where fm.fileExists(atPath: path + suffix) { try fm.copyItem(atPath: path + suffix, toPath: tmp + "/db" + suffix) }
        return try query(tmp + "/db", sql)
    }
}

// ---------------------------------------------------------------- model
enum Kind: Int, CaseIterable {
    case ext, search, notification, newTab
    var title: String { ["Extensions", "Search Engines", "Notifications", "Home & New Tab Pages"][rawValue] }
}

enum Family { case chromium, firefox, safari }

struct Browser { let name: String; let bundleID: String; let settingsURL: String; let dataDir: String; var family = Family.chromium }

// One change. Rows that share a change (same id) only run it once.
final class Change { let run: () throws -> Void; init(_ run: @escaping () throws -> Void) { self.run = run } }

final class Item {
    let kind: Kind; let browser: Browser; let profile: String; let name: String
    var detail = "", status = "", note = ""
    var isDefault = false
    var remove: Change?        // delete an extension, engine, home page or notification permission
    var block: Change?         // notifications: keep the site on record as blocked
    var setValue: ((String) throws -> Void)?   // home pages the tool can write itself
    var changePage: String?    // otherwise: the browser settings page where it is changed
    var profileDir = ""
    var resetDefault: Change?  // search engines: go back to the browser's built-in default
    init(_ kind: Kind, _ browser: Browser, _ profile: String, _ name: String, detail: String = "", status: String = "", note: String = "",
         isDefault: Bool = false, remove: Change? = nil, reset: Change? = nil) {
        self.kind = kind; self.browser = browser; self.profile = profile; self.name = name
        self.detail = detail; self.status = status; self.note = note; self.isDefault = isDefault; self.remove = remove; resetDefault = reset
    }
}

final class ScanResult {
    var browsers: [String] = []
    var profiles: [(browser: String, name: String)] = []
    var items: [Item] = []
    var errors: [String] = []
    func guarded(_ b: Browser, _ profile: String, _ what: String, _ body: () throws -> Void) {
        do { try body() } catch { errors.append("\(b.name) / \(profile): could not read \(what) - \(error.localizedDescription)") }
    }
}

// Copies of everything about to change stay on the Mac being worked on, never on the toolkit drive.
enum Backup {
    static var root = ""
    private static var session: String?
    private static var done = Set<String>()
    private static var n = 0
    private static let fm = FileManager.default
    private static func slot(_ path: String) throws -> String {
        if session == nil {
            let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyyMMdd-HHmmss"
            session = root + "/" + f.string(from: Date())
        }
        try fm.createDirectory(atPath: session!, withIntermediateDirectories: true)
        n += 1
        let target = session! + "/" + String(format: "%03d-", n) + (path as NSString).lastPathComponent
        let index = session! + "/index.txt"
        let old = (try? String(contentsOfFile: index, encoding: .utf8)) ?? ""
        try (old + (target as NSString).lastPathComponent + "  <=  " + path + "\n").write(toFile: index, atomically: true, encoding: .utf8)
        return target
    }
    static func copy(_ path: String) throws {
        guard fm.fileExists(atPath: path), !done.contains(path) else { return }
        try fm.copyItem(atPath: path, toPath: slot(path))
        done.insert(path)
    }
    // "Deletes" a file or folder by moving it into the backup.
    static func take(_ path: String) throws {
        guard fm.fileExists(atPath: path) else { return }
        try fm.moveItem(atPath: path, toPath: slot(path))
    }
    static func write(_ path: String, _ data: Data) throws {
        try copy(path)
        let mode = try? fm.attributesOfItem(atPath: path)[.posixPermissions]
        try data.write(to: URL(fileURLWithPath: path), options: .atomic)
        if let m = mode { try fm.setAttributes([.posixPermissions: m], ofItemAtPath: path) }
    }
    static func writeJSON(_ path: String, _ o: JObj) throws { try write(path, Data(JSONText.write(o).utf8)) }
}

func join(_ parts: String...) -> String { parts.dropFirst().reduce(parts[0]) { ($0 as NSString).appendingPathComponent($1) } }
func leaf(_ path: String) -> String { (path as NSString).lastPathComponent }
func exists(_ path: String) -> Bool { FileManager.default.fileExists(atPath: path) }

// ---------------------------------------------------------------- Chromium family
enum Chromium {
    static let prefFiles = ["Secure Preferences", "Preferences"]

    static func profiles(_ dataDir: String) -> [String] {
        var found: [String] = []
        if exists(join(dataDir, "Preferences")) { found.append(dataDir) }   // Opera
        for d in ((try? FileManager.default.contentsOfDirectory(atPath: dataDir)) ?? []).sorted()
        where (d == "Default" || d.hasPrefix("Profile ")) && exists(join(dataDir, d, "Preferences")) { found.append(join(dataDir, d)) }
        return found
    }

    // Applies a change to both preference files and saves those it modified.
    static func edit(_ dir: String, _ change: (JObj) -> Bool) throws {
        for f in prefFiles {
            let path = join(dir, f)
            if let o = try JSONText.load(path), change(o) { try Backup.writeJSON(path, o) }
        }
    }

    // Removes a preference together with its tamper-protection signature, so the browser sees it as unset and
    // uses its built-in value. Signatures are never recreated or forged.
    @discardableResult static func unset(_ o: JObj, _ path: String) -> Bool {
        var paths = [path, "protection.macs." + path, "protection.macs." + path + "_encrypted_hash"]
        if let dot = path.lastIndex(of: ".") { paths.append("protection.macs." + path[..<dot] + "_encrypted_hash" + path[dot...]) }
        return paths.map { o.remove(at: $0) }.contains(true)
    }

    static func scan(_ b: Browser, _ dir: String, _ r: ScanResult) throws {
        let prefs = try prefFiles.compactMap { try JSONText.load(join(dir, $0)) }
        let name = prefs.compactMap { $0.str("profile.name") }.first
        let profile = name == nil || name == leaf(dir) ? leaf(dir) : "\(name!) (\(leaf(dir)))"
        r.profiles.append((b.name, profile))
        let first = r.items.count
        extensions(b, dir, profile, prefs, r)
        r.guarded(b, profile, "search engines") { try search(b, dir, profile, prefs, r) }
        notifications(b, dir, profile, prefs, r)
        startPages(b, dir, profile, prefs, r)
        r.items[first...].forEach { $0.profileDir = dir }
    }

    // chrome://settings/search -> chrome://settings/<page>. Opera has a single settings address.
    static func page(_ b: Browser, _ name: String) -> String {
        b.settingsURL.hasSuffix("/search") ? String(b.settingsURL.dropLast(6)) + name : b.settingsURL
    }

    static func extensions(_ b: Browser, _ dir: String, _ profile: String, _ prefs: [JObj], _ r: ScanResult) {
        var merged: [String: [JObj]] = [:]
        for p in prefs {
            guard let set = p.obj("extensions.settings") else { continue }
            for id in set.keys { if let e = set[id] as? JObj { merged[id, default: []].append(e) } }
        }
        for (id, entries) in merged.sorted(by: { $0.key < $1.key }) {
            guard id.range(of: "^[a-p]{32}$", options: .regularExpression) != nil else { continue }
            let location = entries.map { $0.num("location", 0) }.max() ?? 0
            if location == 5 || location == 10 { continue }   // built into the browser
            let rel = entries.compactMap { $0.str("path") }.first { !$0.isEmpty }
            let folder = rel.map { $0.hasPrefix("/") ? $0 : join(dir, "Extensions", $0) }
            var manifest = entries.compactMap { $0.obj("manifest") }.first
            if manifest == nil, let f = folder { manifest = (try? JSONText.load(join(f, "manifest.json"))) ?? nil }
            guard let m = manifest else { continue }          // leftover entry of an uninstalled extension
            let name = localized(folder, m, m.str("name")) ?? id
            let disabled = entries.contains { e in
                if e.num("state", 1) == 0 { return true }
                if let list = e.at("disable_reasons") as? [Any] { return !list.isEmpty }
                return e.num("disable_reasons", 0) != 0
            }
            let note: String
            switch location {
            case 7, 9: note = "Installed by a policy: it comes back until the policy is removed."
            case 2, 3, 6: note = "Installed by another program: it may come back."
            case 4, 8: note = "Loaded from a folder outside the browser (unpacked)."
            default: note = ""
            }
            let remove = Change { try removeExtension(dir, id) }
            r.items.append(Item(.ext, b, profile, name, detail: "\(id)  v\(m.str("version") ?? "?")", status: disabled ? "Disabled" : "Enabled", note: note, remove: remove))
            if let page = m.str("chrome_url_overrides.newtab") {
                r.items.append(Item(.newTab, b, profile, "New tab page replaced by \(name)", detail: "chrome-extension://\(id)/\(page)",
                                    status: disabled ? "Disabled" : "Active", note: "Removing it deletes the extension. " + note, remove: remove))
            }
        }
    }

    static func localized(_ folder: String?, _ manifest: JObj, _ text: String?) -> String? {
        guard let t = text, let f = folder, t.hasPrefix("__MSG_"), t.hasSuffix("__"), t.count > 8 else { return text }
        let key = t.dropFirst(6).dropLast(2).lowercased()
        guard let m = (try? JSONText.load(join(f, "_locales", manifest.str("default_locale") ?? "en", "messages.json"))) ?? nil,
              let k = m.keys.first(where: { $0.lowercased() == key }) else { return t }
        return (m[k] as? JObj)?.str("message") ?? t
    }

    static func removeExtension(_ dir: String, _ id: String) throws {
        try edit(dir) { o in
            var changed = unset(o, "extensions.settings." + id)
            if let overrides = o.obj("extensions.chrome_url_overrides") {
                for k in overrides.keys {
                    guard let list = overrides[k] as? [Any] else { continue }
                    let kept = list.filter { !JSONText.write($0).contains(id) }
                    if kept.count != list.count { overrides[k] = kept; changed = true }
                }
            }
            if let pinned = o.at("extensions.pinned_extensions") as? [Any], pinned.contains(where: { $0 as? String == id }) {
                o.obj("extensions")?["pinned_extensions"] = pinned.filter { $0 as? String != id }
                changed = true
            }
            return changed
        }
        try Backup.take(join(dir, "Extensions", id))
    }

    static func resetDefault(_ dir: String) throws {
        try edit(dir) { o in
            ["default_search_provider_data.template_url_data", "default_search_provider_data.mirrored_template_url_data",
             "default_search_provider.guid", "default_search_provider.synced_guid"].map { unset(o, $0) }.contains(true)
        }
    }

    static func search(_ b: Browser, _ dir: String, _ profile: String, _ prefs: [JObj], _ r: ScanResult) throws {
        let def = prefs.compactMap { $0.obj("default_search_provider_data.template_url_data") ?? $0.obj("default_search_provider_data.mirrored_template_url_data") }.first
        let guid = def?.str("synced_guid") ?? prefs.compactMap { $0.str("default_search_provider.guid") }.first ?? ""
        let db = join(dir, "Web Data")
        let rows = exists(db) ? try Db.readCopy(db, "SELECT id, short_name, keyword, url, sync_guid FROM keywords ORDER BY short_name") : []
        let reset = Change { try resetDefault(dir) }
        var found = false
        for row in rows {
            let id = row[0], url = row[3]
            let isDefault = !found && ((!guid.isEmpty && row[4] == guid) || (guid.isEmpty && def?.str("url") == url))
            found = found || isDefault
            let remove = Change {
                try Backup.copy(db)
                try Db.query(db, "DELETE FROM keywords WHERE id = ?", [id])
                if isDefault { try resetDefault(dir) }
            }
            r.items.append(Item(.search, b, profile, row[1], detail: "\(row[2])  -  \(url)", status: isDefault ? "DEFAULT" : "", isDefault: isDefault, remove: remove, reset: reset))
        }
        if !found {
            r.items.append(Item(.search, b, profile, def == nil ? "Built-in default" : def!.str("short_name") ?? "Unknown engine",
                                detail: def == nil ? "The default has not been changed from the browser's own" : def!.str("url") ?? "",
                                status: "DEFAULT", isDefault: true, remove: def == nil ? nil : reset, reset: reset))
        }
    }

    static func notifications(_ b: Browser, _ dir: String, _ profile: String, _ prefs: [JObj], _ r: ScanResult) {
        let path = "profile.content_settings.exceptions.notifications"
        for p in prefs {
            guard let set = p.obj(path) else { continue }
            for pattern in set.keys where (set[pattern] as? JObj)?.num("setting", 0) == 1 {   // 1 = allow
                let block = Change {
                    try edit(dir) { o in
                        guard let entry = o.obj(path)?[pattern] as? JObj else { return false }
                        entry["setting"] = JNum(raw: "2")                                      // 2 = block
                        return true
                    }
                }
                let forget = Change {
                    try edit(dir) { o in
                        guard let set = o.obj(path), set[pattern] != nil else { return false }
                        set[pattern] = nil
                        return true
                    }
                }
                let item = Item(.notification, b, profile, String(pattern.split(separator: ",").first ?? ""), detail: "Allowed to send notifications", status: "Allowed", remove: forget)
                item.block = block
                r.items.append(item)
            }
        }
    }

    static func startPages(_ b: Browser, _ dir: String, _ profile: String, _ prefs: [JObj], _ r: ScanResult) {
        var hasHome = false
        for p in prefs {
            if let home = p.str("homepage"), !home.isEmpty, !p.flag("homepage_is_newtabpage") {
                let remove = Change { try edit(dir) { o in [unset(o, "homepage"), unset(o, "homepage_is_newtabpage")].contains(true) } }
                let item = Item(.newTab, b, profile, "Home page", detail: home, status: "Set", remove: remove)
                item.changePage = page(b, "appearance")
                hasHome = true
                r.items.append(item)
            }
            if let urls = p.at("session.startup_urls") as? [Any], p.num("session.restore_on_startup", 0) == 4 {   // 4 = open these pages
                let remove = Change { try edit(dir) { o in [unset(o, "session.startup_urls"), unset(o, "session.restore_on_startup")].contains(true) } }
                for u in urls.compactMap({ $0 as? String }) {
                    let item = Item(.newTab, b, profile, "Startup page", detail: u, status: "Opens at start", note: "Removing one clears the whole startup page list.", remove: remove)
                    item.changePage = page(b, "onStartup")
                    r.items.append(item)
                }
            }
        }
        if !hasHome {
            let item = Item(.newTab, b, profile, "Home page", detail: "Browser default (new tab page)")
            item.changePage = page(b, "appearance")
            r.items.append(item)
        }
    }
}

// ---------------------------------------------------------------- Firefox
enum Firefox {
    static func profiles(_ dataDir: String) -> [String] {
        guard let ini = try? String(contentsOfFile: join(dataDir, "profiles.ini"), encoding: .utf8) else { return [] }
        var found: [String] = [], section = "", path: String?, relative = true
        for line in ini.components(separatedBy: .newlines) + ["[end]"] {
            let l = line.trimmingCharacters(in: .whitespaces)
            if l.hasPrefix("[") {
                if section.hasPrefix("[Profile"), let p = path {
                    let full = relative ? join(dataDir, p) : p
                    if exists(full) && !found.contains(full) { found.append(full) }
                }
                section = l; path = nil; relative = true
            } else if l.hasPrefix("Path=") { path = String(l.dropFirst(5)) }
            else if l == "IsRelative=0" { relative = false }
        }
        return found
    }

    static func scan(_ b: Browser, _ dir: String, _ r: ScanResult) {
        let profile = leaf(dir)
        r.profiles.append((b.name, profile))
        let first = r.items.count
        defer { r.items[first...].forEach { $0.profileDir = dir } }
        r.guarded(b, profile, "extensions") { try extensions(b, dir, profile, r) }
        r.guarded(b, profile, "search engines") { try search(b, dir, profile, r) }
        r.guarded(b, profile, "notification permissions") { try notifications(b, dir, profile, r) }
        r.guarded(b, profile, "home page") { homePage(b, dir, profile, r) }
    }

    static func extensions(_ b: Browser, _ dir: String, _ profile: String, _ r: ScanResult) throws {
        guard let addons = try JSONText.load(join(dir, "extensions.json"))?["addons"] as? [Any] else { return }
        let settings = try JSONText.load(join(dir, "extension-settings.json"))
        let newTab = (settings?.at("url_overrides.newTabPage.precedenceList") as? [Any] ?? []).compactMap { $0 as? JObj }
        for a in addons.compactMap({ $0 as? JObj }) {
            let location = a.str("location") ?? ""
            guard let id = a.str("id"), a.str("type") == "extension", !location.hasPrefix("app-builtin"), !location.hasPrefix("app-system") else { continue }
            let name = a.str("defaultLocale.name") ?? id
            let file = a.str("path"), active = a.flag("active")
            let remove = Change { try removeExtension(dir, id, file) }
            r.items.append(Item(.ext, b, profile, name, detail: "\(id)  v\(a.str("version") ?? "?")", status: active ? "Enabled" : "Disabled",
                                note: location == "app-profile" ? "" : "Installed from outside the profile: it may come back.", remove: remove))
            if let entry = newTab.first(where: { $0.str("id") == id }) {
                r.items.append(Item(.newTab, b, profile, "New tab page replaced by \(name)", detail: entry.str("value") ?? "",
                                    status: active ? "Active" : "Disabled", note: "Removing it deletes the extension.", remove: remove))
            }
        }
    }

    static func removeExtension(_ dir: String, _ id: String, _ file: String?) throws {
        let json = join(dir, "extensions.json")
        if let o = try JSONText.load(json), let addons = o["addons"] as? [Any] {
            o["addons"] = addons.filter { ($0 as? JObj)?.str("id") != id }
            try Backup.writeJSON(json, o)
        }
        let settings = join(dir, "extension-settings.json")
        if let s = try JSONText.load(settings) {
            var changed = false
            _ = strip(s, id, &changed)
            if changed { try Backup.writeJSON(settings, s) }
        }
        // Only delete the add-on file when it lives inside this profile.
        if let f = file, (f as NSString).standardizingPath.hasPrefix((join(dir, "extensions") as NSString).standardizingPath + "/") { try Backup.take(f) }
        if !id.contains("/") {
            try Backup.take(join(dir, "extensions", id + ".xpi"))
            try Backup.take(join(dir, "extensions", id))
        }
        try Backup.take(join(dir, "addonStartup.json.lz4"))   // Firefox rebuilds this cache
    }

    static func strip(_ node: Any, _ id: String, _ changed: inout Bool) -> Any {
        if let o = node as? JObj { for k in o.keys { o[k] = strip(o[k]!, id, &changed) } }
        if let a = node as? [Any] {
            let kept = a.filter { ($0 as? JObj)?.str("id") != id }
            if kept.count != a.count { changed = true }
            return kept.map { strip($0, id, &changed) }
        }
        return node
    }

    static func loadSearch(_ dir: String) throws -> JObj? {
        let f = join(dir, "search.json.mozlz4")
        guard exists(f) else { return nil }
        return try JSONText.parse(MozLz4.decode(Data(contentsOf: URL(fileURLWithPath: f)))) as? JObj
    }
    static func saveSearch(_ dir: String, _ o: JObj) throws {
        try Backup.write(join(dir, "search.json.mozlz4"), MozLz4.encode(Data(JSONText.write(o).utf8)))
    }
    static func clearDefault(_ o: JObj) { for k in ["defaultEngineId", "defaultEngineIdHash", "current", "hash"] { o.remove(at: "metaData." + k) } }
    static func engineKey(_ e: JObj) -> String { e.str("id") ?? e.str("_name") ?? "" }

    static func search(_ b: Browser, _ dir: String, _ profile: String, _ r: ScanResult) throws {
        guard let o = try loadSearch(dir), let engines = o["engines"] as? [Any] else { return }
        let defId = o.str("metaData.defaultEngineId") ?? "", defName = o.str("metaData.current") ?? ""
        let reset = Change { if let s = try loadSearch(dir) { clearDefault(s); try saveSearch(dir, s) } }
        var found = false
        for e in engines.compactMap({ $0 as? JObj }) where !e.flag("_metaData.hidden") {
            let key = engineKey(e), name = e.str("_name") ?? key
            let builtIn = e.flag("_isAppProvided") || e.flag("_isConfigEngine") || (e.str("_loadPath") ?? "").hasPrefix("[app]")
            let url = (e["_urls"] as? [Any])?.compactMap { ($0 as? JObj)?.str("template") }.first ?? ""
            let isDefault = (!defId.isEmpty && defId == e.str("id")) || (!defName.isEmpty && defName == e.str("_name"))
            found = found || isDefault
            let remove = Change {
                guard let s = try loadSearch(dir), let list = s["engines"] as? [Any],
                      let target = list.compactMap({ $0 as? JObj }).first(where: { engineKey($0) == key }) else { return }
                if builtIn {
                    let meta = target["_metaData"] as? JObj ?? JObj()
                    meta["hidden"] = true
                    target["_metaData"] = meta
                } else { s["engines"] = list.filter { ($0 as? JObj) !== target } }
                if isDefault { clearDefault(s) }
                try saveSearch(dir, s)
            }
            r.items.append(Item(.search, b, profile, name, detail: builtIn ? "Built into Firefox" : url, status: isDefault ? "DEFAULT" : "",
                                note: builtIn ? "Built-in engines are hidden rather than deleted." : e.str("_extensionID") != nil ? "Added by an extension: delete the extension too." : "",
                                isDefault: isDefault, remove: remove, reset: reset))
        }
        if !found {
            r.items.append(Item(.search, b, profile, defName.isEmpty ? "Built-in default" : defName, detail: "Firefox's own default for this region",
                                status: "DEFAULT", isDefault: true, reset: reset))
        }
    }

    static func notifications(_ b: Browser, _ dir: String, _ profile: String, _ r: ScanResult) throws {
        let db = join(dir, "permissions.sqlite")
        guard exists(db) else { return }
        for row in try Db.readCopy(db, "SELECT id, origin FROM moz_perms WHERE type = 'desktop-notification' AND permission = 1 ORDER BY origin") {
            func change(_ sql: String) -> Change {
                Change {
                    try Backup.copy(db); try Backup.copy(db + "-wal")
                    try Db.query(db, sql, [row[0]])
                }
            }
            let item = Item(.notification, b, profile, row[1], detail: "Allowed to send notifications", status: "Allowed",
                            remove: change("DELETE FROM moz_perms WHERE id = ?"))
            item.block = change("UPDATE moz_perms SET permission = 2 WHERE id = ?")
            r.items.append(item)
        }
    }

    static func homePage(_ b: Browser, _ dir: String, _ profile: String, _ r: ScanResult) {
        var seen = Set<String>()
        for pref in ["browser.startup.homepage", "browser.newtab.url"] {
            for file in ["user.js", "prefs.js"] {
                guard let text = try? String(contentsOfFile: join(dir, file), encoding: .utf8) else { continue }
                let prefix = "user_pref(\"\(pref)\","
                for line in text.components(separatedBy: .newlines) {
                    let l = line.trimmingCharacters(in: .whitespaces)
                    guard l.hasPrefix(prefix), let a = l.dropFirst(prefix.count).firstIndex(of: "\""), let z = l.lastIndex(of: "\""), a < z,
                          seen.insert(pref).inserted else { continue }
                    let value = String(l[l.index(after: a)..<z])
                    let item = Item(.newTab, b, profile, pref.hasSuffix("homepage") ? "Home page" : "New tab address", detail: value, status: "Set",
                                    remove: Change { try dropPref(dir, prefix) })
                    item.setValue = { try setPref(dir, pref, $0) }
                    r.items.append(item)
                }
            }
        }
        if !seen.contains("browser.startup.homepage") {
            let item = Item(.newTab, b, profile, "Home page", detail: "Firefox Home (default)")
            item.setValue = { try setPref(dir, "browser.startup.homepage", $0) }
            r.items.append(item)
        }
    }

    // Firefox does not sign these preferences, so a new home page can be written directly.
    static func setPref(_ dir: String, _ pref: String, _ value: String) throws {
        let prefix = "user_pref(\"\(pref)\","
        let escaped = value.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        for file in ["prefs.js", "user.js"] {
            let path = join(dir, file)
            if !exists(path) && file == "user.js" { continue }
            var lines = exists(path) ? try String(contentsOfFile: path, encoding: .utf8).components(separatedBy: "\n") : []
            if lines.last == "" { lines.removeLast() }
            let before = lines.count
            lines.removeAll { $0.trimmingCharacters(in: .whitespaces).hasPrefix(prefix) }
            if file == "user.js" && lines.count == before { continue }
            lines.append("\(prefix) \"\(escaped)\");")
            try Backup.write(path, Data((lines.joined(separator: "\n") + "\n").utf8))
        }
    }

    static func dropPref(_ dir: String, _ prefix: String) throws {
        for file in ["user.js", "prefs.js"] {
            let path = join(dir, file)
            guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { continue }
            let lines = text.components(separatedBy: "\n")
            let kept = lines.filter { !$0.trimmingCharacters(in: .whitespaces).hasPrefix(prefix) }
            if kept.count != lines.count { try Backup.write(path, Data(kept.joined(separator: "\n").utf8)) }
        }
    }
}

// ---------------------------------------------------------------- Safari
// macOS guards Safari's files: without Full Disk Access for Browser Health they cannot be read.
enum Safari {
    static let access = "Give Browser Health \"Full Disk Access\" (System Settings > Privacy & Security), then Rescan"

    static func scan(_ b: Browser, _ home: String, _ realHome: Bool, _ r: ScanResult) {
        r.profiles.append((b.name, "Safari"))
        if realHome { r.guarded(b, "Safari", "extensions") { try extensions(b, r) } }
        r.guarded(b, "Safari", "notification permissions. \(access)") { try notifications(b, home, r) }
        r.guarded(b, "Safari", "search engine and home page. \(access)") { try preferences(b, home, realHome, r) }
    }

    static func run(_ tool: String, _ args: [String]) throws -> String {
        let p = Process(), pipe = Pipe()
        p.executableURL = URL(fileURLWithPath: tool); p.arguments = args
        p.standardOutput = pipe; p.standardError = Pipe()
        try p.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        guard p.terminationStatus == 0 else { throw Failure("\(leaf(tool)) failed (exit \(p.terminationStatus))") }
        return String(decoding: data, as: UTF8.self)
    }

    static func extensions(_ b: Browser, _ r: ScanResult) throws {
        var seen = Set<String>()
        for point in ["com.apple.Safari.web-extension", "com.apple.Safari.extension", "com.apple.Safari.content-blocker"] {
            for (id, path) in parsePlugins(try run("/usr/bin/pluginkit", ["-mAvvv", "-p", point])) where seen.insert(id).inserted {
                guard let range = path.range(of: ".app/") else { continue }
                let app = String(path[..<range.lowerBound]) + ".app"
                if app.hasPrefix("/System/") || id.hasPrefix("com.apple.") { continue }
                let info = NSDictionary(contentsOfFile: join(path, "Contents", "Info.plist"))
                let name = info?["CFBundleDisplayName"] as? String ?? info?["CFBundleName"] as? String ?? id
                let trash = Change { try FileManager.default.trashItem(at: URL(fileURLWithPath: app), resultingItemURL: nil) }
                r.items.append(Item(.ext, b, "Safari", name, detail: "\(id)  in \(app)", status: "Installed",
                                    note: "Safari extensions are part of an app: deleting moves \(leaf(app)) to the Trash.", remove: trash))
            }
        }
    }

    static func parsePlugins(_ output: String) -> [(String, String)] {
        var found: [(String, String)] = [], id: String?
        for line in output.components(separatedBy: "\n") {
            let l = line.trimmingCharacters(in: .whitespaces)
            if l.hasPrefix("Path = "), let i = id { found.append((i, String(l.dropFirst(7)))); id = nil }
            else if !l.contains(" = "), let open = l.firstIndex(of: "("), l.hasSuffix(")") {
                id = l[..<open].split(whereSeparator: { " \t+-!=?".contains($0) && $0 != "-" }).last.map(String.init)
            }
        }
        return found
    }

    static func plist(_ path: String) throws -> NSMutableDictionary? {
        guard exists(path) else { return nil }
        let data = try Data(contentsOf: URL(fileURLWithPath: path))
        return try PropertyListSerialization.propertyList(from: data, options: .mutableContainersAndLeaves, format: nil) as? NSMutableDictionary
    }
    static func save(_ path: String, _ d: NSDictionary) throws {
        try Backup.write(path, PropertyListSerialization.data(fromPropertyList: d, format: .binary, options: 0))
    }

    static func notifications(_ b: Browser, _ home: String, _ r: ScanResult) throws {
        let path = join(home, "Library/Safari/UserNotificationPermissions.plist")
        guard let d = try plist(path) else {
            // A folder we may not look into reports its files as missing.
            _ = try FileManager.default.contentsOfDirectory(atPath: join(home, "Library/Safari"))
            return
        }
        for case let origin as String in d.allKeys.sorted(by: { "\($0)" < "\($1)" }) {
            guard (d[origin] as? NSDictionary)?["Permission"] as? Bool == true else { continue }
            let block = Change {
                guard let now = try plist(path), let entry = now[origin] as? NSMutableDictionary else { return }
                entry["Permission"] = false
                try save(path, now)
            }
            let forget = Change {
                guard let now = try plist(path) else { return }
                now.removeObject(forKey: origin)
                try save(path, now)
            }
            let item = Item(.notification, b, "Safari", origin, detail: "Allowed to send notifications", status: "Allowed", remove: forget)
            item.block = block
            r.items.append(item)
        }
    }

    static func preferences(_ b: Browser, _ home: String, _ realHome: Bool, _ r: ScanResult) throws {
        let path = join(home, "Library/Containers/com.apple.Safari/Data/Library/Preferences/com.apple.Safari.plist")
        let d = try plist(path)
        let engine = d?["SearchProviderShortName"] as? String ?? d?["SearchProviderIdentifier"] as? String
        r.items.append(Item(.search, b, "Safari", engine ?? "Built-in default", detail: "Safari only offers its own list: use \"Choose another in browser\"",
                            status: "DEFAULT", isDefault: true))
        let page = d?["HomePage"] as? String ?? ""
        let remove = Change {
            if realHome { try Backup.copy(path); _ = try run("/usr/bin/defaults", ["delete", "com.apple.Safari", "HomePage"]) }
            else if let now = try plist(path) { now.removeObject(forKey: "HomePage"); try save(path, now) }
        }
        let item = Item(.newTab, b, "Safari", "Home page", detail: page.isEmpty ? "Safari default" : page, status: page.isEmpty ? "" : "Set",
                        remove: page.isEmpty ? nil : remove)
        item.setValue = { url in
            if realHome { try Backup.copy(path); _ = try run("/usr/bin/defaults", ["write", "com.apple.Safari", "HomePage", "-string", url]) }
            else { let now = try plist(path) ?? NSMutableDictionary(); now["HomePage"] = url; try save(path, now) }
        }
        r.items.append(item)
    }
}

// ---------------------------------------------------------------- browsers
enum Scanner {
    static var home: String?   // set by --home to scan a copied or test profile instead of this user's
    static var homeDir: String { home ?? NSHomeDirectory() }

    static func known() -> [Browser] {
        let support = join(homeDir, "Library/Application Support")
        Backup.root = join(support, "DCToolKit/BrowserHealthBackup")
        func c(_ name: String, _ id: String, _ url: String, _ dir: String, _ family: Family = .chromium) -> Browser {
            Browser(name: name, bundleID: id, settingsURL: url, dataDir: join(support, dir), family: family)
        }
        return [
            c("Google Chrome", "com.google.Chrome", "chrome://settings/search", "Google/Chrome"),
            c("Chrome Beta", "com.google.Chrome.beta", "chrome://settings/search", "Google/Chrome Beta"),
            c("Microsoft Edge", "com.microsoft.edgemac", "edge://settings/search", "Microsoft Edge"),
            c("Brave", "com.brave.Browser", "brave://settings/search", "BraveSoftware/Brave-Browser"),
            c("Vivaldi", "com.vivaldi.Vivaldi", "vivaldi://settings/search", "Vivaldi"),
            c("Chromium", "org.chromium.Chromium", "chrome://settings/search", "Chromium"),
            c("Arc", "company.thebrowser.Browser", "arc://settings/search", "Arc/User Data"),
            c("Opera", "com.operasoftware.Opera", "opera://settings", "com.operasoftware.Opera"),
            c("Opera GX", "com.operasoftware.OperaGX", "opera://settings", "com.operasoftware.OperaGX"),
            c("Firefox", "org.mozilla.firefox", "about:preferences#search", "Firefox", .firefox),
            Browser(name: "Safari", bundleID: "com.apple.Safari", settingsURL: "", dataDir: join(homeDir, "Library/Safari"), family: .safari),
        ]
    }

    static func scan() -> ScanResult {
        let r = ScanResult()
        for b in known() {
            if b.family == .safari {
                if home == nil || exists(b.dataDir) { r.browsers.append(b.name); Safari.scan(b, homeDir, home == nil, r) }
                continue
            }
            let profiles = b.family == .firefox ? Firefox.profiles(b.dataDir) : Chromium.profiles(b.dataDir)
            if profiles.isEmpty { continue }
            r.browsers.append(b.name)
            for dir in profiles {
                r.guarded(b, leaf(dir), "the profile") { if b.family == .firefox { Firefox.scan(b, dir, r) } else { try Chromium.scan(b, dir, r) } }
            }
        }
        return r
    }

    static func report(_ r: ScanResult) -> String {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd HH:mm"
        var out = "Browser Health report - \(Host.current().localizedName ?? "Mac") - \(f.string(from: Date()))\n"
        out += "Browsers found: " + (r.browsers.isEmpty ? "none" : r.browsers.joined(separator: ", ")) + "\n"
        for k in Kind.allCases {
            out += "\n== \(k.title)\n"
            for i in r.items where i.kind == k {
                out += "  [\(i.browser.name) / \(i.profile)] \(i.name)" + (i.status.isEmpty ? "" : "  (\(i.status))") + "  \(i.detail)\n"
            }
        }
        for e in r.errors { out += "! \(e)\n" }
        return out
    }
}
