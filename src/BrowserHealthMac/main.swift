// Browser Health (macOS) - the Mac version of "Browser Health.exe".
//
//   open "Browser Health.app"
//   "Browser Health.app/Contents/MacOS/BrowserHealth" --scan     print a text report (read-only)
//   --home DIR                                                   use DIR as the home folder (copied or test profiles)
//
// Build: src/BrowserHealthMac/build.sh (Xcode command line tools).
import AppKit

final class Page: NSObject, NSTableViewDataSource, NSTableViewDelegate {
    let table = NSTableView()
    var items: [Item] = []
    var onSelect: (() -> Void)?
    var selected: [Item] { table.selectedRowIndexes.map { items[$0] } }

    func numberOfRows(in tableView: NSTableView) -> Int { items.count }
    func tableViewSelectionDidChange(_ notification: Notification) { onSelect?() }
    func tableView(_ tableView: NSTableView, viewFor column: NSTableColumn?, row: Int) -> NSView? {
        let i = items[row]
        let values = ["browser": i.browser.name, "profile": i.profile, "name": i.name, "status": i.status, "detail": i.detail]
        let label = NSTextField(labelWithString: values[column!.identifier.rawValue] ?? "")
        label.lineBreakMode = .byTruncatingTail
        label.toolTip = label.stringValue
        if i.isDefault { label.font = .boldSystemFont(ofSize: NSFont.systemFontSize) }
        return label
    }
}

final class Controller: NSObject, NSWindowDelegate, NSTabViewDelegate {
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 980, height: 600),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
    let tabs = NSTabView()
    let pages = Kind.allCases.map { _ in Page() }
    let found = NSTextField(labelWithString: "")
    let note = NSTextField(wrappingLabelWithString: "")
    let browserBox = NSPopUpButton()
    let profileBox = NSPopUpButton()
    static let allBrowsers = "All browsers", allProfiles = "All profiles"
    var result = ScanResult()
    var actions: [() -> Void] = []

    override init() {
        super.init()
        window.title = "Browser Health"
        window.minSize = NSSize(width: 760, height: 440)
        window.delegate = self
        buildUI()
        window.center()
    }

    func button(_ title: String, _ action: @escaping () -> Void) -> NSButton {
        let b = NSButton(title: title, target: self, action: #selector(pressed(_:)))
        b.bezelStyle = .rounded
        b.tag = actions.count
        actions.append(action)
        return b
    }
    @objc func pressed(_ sender: NSButton) { actions[sender.tag]() }

    func buildUI() {
        found.lineBreakMode = .byTruncatingTail
        found.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let top = NSStackView(views: [button("Rescan") { [unowned self] in rescan() }, button("Save report…") { [unowned self] in saveReport() },
                                      button("Open backups") { [unowned self] in openBackups() }, found])
        for kind in Kind.allCases {
            let page = pages[kind.rawValue]
            for (id, title, width) in [("browser", "Browser", 110), ("profile", "Profile", 110), ("name", "Name", 260), ("status", "Status", 90), ("detail", "Details", 360)] {
                let c = NSTableColumn(identifier: NSUserInterfaceItemIdentifier(id))
                c.title = title; c.width = CGFloat(width)
                page.table.addTableColumn(c)
            }
            page.table.allowsMultipleSelection = true
            page.table.usesAlternatingRowBackgroundColors = true
            page.table.columnAutoresizingStyle = .lastColumnOnlyAutoresizingStyle
            page.table.dataSource = page; page.table.delegate = page
            page.onSelect = { [unowned self] in showNote() }
            let scroll = NSScrollView()
            scroll.documentView = page.table
            scroll.hasVerticalScroller = true; scroll.hasHorizontalScroller = true
            scroll.borderType = .bezelBorder
            var buttons: [NSView] = []
            switch kind {
            case .ext: buttons = [button("Remove Selected") { [unowned self] in apply("Remove") { $0.remove } }]
            case .search: buttons = [button("Remove Selected") { [unowned self] in apply("Remove") { $0.remove } },
                                     button("Change Default…") { [unowned self] in changeDefault() },
                                     button("Reset Default to Built-in") { [unowned self] in apply("Reset the default search engine for") { $0.resetDefault } }]
            case .notification: buttons = [button("Remove Permission") { [unowned self] in apply("Remove the notification permission of") { $0.remove } },
                                           button("Block Selected") { [unowned self] in apply("Block notifications from") { $0.block } }]
            case .newTab: buttons = [button("Change…") { [unowned self] in changePage() },
                                     button("Remove Selected") { [unowned self] in apply("Remove") { $0.remove } }]
            }
            buttons.append(button("Select All") { page.table.selectAll(nil) })
            let bar = NSStackView(views: buttons)
            let stack = NSStackView(views: [scroll, bar])
            stack.orientation = .vertical; stack.alignment = .leading
            stack.edgeInsets = NSEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
            scroll.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -16).isActive = true
            scroll.setContentHuggingPriority(.defaultLow, for: .vertical)
            let tab = NSTabViewItem(identifier: kind.rawValue)
            // The tab view sizes the holder; the stack is pinned inside it (a bare stack collapses on hidden tabs).
            let holder = NSView(frame: NSRect(x: 0, y: 0, width: 940, height: 440))
            stack.translatesAutoresizingMaskIntoConstraints = false
            holder.addSubview(stack)
            NSLayoutConstraint.activate([
                stack.leadingAnchor.constraint(equalTo: holder.leadingAnchor), stack.trailingAnchor.constraint(equalTo: holder.trailingAnchor),
                stack.topAnchor.constraint(equalTo: holder.topAnchor), stack.bottomAnchor.constraint(equalTo: holder.bottomAnchor),
            ])
            tab.label = kind.title; tab.view = holder
            tabs.addTabViewItem(tab)
        }
        tabs.delegate = self
        note.maximumNumberOfLines = 3
        note.isSelectable = true
        note.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        browserBox.target = self; browserBox.action = #selector(browserChosen)
        profileBox.target = self; profileBox.action = #selector(profileChosen)
        browserBox.widthAnchor.constraint(equalToConstant: 200).isActive = true
        profileBox.widthAnchor.constraint(equalToConstant: 260).isActive = true
        let filter = NSStackView(views: [NSTextField(labelWithString: "Browser:"), browserBox, NSTextField(labelWithString: "Profile:"), profileBox])
        let main = NSStackView(views: [top, filter, tabs, note])
        main.orientation = .vertical; main.alignment = .leading; main.spacing = 8
        main.edgeInsets = NSEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
        main.translatesAutoresizingMaskIntoConstraints = false
        let content = NSView()
        window.contentView = content
        content.addSubview(main)
        NSLayoutConstraint.activate([
            main.leadingAnchor.constraint(equalTo: content.leadingAnchor), main.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            main.topAnchor.constraint(equalTo: content.topAnchor), main.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            tabs.widthAnchor.constraint(equalTo: main.widthAnchor, constant: -24), note.widthAnchor.constraint(equalTo: main.widthAnchor, constant: -24),
            note.heightAnchor.constraint(equalToConstant: 50),
        ])
        tabs.setContentHuggingPriority(.defaultLow, for: .vertical)
    }

    var page: Page { pages[tabs.selectedTabViewItem.map { tabs.indexOfTabViewItem($0) } ?? 0] }
    func tabView(_ tabView: NSTabView, didSelect tabViewItem: NSTabViewItem?) { showNote() }
    func windowWillClose(_ notification: Notification) { NSApp.terminate(nil) }

    func showNote() {
        let s = page.selected
        note.stringValue = s.count == 1 ? s[0].detail + "\n" + s[0].note : "Select one or more rows. The current default search engine is shown in bold."
    }

    @discardableResult
    func ask(_ text: String, _ buttons: [String] = ["OK"], info: String = "") -> Bool {
        let a = NSAlert()
        a.messageText = text; a.informativeText = info
        for b in buttons { a.addButton(withTitle: b) }
        return a.runModal() == .alertFirstButtonReturn
    }

    func rescan() {
        result = Scanner.scan()
        fillBrowsers()
        showItems()
        found.stringValue = result.browsers.isEmpty ? "No supported browsers found." : "Found: " + result.browsers.joined(separator: ", ")
        showNote()
        if !result.errors.isEmpty { ask("Some items could not be read", info: result.errors.joined(separator: "\n\n")) }
    }

    // Refills the drop-downs after a scan, keeping the current choice when it still exists.
    func fillBrowsers() {
        let browser = browserBox.titleOfSelectedItem, profile = profileBox.titleOfSelectedItem
        fill(browserBox, [Controller.allBrowsers] + result.browsers, keep: browser)
        fillProfiles(keep: profile)
    }

    // Added through the menu: NSPopUpButton.addItem drops entries with repeated titles.
    func fill(_ box: NSPopUpButton, _ titles: [String], keep: String?) {
        box.removeAllItems()
        for t in titles { box.menu?.addItem(NSMenuItem(title: t, action: nil, keyEquivalent: "")) }
        box.selectItem(at: keep.flatMap { titles.firstIndex(of: $0) } ?? 0)
    }

    func fillProfiles(keep: String?) {
        let browser = browserBox.titleOfSelectedItem
        fill(profileBox, [Controller.allProfiles] + result.profiles.filter { $0.browser == browser }.map { $0.name }, keep: keep)
        profileBox.isEnabled = browser != Controller.allBrowsers
    }

    @objc func browserChosen() { fillProfiles(keep: nil); showItems() }
    @objc func profileChosen() { showItems() }

    func showItems() {
        let browser = browserBox.titleOfSelectedItem, profile = profileBox.titleOfSelectedItem
        for kind in Kind.allCases {
            let p = pages[kind.rawValue]
            p.items = result.items.filter {
                $0.kind == kind && (browser == Controller.allBrowsers || $0.browser.name == browser)
                    && (profile == Controller.allProfiles || $0.profile == profile)
            }
            p.table.deselectAll(nil)
            p.table.reloadData()
            tabs.tabViewItem(at: kind.rawValue).label = "\(kind.title) (\(p.items.count))"
        }
        showNote()
    }

    func running(_ b: Browser) -> [NSRunningApplication] {
        Scanner.home == nil ? NSRunningApplication.runningApplications(withBundleIdentifier: b.bundleID) : []
    }

    func close(_ b: Browser) -> Bool {
        running(b).forEach { $0.terminate() }
        for attempt in 0..<40 {
            if running(b).allSatisfy({ $0.isTerminated }) { return true }
            if attempt == 20 { running(b).forEach { $0.forceTerminate() } }
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        }
        return false
    }

    func apply(_ verb: String, _ pick: (Item) -> Change?) {
        let items = page.selected.filter { pick($0) != nil }
        if items.isEmpty { ask("Select at least one row this action applies to."); return }
        var names = items.prefix(12).map { "\($0.browser.name): \($0.name)" }.joined(separator: "\n")
        if items.count > 12 { names += "\n… and \(items.count - 12) more" }
        let notes = Set(items.map { $0.note }.filter { !$0.isEmpty }).sorted().joined(separator: "\n")
        guard ask("\(verb)?", ["Continue", "Cancel"], info: names + (notes.isEmpty ? "" : "\n\n" + notes) + "\n\nA backup of changed files is kept on this Mac.") else { return }
        run(items, pick)
    }

    func run(_ items: [Item], _ pick: (Item) -> Change?) {
        var seenBrowsers = Set<String>()
        for b in items.map({ $0.browser }) where seenBrowsers.insert(b.name).inserted && !running(b).isEmpty {
            guard ask("\(b.name) is running and has to be closed first.", ["Close It", "Cancel"], info: "Unsaved work in the browser may be lost.") else { return }
            if !close(b) { ask("Could not close \(b.name). Nothing was changed."); return }
        }
        var errors: [String] = [], done = Set<ObjectIdentifier>()
        for i in items {
            let change = pick(i)!
            guard done.insert(ObjectIdentifier(change)).inserted else { continue }
            do { try change.run() } catch { errors.append("\(i.browser.name): \(i.name) - \(error.localizedDescription)") }
        }
        rescan()
        if !errors.isEmpty { ask("Some changes failed", info: errors.joined(separator: "\n\n")) }
    }

    func one(_ what: String) -> Item? {
        if page.selected.count == 1 { return page.selected[0] }
        ask("Select one \(what) first.")
        return nil
    }

    func changeDefault() {
        guard let i = one("search engine (the one that should become the default)") else { return }
        if i.isDefault { ask("\(i.name) is already the default.", info: "Select the engine you want instead."); return }
        // Browsers sign this setting (Safari guards it), so it is changed in the browser itself and then checked here.
        let safari = i.browser.family == .safari
        guided(i, i.browser.settingsURL, copy: i.browser.settingsURL,
               task: "make \"\(i.name)\" the default search engine" + (safari ? " (Safari > Settings > Search)" : "")) {
            $0.kind == .search && $0.isDefault && $0.name == i.name
        }
    }

    func changePage() {
        guard let i = one("home or startup page") else { return }
        if i.setValue == nil && i.changePage == nil { ask("This page comes from an extension.", info: "Remove it instead."); return }
        guard let url = input("New address for \"\(i.name)\" in \(i.browser.name) / \(i.profile):", i.status.isEmpty ? "https://" : i.detail) else { return }
        guard let parsed = URL(string: url), ["http", "https", "about"].contains(parsed.scheme?.lowercased() ?? ""),
              url.rangeOfCharacter(from: .newlines) == nil else { ask("Enter a full address, such as https://www.google.com"); return }
        if let set = i.setValue {
            let change = Change { try set(url) }
            run([i]) { _ in change }
            return
        }
        func trimmed(_ s: String) -> String { s.hasSuffix("/") ? String(s.dropLast()) : s }
        guided(i, i.changePage!, copy: url, task: "set the \(i.name.lowercased()) to \(url) (copied to the clipboard)") {
            $0.kind == .newTab && $0.name == i.name && trimmed($0.detail) == trimmed(url)
        }
    }

    // Opens the browser's settings, waits for the technician, then rescans to confirm the change.
    func guided(_ i: Item, _ address: String, copy: String, task: String, done: (Item) -> Bool) {
        if !copy.isEmpty {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(copy, forType: .string)
        }
        var args = ["-b", i.browser.bundleID]
        if i.browser.family == .chromium && i.profileDir != i.browser.dataDir {
            args = ["-n"] + args + ["--args", "--profile-directory=\(leaf(i.profileDir))", address]
        } else if !address.isEmpty { args.append(address) }
        if Scanner.home == nil { _ = try? Safari.run("/usr/bin/open", args) }
        guard ask("In \(i.browser.name), profile \(i.profile), \(task).", ["Check Now", "Cancel"],
                  info: address.isEmpty ? "" : "If the settings page did not open, type this in the address bar:\n\(address)") else { return }
        rescan()
        let ok = result.items.contains { $0.browser.name == i.browser.name && $0.profileDir == i.profileDir && done($0) }
        ask(ok ? "Confirmed: the change is in place." : "The change does not show yet.",
            info: ok ? "" : "Quit the browser so it saves its settings, then click Rescan.")
    }

    func input(_ prompt: String, _ value: String) -> String? {
        let a = NSAlert()
        a.messageText = prompt
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 360, height: 24))
        field.stringValue = value
        a.accessoryView = field
        a.addButton(withTitle: "OK"); a.addButton(withTitle: "Cancel")
        a.window.initialFirstResponder = field
        return a.runModal() == .alertFirstButtonReturn ? field.stringValue.trimmingCharacters(in: .whitespaces) : nil
    }

    func saveReport() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "BrowserHealth.txt"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try Scanner.report(result).write(to: url, atomically: true, encoding: .utf8) } catch { ask("Could not save the report", info: error.localizedDescription) }
    }

    func openBackups() {
        try? FileManager.default.createDirectory(atPath: Backup.root, withIntermediateDirectories: true)
        NSWorkspace.shared.open(URL(fileURLWithPath: Backup.root))
    }
}

let args = Array(CommandLine.arguments.dropFirst())
if let n = args.firstIndex(of: "--home"), n + 1 < args.count { Scanner.home = (args[n + 1] as NSString).standardizingPath }
if args.contains("--scan") {
    print(Scanner.report(Scanner.scan()), terminator: "")
    exit(0)
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    var controller: Controller!
    func applicationDidFinishLaunching(_ notification: Notification) {
        controller = Controller()
        controller.window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        controller.rescan()
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.regular)
let menu = NSMenu(), appItem = NSMenuItem(), appMenu = NSMenu(), editItem = NSMenuItem(), editMenu = NSMenu(title: "Edit")
appMenu.addItem(withTitle: "Quit Browser Health", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
appItem.submenu = appMenu; editItem.submenu = editMenu
menu.addItem(appItem); menu.addItem(editItem)
app.mainMenu = menu
let delegate = AppDelegate()
app.delegate = delegate
app.run()
