import Foundation

final class CSVLogger {
    private let fileManager = FileManager.default
    private let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone.current
        formatter.dateFormat = "yyyyMMdd"
        return formatter
    }()
    private let isoFormatter = ISO8601DateFormatter()
    private let localFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone.current
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return formatter
    }()

    private var lastFileURL: URL?

    init() {
        isoFormatter.timeZone = TimeZone.current
        _ = ensureLogsDirectory()
    }

    func appendRow(
        timestamp: Date,
        interfaceName: String,
        bytesDownDelta: Int64,
        bytesUpDelta: Int64,
        intervalSeconds: Int,
        pathStatus: String,
        latencyMs: Int?,
        isOutlier: Bool,
        topApps: String
    ) {
        guard let logsURL = ensureLogsDirectory() else { return }

        let dateStamp = dateFormatter.string(from: timestamp)
        let fileURL = logsURL.appendingPathComponent("lightnet_\(dateStamp).csv")

        if lastFileURL != fileURL {
            lastFileURL = fileURL
        }

        let header = "timestamp_iso,timestamp_local,interface,bytes_down_delta,bytes_up_delta,interval_seconds,path_status,latency_ms,is_outlier,top_apps\n"
        let latencyValue = latencyMs.map(String.init) ?? ""
        let topAppsValue = topApps.replacingOccurrences(of: ",", with: ";")
        let outlierValue = isOutlier ? "1" : "0"
        let row = "\(isoFormatter.string(from: timestamp)),\(localFormatter.string(from: timestamp)),\(interfaceName),\(bytesDownDelta),\(bytesUpDelta),\(intervalSeconds),\(pathStatus),\(latencyValue),\(outlierValue),\(topAppsValue)\n"

        if !fileManager.fileExists(atPath: fileURL.path) {
            write(text: header + row, to: fileURL)
        } else {
            append(text: row, to: fileURL)
        }
    }

    private func ensureLogsDirectory() -> URL? {
        let logsURL = SettingsStore.logsDirectoryURL()
        if !fileManager.fileExists(atPath: logsURL.path) {
            do {
                try fileManager.createDirectory(at: logsURL, withIntermediateDirectories: true)
            } catch {
                NSLog("LightNetWatch: failed to create logs directory: \(error)")
                return nil
            }
        }
        NSLog("LightNetWatch: logs directory = \(logsURL.path)")
        return logsURL
    }

    func ensureDirectory() -> URL? {
        return ensureLogsDirectory()
    }

    func exportZipURL() -> URL? {
        guard let logsURL = ensureLogsDirectory() else { return nil }
        let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        return logsURL.appendingPathComponent("lightnet_export_\(stamp).zip")
    }

    func listCsvFiles() -> [URL] {
        guard let logsURL = ensureLogsDirectory() else { return [] }
        let urls = (try? fileManager.contentsOfDirectory(at: logsURL, includingPropertiesForKeys: nil)) ?? []
        return urls.filter { $0.pathExtension.lowercased() == "csv" }
    }

    func todayLogURL() -> URL? {
        guard let logsURL = ensureLogsDirectory() else { return nil }
        let dateStamp = dateFormatter.string(from: Date())
        return logsURL.appendingPathComponent("lightnet_\(dateStamp).csv")
    }

    func loadTodayTotals() -> (down: Int64, up: Int64) {
        guard let url = todayLogURL(),
              let data = try? String(contentsOf: url, encoding: .utf8) else {
            return (0, 0)
        }

        var totalDown: Int64 = 0
        var totalUp: Int64 = 0
        let lines = data.split(separator: "\n")
        for (idx, line) in lines.enumerated() {
            if idx == 0 { continue } // header
            let parts = line.split(separator: ",", omittingEmptySubsequences: false)
            if parts.count < 5 { continue }
            if let down = Int64(parts[2]), let up = Int64(parts[3]) {
                totalDown += down
                totalUp += up
            }
        }
        return (totalDown, totalUp)
    }

    func appendAppRows(
        timestamp: Date,
        rows: [(app: String, bytesIn: Int64, bytesOut: Int64, deltaIn: Int64, deltaOut: Int64)]
    ) {
        guard let logsURL = ensureLogsDirectory() else { return }

        let dateStamp = dateFormatter.string(from: timestamp)
        let fileURL = logsURL.appendingPathComponent("lightnet_apps_\(dateStamp).csv")

        let header = "timestamp_iso,timestamp_local,app,bytes_in,bytes_out,delta_in,delta_out\n"
        let iso = isoFormatter.string(from: timestamp)
        let local = localFormatter.string(from: timestamp)

        var rowsText = ""
        for row in rows {
            let appName = row.app.replacingOccurrences(of: ",", with: ";")
            rowsText += "\(iso),\(local),\(appName),\(row.bytesIn),\(row.bytesOut),\(row.deltaIn),\(row.deltaOut)\n"
        }

        if !fileManager.fileExists(atPath: fileURL.path) {
            write(text: header + rowsText, to: fileURL)
        } else {
            append(text: rowsText, to: fileURL)
        }
    }

    private func write(text: String, to url: URL) {
        do {
            try text.write(to: url, atomically: true, encoding: .utf8)
        } catch {
            NSLog("LightNetWatch: failed to write CSV header: \(error)")
        }
    }

    private func append(text: String, to url: URL) {
        guard let handle = try? FileHandle(forWritingTo: url) else {
            write(text: text, to: url)
            return
        }
        defer { try? handle.close() }

        do {
            try handle.seekToEnd()
            if let data = text.data(using: .utf8) {
                try handle.write(contentsOf: data)
            }
        } catch {
            NSLog("LightNetWatch: failed to append CSV row: \(error)")
        }
    }
}
