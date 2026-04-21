import Foundation

struct AppUsage {
    let name: String
    let bytesIn: Int64
    let bytesOut: Int64

    var totalBytes: Int64 { bytesIn + bytesOut }
}

enum AppUsageSampler {
    static func sampleApps(limit: Int? = nil, completion: @escaping (Result<[AppUsage], Error>) -> Void) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/nettop")
        process.arguments = ["-P", "-x", "-c", "-L", "1"]

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe

        do {
            try process.run()
        } catch {
            completion(.failure(error))
            return
        }

        process.terminationHandler = { _ in
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            let text = String(data: data, encoding: .utf8) ?? ""
            writeDebugOutput(text)
            if text.contains("NStatManagerCreate failed") {
                completion(.failure(SamplerError.permissionDenied))
                return
            }
            guard let apps = parseNettopCSV(text: text) else {
                completion(.failure(SamplerError.parseFailed))
                return
            }
            let sorted = apps.sorted { $0.totalBytes > $1.totalBytes }
            if let limit = limit {
                completion(.success(Array(sorted.prefix(limit))))
            } else {
                completion(.success(sorted))
            }
        }
    }

    private static func parseNettopCSV(text: String) -> [AppUsage]? {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: true)
        guard lines.count >= 2 else { return nil }

        var headerIndex: Int? = nil
        for (idx, line) in lines.enumerated() {
            let lower = line.lowercased()
            if (lower.contains("bytes_in") || lower.contains("bytes_out")) && lower.contains("time") {
                headerIndex = idx
                break
            }
        }
        if headerIndex == nil {
            for (idx, line) in lines.enumerated() {
                let lower = line.lowercased()
                if lower.contains("process") && (lower.contains("bytes") || lower.contains("in") || lower.contains("out")) {
                    headerIndex = idx
                    break
                }
            }
        }
        guard let hIndex = headerIndex else { return nil }

        let header = parseCSVLine(String(lines[hIndex]))
        guard !header.isEmpty else { return nil }

        let lower = header.map { $0.lowercased() }

        var processIndex = indexOfColumn(lower, candidates: ["process", "command", "proc"])
        if processIndex == nil {
            // nettop sometimes leaves the process column blank in the header, with "time" as first column.
            if let timeIdx = indexOfColumn(lower, candidates: ["time"]), timeIdx == 0 {
                processIndex = 1
            }
        }
        guard let procIndex = processIndex else { return nil }

        let inIndex = indexOfColumn(lower, candidates: ["bytes_in", "rx_bytes", "inbytes", "ibytes", "rx"])
        let outIndex = indexOfColumn(lower, candidates: ["bytes_out", "tx_bytes", "outbytes", "obytes", "tx"])

        guard let inCol = inIndex, let outCol = outIndex else {
            return nil
        }

        var results: [String: AppUsage] = [:]

        for i in (hIndex + 1)..<lines.count {
            let row = parseCSVLine(String(lines[i]))
            if row.count <= max(procIndex, max(inCol, outCol)) { continue }
            let rawName = row[procIndex].isEmpty ? "unknown" : row[procIndex]
            let name = normalizeProcessName(rawName)
            let bytesIn = parseInt64(row[inCol]) ?? 0
            let bytesOut = parseInt64(row[outCol]) ?? 0

            if let existing = results[name] {
                let merged = AppUsage(name: name, bytesIn: existing.bytesIn + bytesIn, bytesOut: existing.bytesOut + bytesOut)
                results[name] = merged
            } else {
                results[name] = AppUsage(name: name, bytesIn: bytesIn, bytesOut: bytesOut)
            }
        }

        return Array(results.values)
    }

    private static func indexOfColumn(_ lower: [String], candidates: [String]) -> Int? {
        for candidate in candidates {
            if let idx = lower.firstIndex(where: { $0.contains(candidate) }) {
                return idx
            }
        }
        return nil
    }

    private static func parseInt64(_ value: String) -> Int64? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return Int64(trimmed)
    }

    private static func parseCSVLine(_ line: String) -> [String] {
        var result: [String] = []
        var current = ""
        var inQuotes = false

        for char in line {
            if char == "\"" {
                inQuotes.toggle()
                continue
            }
            if char == "," && !inQuotes {
                result.append(current)
                current = ""
            } else {
                current.append(char)
            }
        }
        result.append(current)
        return result
    }

    private static func normalizeProcessName(_ name: String) -> String {
        var trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let lastDot = trimmed.lastIndex(of: ".") {
            let suffix = trimmed[trimmed.index(after: lastDot)...]
            if suffix.allSatisfy({ $0.isNumber }) {
                trimmed = String(trimmed[..<lastDot])
            }
        }
        return groupProcessName(trimmed)
    }

    private static func groupProcessName(_ name: String) -> String {
        let lower = name.lowercased()

        // Browser helpers and variants → base browser name
        if lower.contains("chrome") {
            return "Google Chrome"
        }
        if lower.contains("opera") {
            return "Opera"
        }
        if lower.contains("brave") {
            return "Brave"
        }
        if lower.contains("safari") {
            return "Safari"
        }
        if lower.contains("edge") {
            return "Microsoft Edge"
        }
        if lower.contains("firefox") {
            return "Firefox"
        }

        return name
    }

    private static func writeDebugOutput(_ text: String) {
        guard let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            return
        }
        let logsURL = documents.appendingPathComponent("LightNetWatch", isDirectory: true)
        let filename = "nettop_debug.txt"
        let fileURL = logsURL.appendingPathComponent(filename)
        let header = "----- nettop sample \(ISO8601DateFormatter().string(from: Date())) -----\n"
        let content = header + text + "\n"
        if let data = content.data(using: .utf8) {
            if FileManager.default.fileExists(atPath: fileURL.path) {
                if let handle = try? FileHandle(forWritingTo: fileURL) {
                    try? handle.seekToEnd()
                    try? handle.write(contentsOf: data)
                    try? handle.close()
                }
            } else {
                try? FileManager.default.createDirectory(at: logsURL, withIntermediateDirectories: true)
                try? data.write(to: fileURL)
            }
        }
    }

    enum SamplerError: Error {
        case parseFailed
        case permissionDenied
    }
}
