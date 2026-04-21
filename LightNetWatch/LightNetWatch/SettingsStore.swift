import Foundation

enum SettingsStore {
    private static let logsPathKey = "logs_path"

    static func logsDirectoryURL() -> URL {
        if let custom = UserDefaults.standard.string(forKey: logsPathKey), !custom.isEmpty {
            return URL(fileURLWithPath: custom, isDirectory: true)
        }
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return documents.appendingPathComponent("LightNetWatch", isDirectory: true)
    }

    static func setLogsPath(_ path: String) {
        UserDefaults.standard.set(path, forKey: logsPathKey)
    }

    // Dashboard path is configured in code for now.
}
