import AppKit

/// Runs the Shortcut that the user selected for a double-tap on the band.
enum DoubleTapAction {
    static let defaultsKey = "doubleTapShortcut"

    static func run() {
        guard let name = UserDefaults.standard.string(forKey: defaultsKey), !name.isEmpty else { return }
        var url = URLComponents(string: "shortcuts://run-shortcut")!
        url.queryItems = [URLQueryItem(name: "name", value: name)]
        if let url = url.url { NSWorkspace.shared.open(url) }
    }

    /// The names of the user's Shortcuts, from the `shortcuts` command.
    nonisolated static func shortcutNames() async -> [String] {
        await Task.detached {
            let process = Process()
            let output = Pipe()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
            process.arguments = ["list"]
            process.standardOutput = output
            guard (try? process.run()) != nil else { return [] }
            let data = output.fileHandleForReading.readDataToEndOfFile()
            return String(decoding: data, as: UTF8.self).split(separator: "\n").map(String.init).sorted()
        }.value
    }
}
