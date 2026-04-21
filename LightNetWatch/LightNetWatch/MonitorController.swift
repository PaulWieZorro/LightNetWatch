import Combine
import Foundation
import Network
import AppKit

final class MonitorController: ObservableObject {
    @Published var isMonitoring: Bool = false
    @Published var statusLine: String = "Monitoring: OFF"
    @Published var interfaceName: String = "—"
    @Published var downPerSecond: Double = 0
    @Published var upPerSecond: Double = 0
    @Published var lastDownDeltaBytes: Int64 = 0
    @Published var lastUpDeltaBytes: Int64 = 0
    @Published var lastTick: Date? = nil
    @Published var pathStatus: String = "unknown"
    @Published var isExpensive: Bool = false
    @Published var lastLatencyMs: Int? = nil
    @Published var lastLatencyCheck: Date? = nil
    @Published var todayDownBytes: Int64 = 0
    @Published var todayUpBytes: Int64 = 0
    @Published var lastOutlier: Bool = false
    @Published var topAppsSummary: String = "Apps: —"
    @Published var appSamplingStatus: String = "Apps: idle"
    @Published var logsPath: String = "—"
    @Published var dashboardStatus: String = "Dashboard: stopped"
    @Published var dashboardRunning: Bool = false

    let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateStyle = .none
        formatter.timeStyle = .medium
        return formatter
    }()

    private var timer: DispatchSourceTimer?
    private let queue = DispatchQueue(label: "lightnet.monitor.timer", qos: .background)
    private let intervalSeconds: TimeInterval = 10
    private var lastSnapshot: [String: InterfaceBytes] = [:]
    private let csvLogger = CSVLogger()
    private let pathMonitor = NWPathMonitor()
    private let latencyIntervalSeconds: TimeInterval = 30 * 60
    private let outlierThresholdBytesPerInterval: Int64 = 500 * 1024 * 1024
    private let appSampleIntervalSeconds: TimeInterval = 60
    private var lastAppSampleAt: Date? = nil
    private var lastTopAppsString: String = ""
    private var dashboardProcess: Process? = nil
    // The path to the dashboard project. Ideally this should be configurable via UI or bundled within the app.
    // For now, it defaults to a path relative to where this app expects the dashboard directory to be.
    private let dashboardRootPath = Bundle.main.bundlePath.appending("/Contents/Resources")
    private var lastAppTotals: [String: (inBytes: Int64, outBytes: Int64)] = [:]

    init() {
        pathMonitor.pathUpdateHandler = { [weak self] path in
            DispatchQueue.main.async {
                self?.pathStatus = path.status == .satisfied ? "online" : "offline"
                self?.isExpensive = path.isExpensive
            }
        }
        pathMonitor.start(queue: queue)
        let totals = csvLogger.loadTodayTotals()
        todayDownBytes = totals.down
        todayUpBytes = totals.up
        logsPath = csvLogger.ensureDirectory()?.path ?? "—"
    }

    func setMonitoring(_ on: Bool) {
        if on {
            start()
        } else {
            stop()
        }
    }

    func syncStatus() {
        updateStatusLine()
    }

    private func start() {
        guard timer == nil else { return }
        updateStatusLine()
        _ = csvLogger.ensureDirectory()
        logsPath = csvLogger.ensureDirectory()?.path ?? "—"
        NSLog("LightNetWatch: monitoring started")

        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now(), repeating: intervalSeconds)
        timer.setEventHandler { [weak self] in
            DispatchQueue.main.async {
                self?.tick()
            }
        }
        timer.resume()
        self.timer = timer
    }

    private func stop() {
        timer?.cancel()
        timer = nil
        updateStatusLine()
        NSLog("LightNetWatch: monitoring stopped")
    }

    private func tick() {
        lastTick = Date()
        sampleNetworkBytes()
        updateTodayTotals()
        evaluateOutlier()
        updateStatusLine()
        scheduleLatencyIfNeeded()
        scheduleAppSampleIfNeeded()
        writeCsvRowIfNeeded()
    }

    private func updateStatusLine() {
        if !isMonitoring {
            statusLine = "Monitoring: OFF"
            return
        }

        let downText = formatRate(downPerSecond)
        let upText = formatRate(upPerSecond)
        statusLine = "Monitoring: ON (\(interfaceName))  \(downText) ↓  \(upText) ↑"
    }

    private func sampleNetworkBytes() {
        let snapshot = NetworkStats.readInterfaceBytes()
        guard let primary = NetworkStats.pickPrimaryInterface(from: snapshot) else {
            interfaceName = "—"
            downPerSecond = 0
            upPerSecond = 0
            lastDownDeltaBytes = 0
            lastUpDeltaBytes = 0
            lastSnapshot = snapshot
            return
        }

        interfaceName = primary.name

        if let previous = lastSnapshot[primary.name] {
            let downDelta = max(0, Int64(primary.bytesIn) - Int64(previous.bytesIn))
            let upDelta = max(0, Int64(primary.bytesOut) - Int64(previous.bytesOut))
            downPerSecond = Double(downDelta) / intervalSeconds
            upPerSecond = Double(upDelta) / intervalSeconds
            lastDownDeltaBytes = downDelta
            lastUpDeltaBytes = upDelta
        } else {
            downPerSecond = 0
            upPerSecond = 0
            lastDownDeltaBytes = 0
            lastUpDeltaBytes = 0
        }

        lastSnapshot = snapshot
    }

    private func updateTodayTotals() {
        todayDownBytes += lastDownDeltaBytes
        todayUpBytes += lastUpDeltaBytes
    }

    private func evaluateOutlier() {
        let totalDelta = lastDownDeltaBytes + lastUpDeltaBytes
        lastOutlier = totalDelta >= outlierThresholdBytesPerInterval
    }

    private func formatRate(_ bytesPerSecond: Double) -> String {
        let kb = bytesPerSecond / 1024
        if kb < 1024 {
            return String(format: "%.0f KB/s", kb)
        }
        return String(format: "%.2f MB/s", kb / 1024)
    }

    private func writeCsvRowIfNeeded() {
        guard isMonitoring, interfaceName != "—", lastTick != nil else { return }
        let timestamp = Date()
        csvLogger.appendRow(
            timestamp: timestamp,
            interfaceName: interfaceName,
            bytesDownDelta: lastDownDeltaBytes,
            bytesUpDelta: lastUpDeltaBytes,
            intervalSeconds: Int(intervalSeconds),
            pathStatus: pathStatus,
            latencyMs: lastLatencyMs,
            isOutlier: lastOutlier,
            topApps: lastTopAppsString
        )
    }

    private func scheduleLatencyIfNeeded() {
        guard isMonitoring else { return }
        let now = Date()
        if let last = lastLatencyCheck, now.timeIntervalSince(last) < latencyIntervalSeconds {
            return
        }
        lastLatencyCheck = now
        LatencyProbe.measure(host: "1.1.1.1", port: 443, timeoutSeconds: 3) { [weak self] ms in
            DispatchQueue.main.async {
                self?.lastLatencyMs = ms
            }
        }
    }

    private func scheduleAppSampleIfNeeded() {
        guard isMonitoring else { return }
        let now = Date()
        if let last = lastAppSampleAt, now.timeIntervalSince(last) < appSampleIntervalSeconds {
            return
        }
        lastAppSampleAt = now
        appSamplingStatus = "Apps: sampling…"
        AppUsageSampler.sampleApps(limit: nil) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success(let apps):
                    if apps.isEmpty {
                        self?.topAppsSummary = "Apps: —"
                        self?.lastTopAppsString = ""
                    } else {
                        let snapshot = Date()
                        let deltas = self?.computeAppDeltas(apps) ?? []
                        let topForUI = deltas.sorted { $0.totalDelta > $1.totalDelta }.prefix(3)
                        let summary = topForUI.map { "\($0.name) \(Self.formatBytesStatic($0.totalDelta))" }.joined(separator: ", ")
                        self?.topAppsSummary = summary.isEmpty ? "Apps: —" : "Apps: \(summary)"
                        self?.lastTopAppsString = summary
                        self?.writeAppSamples(snapshot: snapshot, deltas: deltas)
                    }
                    self?.appSamplingStatus = "Apps: ok"
                case .failure(let error):
                    self?.topAppsSummary = "Apps: unavailable"
                    self?.lastTopAppsString = ""
                    if case AppUsageSampler.SamplerError.permissionDenied = error {
                        self?.appSamplingStatus = "Apps: permission denied"
                    } else {
                        self?.appSamplingStatus = "Apps: unavailable"
                    }
                }
            }
        }
    }

    private static func formatBytesStatic(_ bytes: Int64) -> String {
        let kb = Double(bytes) / 1024
        let mb = kb / 1024
        let gb = mb / 1024
        if gb >= 1 {
            return String(format: "%.2f GB", gb)
        }
        if mb >= 1 {
            return String(format: "%.0f MB", mb)
        }
        return String(format: "%.0f KB", kb)
    }

    private func computeAppDeltas(_ apps: [AppUsage]) -> [(name: String, bytesIn: Int64, bytesOut: Int64, deltaIn: Int64, deltaOut: Int64, totalDelta: Int64)] {
        var results: [(name: String, bytesIn: Int64, bytesOut: Int64, deltaIn: Int64, deltaOut: Int64, totalDelta: Int64)] = []

        for app in apps {
            let prev = lastAppTotals[app.name]
            let deltaIn = max(0, app.bytesIn - (prev?.inBytes ?? 0))
            let deltaOut = max(0, app.bytesOut - (prev?.outBytes ?? 0))
            let totalDelta = deltaIn + deltaOut
            results.append((app.name, app.bytesIn, app.bytesOut, deltaIn, deltaOut, totalDelta))
            lastAppTotals[app.name] = (app.bytesIn, app.bytesOut)
        }

        return results
    }

    private func writeAppSamples(snapshot: Date, deltas: [(name: String, bytesIn: Int64, bytesOut: Int64, deltaIn: Int64, deltaOut: Int64, totalDelta: Int64)]) {
        let top = deltas.sorted { $0.totalDelta > $1.totalDelta }.prefix(10)
        let rows = top.map { (app: $0.name, bytesIn: $0.bytesIn, bytesOut: $0.bytesOut, deltaIn: $0.deltaIn, deltaOut: $0.deltaOut) }
        csvLogger.appendAppRows(timestamp: snapshot, rows: rows)
    }

    func openLogsFolder() {
        if let url = csvLogger.ensureDirectory() {
            NSWorkspace.shared.open(url)
        }
    }

    func exportLogsZip() {
        guard let logsURL = csvLogger.ensureDirectory() else { return }
        guard let exportURL = csvLogger.exportZipURL() else { return }
        let csvFiles = csvLogger.listCsvFiles()
        if csvFiles.isEmpty {
            NSLog("LightNetWatch: no CSV files to export")
            return
        }

        do {
            if FileManager.default.fileExists(atPath: exportURL.path) {
                try FileManager.default.removeItem(at: exportURL)
            }

            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/zip")
            process.currentDirectoryURL = logsURL
            process.arguments = ["-r", exportURL.path, "."]
            try process.run()
            process.waitUntilExit()

            if process.terminationStatus == 0 {
                NSWorkspace.shared.activateFileViewerSelecting([exportURL])
            } else {
                NSLog("LightNetWatch: zip export failed with status \(process.terminationStatus)")
            }
        } catch {
            NSLog("LightNetWatch: failed to export zip: \(error)")
        }
    }

    func startDashboard() {
        guard dashboardProcess == nil else { return }

        let workspaceRoot = dashboardRootPath
        let venvPython = "\(workspaceRoot)/.venv/bin/python"
        let venvStreamlit = "\(workspaceRoot)/.venv/bin/streamlit"
        let fallbackStreamlit = "/usr/local/bin/streamlit"

        var executablePath: String? = nil
        var args: [String] = []

        if FileManager.default.fileExists(atPath: venvPython) {
            executablePath = venvPython
            args = ["-m", "streamlit", "run", "dashboard/app.py"]
        } else if FileManager.default.fileExists(atPath: venvStreamlit) {
            executablePath = venvStreamlit
            args = ["run", "dashboard/app.py"]
        } else if FileManager.default.fileExists(atPath: fallbackStreamlit) {
            executablePath = fallbackStreamlit
            args = ["run", "dashboard/app.py"]
        }

        guard let execPath = executablePath else {
            dashboardStatus = "Dashboard: streamlit not found"
            return
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: execPath)
        process.currentDirectoryURL = URL(fileURLWithPath: workspaceRoot)
        process.arguments = args
        process.environment = (ProcessInfo.processInfo.environment).merging([
            "STREAMLIT_SERVER_HEADLESS": "true",
            "STREAMLIT_BROWSER_GATHER_USAGE_STATS": "false",
            "STREAMLIT_SERVER_PORT": "8501",
            "STREAMLIT_SERVER_ADDRESS": "127.0.0.1"
        ]) { _, new in new }

        // Capture Streamlit output for debugging
        let logsDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first?
            .appendingPathComponent("LightNetWatch", isDirectory: true)
        if let logsDir = logsDir {
            try? FileManager.default.createDirectory(at: logsDir, withIntermediateDirectories: true)
            let outURL = logsDir.appendingPathComponent("dashboard_stdout.log")
            let errURL = logsDir.appendingPathComponent("dashboard_stderr.log")
            FileManager.default.createFile(atPath: outURL.path, contents: nil)
            FileManager.default.createFile(atPath: errURL.path, contents: nil)
            if let outHandle = try? FileHandle(forWritingTo: outURL),
               let errHandle = try? FileHandle(forWritingTo: errURL) {
                process.standardOutput = outHandle
                process.standardError = errHandle
            }
        }

        do {
            try process.run()
            dashboardProcess = process
            dashboardRunning = true
            dashboardStatus = "Dashboard: starting"
            waitForDashboardAndOpen()
        } catch {
            dashboardStatus = "Dashboard: failed to start"
        }
    }

    func stopDashboard() {
        guard let process = dashboardProcess else { return }
        process.terminate()
        dashboardProcess = nil
        dashboardRunning = false
        dashboardStatus = "Dashboard: stopped"
    }

    func openDashboardInBrowser() {
        let url = URL(string: "http://127.0.0.1:8501")!
        NSWorkspace.shared.open(url)
    }

    func updateLogsPath(_ path: String) {
        SettingsStore.setLogsPath(path)
        logsPath = csvLogger.ensureDirectory()?.path ?? "—"
    }

    private func waitForDashboardAndOpen() {
        let url = URL(string: "http://127.0.0.1:8501")!
        let maxAttempts = 15
        let interval: TimeInterval = 0.5

        func attempt(_ count: Int) {
            guard dashboardProcess != nil else { return }
            if isPortOpen(host: "127.0.0.1", port: 8501) {
                dashboardStatus = "Dashboard: running"
                NSWorkspace.shared.open(url)
                return
            }
            if count >= maxAttempts {
                dashboardStatus = "Dashboard: not responding"
                return
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + interval) {
                attempt(count + 1)
            }
        }

        attempt(0)
    }

    private func isPortOpen(host: String, port: UInt16) -> Bool {
        let sock = socket(AF_INET, SOCK_STREAM, 0)
        if sock < 0 { return false }
        defer { close(sock) }

        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = in_port_t(port).bigEndian
        inet_pton(AF_INET, host, &addr.sin_addr)

        let result = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                connect(sock, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        return result == 0
    }
}
