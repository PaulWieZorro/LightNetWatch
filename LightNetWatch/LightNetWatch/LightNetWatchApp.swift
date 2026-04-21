//
//  LightNetWatchApp.swift
//  LightNetWatch
//
//  Created by Paul Wiezorrek on 01.03.26.
//

import AppKit
import SwiftUI

@main
struct LightNetWatchApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var monitor = MonitorController()

    var body: some Scene {
        MenuBarExtra("LightNet Watch", systemImage: "bolt.horizontal.icloud") {
            ContentView()
                .environmentObject(monitor)
        }
        .menuBarExtraStyle(.window)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Hide Dock icon for a menu bar-only app.
        NSApp.setActivationPolicy(.accessory)
    }
}
