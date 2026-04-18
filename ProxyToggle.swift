import Cocoa
import Foundation
import UserNotifications

// MARK: — Настройки
let PROXY_HOST = "127.0.0.1"
let PROXY_PORT = "8080"
let SOCKS_HOST = "127.0.0.1"
let SOCKS_PORT = "1080"

// MARK: — Shell
@discardableResult
func shell(_ cmd: String, asAdmin: Bool = false) -> String {
    let task = Process()
    let pipe = Pipe()
    task.executableURL = URL(fileURLWithPath: "/bin/bash")
    task.arguments = ["-c", asAdmin ? "sudo \(cmd)" : cmd]
    task.standardOutput = pipe
    task.standardError = Pipe()
    try? task.run()
    task.waitUntilExit()
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
}

extension String {
    var sq: String { "'\(self.replacingOccurrences(of: "'", with: "'\\''"))'" }
}

// MARK: — Network
func getActiveService() -> String? {
    let iface = shell("route -n get default 2>/dev/null | awk '/interface:/{print $2}'")
    guard !iface.isEmpty else { return nil }
    let cmd = """
    networksetup -listnetworkserviceorder 2>/dev/null | awk -v dev='\(iface)' \
    '/^\\([0-9]+\\)/ { name=$0; gsub(/^\\([0-9]+\\) /,"",name) } \
    $0 ~ "Device: "dev")" { print name; exit }'
    """
    let r = shell(cmd)
    return r.isEmpty ? nil : r
}

func proxyEnabledFlag(_ cmd: String, service: String) -> Bool {
    shell("\(cmd) \(service.sq) 2>/dev/null | awk '/^Enabled:/{print $2}'") == "Yes"
}

/// Совпадает с proxy_toggle.sh: включён, если активен HTTP, HTTPS (Secure) или SOCKS.
func isProxyEnabled() -> Bool {
    guard let svc = getActiveService() else { return false }
    return proxyEnabledFlag("networksetup -getwebproxy", service: svc)
        || proxyEnabledFlag("networksetup -getsecurewebproxy", service: svc)
        || proxyEnabledFlag("networksetup -getsocksfirewallproxy", service: svc)
}

func proxyOn() {
    guard let svc = getActiveService() else { return }
    let q = svc.sq
    shell([
        "networksetup -setwebproxy \(q) \(PROXY_HOST) \(PROXY_PORT)",
        "networksetup -setsecurewebproxy \(q) \(PROXY_HOST) \(PROXY_PORT)",
        "networksetup -setsocksfirewallproxy \(q) \(SOCKS_HOST) \(SOCKS_PORT)",
        "networksetup -setwebproxystate \(q) on",
        "networksetup -setsecurewebproxystate \(q) on",
        "networksetup -setsocksfirewallproxystate \(q) on"
    ].joined(separator: " && "), asAdmin: true)
}

func proxyOff() {
    guard let svc = getActiveService() else { return }
    let q = svc.sq
    shell([
        "networksetup -setwebproxystate \(q) off",
        "networksetup -setsecurewebproxystate \(q) off",
        "networksetup -setsocksfirewallproxystate \(q) off"
    ].joined(separator: " && "), asAdmin: true)
}

// MARK: — AppDelegate
class AppDelegate: NSObject, NSApplicationDelegate {
    var statusItem: NSStatusItem!
    var timer: Timer?

    func applicationDidFinishLaunching(_ n: Notification) {
        NSApp.setActivationPolicy(.accessory)
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        updateUI()
        timer = Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { [weak self] _ in
            self?.updateUI()
        }
    }

    func updateUI() {
        let on = isProxyEnabled()
        DispatchQueue.main.async { [weak self] in
            guard let self = self, let btn = self.statusItem.button else { return }
            if #available(macOS 11.0, *) {
                let sym = on ? "network" : "network.slash"
                let img = NSImage(systemSymbolName: sym, accessibilityDescription: nil)
                img?.isTemplate = true
                btn.image = img
                btn.title = on ? "  ON" : "  OFF"
            } else {
                btn.title = on ? "🌐 ON" : "🔴 OFF"
            }
            self.buildMenu(on: on)
        }
    }

    func buildMenu(on: Bool) {
        let menu = NSMenu()

        let svc = getActiveService() ?? "—"
        let iface = shell("route -n get default 2>/dev/null | awk '/interface:/{print $2}'")

        let s1 = NSMenuItem(title: on ? "✅  Прокси включён" : "🔴  Прокси выключен",
                            action: nil, keyEquivalent: "")
        s1.isEnabled = false
        menu.addItem(s1)

        let s2 = NSMenuItem(title: "  \(PROXY_HOST):\(PROXY_PORT)  ·  \(svc) (\(iface))",
                            action: nil, keyEquivalent: "")
        s2.isEnabled = false
        menu.addItem(s2)

        menu.addItem(.separator())

        let toggle = NSMenuItem(
            title: on ? "Выключить прокси" : "Включить прокси",
            action: #selector(doToggle),
            keyEquivalent: "p")
        toggle.keyEquivalentModifierMask = [.command, .shift]
        menu.addItem(toggle)

        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "⚙️  Настройки сети…",
                                action: #selector(openSettings), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Выход",
                                action: #selector(NSApplication.terminate(_:)),
                                keyEquivalent: "q"))

        statusItem.menu = menu
    }

    @objc func doToggle() {
        if isProxyEnabled() { proxyOff() } else { proxyOn() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            self?.updateUI()
        }
    }

    @objc func openSettings() {
        if #available(macOS 13.0, *) {
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Network-Settings.extension")!)
        } else {
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.network")!)
        }
    }
}

// MARK: — Entry point
autoreleasepool {
    // Защита от двойного запуска — убиваем старый экземпляр
    let myPID = ProcessInfo.processInfo.processIdentifier
    let running = NSRunningApplication.runningApplications(
        withBundleIdentifier: "ru.ekspl0it.ProxyToggle")
    for app in running where app.processIdentifier != myPID {
        app.terminate()
    }

    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.run()
}
