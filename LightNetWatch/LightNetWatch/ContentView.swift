//
//  ContentView.swift
//  LightNetWatch
//
//  Created by Paul Wiezorrek on 01.03.26.
//

import AppKit
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var monitor: MonitorController

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle("Monitoring", isOn: $monitor.isMonitoring)
                .toggleStyle(.switch)

            Text(monitor.statusLine)
                .font(.caption)
                .foregroundStyle(.secondary)

            Text("Interface: \(monitor.interfaceName)")
                .font(.caption2)
                .foregroundStyle(.secondary)

            Text("Status: \(monitor.pathStatus)\(monitor.isExpensive ? " (expensive)" : "")")
                .font(.caption2)
                .foregroundStyle(.secondary)

            if let latency = monitor.lastLatencyMs {
                Text("Latency: \(latency) ms")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else {
                Text("Latency: —")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Text("Today: \(formatBytes(monitor.todayDownBytes)) ↓  \(formatBytes(monitor.todayUpBytes)) ↑")
                .font(.caption2)
                .foregroundStyle(.secondary)

            if monitor.lastOutlier {
                Text("Outlier: YES (last interval)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else {
                Text("Outlier: no")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Text(monitor.topAppsSummary)
                .font(.caption2)
                .foregroundStyle(.secondary)

            Text(monitor.appSamplingStatus)
                .font(.caption2)
                .foregroundStyle(.secondary)

            if let lastTick = monitor.lastTick {
                Text("Last tick: \(monitor.timeFormatter.string(from: lastTick))")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            } else {
                Text("Last tick: —")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Text("Logs: \(monitor.logsPath)")
                .font(.caption2)
                .foregroundStyle(.secondary)

            Divider()

            Text("Settings")
                .font(.caption2)
                .foregroundStyle(.secondary)

            HStack(spacing: 6) {
                TextField("Logs path", text: $monitor.logsPath)
                    .textFieldStyle(.roundedBorder)
                    .font(.caption2)
                    .onSubmit {
                        monitor.updateLogsPath(monitor.logsPath)
                    }
                Button("Browse") {
                    if let url = pickFolder(startingAt: monitor.logsPath) {
                        monitor.logsPath = url.path
                        monitor.updateLogsPath(url.path)
                    }
                }
            }

            Divider()

            HStack(spacing: 8) {
                Button("Open Dashboard") {
                    monitor.startDashboard()
                }
                .disabled(monitor.dashboardRunning)

                Button("Stop Dashboard") {
                    monitor.stopDashboard()
                }
                .disabled(!monitor.dashboardRunning)
            }

            Text(monitor.dashboardStatus)
                .font(.caption2)
                .foregroundStyle(.secondary)

            Button("Open Dashboard in Browser") {
                monitor.openDashboardInBrowser()
            }

            Button("Open Logs Folder") {
                monitor.openLogsFolder()
            }

            Button("Export Logs (zip)") {
                monitor.exportLogsZip()
            }

            Button("Quit LightNet Watch") {
                NSApp.terminate(nil)
            }
        }
        .padding(12)
        .frame(width: 260)
        .onChange(of: monitor.isMonitoring) { _, newValue in
            monitor.setMonitoring(newValue)
        }
        .onAppear {
            monitor.syncStatus()
        }
    }

    private func formatBytes(_ bytes: Int64) -> String {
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

    private func pickFolder(startingAt path: String) -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Choose"
        if !path.isEmpty {
            panel.directoryURL = URL(fileURLWithPath: path)
        }
        let response = panel.runModal()
        if response == .OK {
            return panel.url
        }
        return nil
    }
}

#Preview {
    ContentView()
        .environmentObject(MonitorController())
}
