# LightNet Watch (macOS Menu Bar App)

LightNet Watch is a lightweight macOS **menu bar** app that helps you **approximate**:
- your real-world internet “quality” (connectivity + latency trends),
- your **actual data consumption** (up/down over time),
- and (best-effort) which **apps** are likely responsible for most traffic.

It is optimized for local, private usage: **no cloud**, **CSV logs**, simple toggles, and incremental feature growth.

## What You Want (Feature Summary + Complexity 1–10)

1. Menu bar app with icon + Start/Stop monitoring toggle (2/10)
2. Total data usage logging (up/down) over time, per interface (3/10)
3. Internet status (online/offline, interface, “expensive”) via system APIs (3/10)
4. Latency trend (“ping-like”) every 15/30/60 minutes (4/10)
5. “Today so far” mini summary in the menu (3/10)
6. CSV rotation + export (zip) (4/10)
7. Outlier marking (spikes) to later exclude from reports (4/10)
8. “Per-app traffic” (best-effort approximation) (6/10)
9. “Per-domain/service” traffic (optional, later) (8/10)
10. Dashboard to visualize CSVs (separate project later) (5/10)

Notes:
- Items 1–7 are straightforward and can stay very low-resource.
- Item 8 is the first “messy macOS reality” feature; we can still do it pragmatically.
- Item 9 typically needs deeper packet/DNS capture and is much more complex.

## Approach (What We’ll Build First)

We’ll build in Swift (SwiftUI) because you’re on macOS 15.x, local-only, and want a robust always-on menu bar experience.

**Phase MVP (high signal, low risk):**
- Menu bar UI + monitoring toggle
- Sample network byte counters per interface and write **deltas** to CSV
- Track connectivity state + “ping-like” latency trend via a lightweight probe

**Phase Next (insight features):**
- “Today so far” aggregation
- Outlier detection flags
- Export logs

**Phase Approx Per-App:**
- Best-effort per-app attribution via sampling system-reported per-process network activity
- This will be “good enough for decisions” but not “forensics-grade”

## Precision, Resource, And Consequences (What To Expect)

### Total Data (Up/Down)
- Expected precision: high for interface totals (it’s based on OS counters).
- Consequence: shows what *your Mac* used, not what your router/household used.

### “Ping” / Latency
- We’ll implement a “ping-like” latency check using a lightweight network probe.
- Expected precision: good for trend detection, not a true ICMP ping.
- Consequence: values can differ from a classic `ping` tool, but still useful to spot degradation and jitter patterns over time.

### Per-App Usage (Approx)
- Expected precision: medium.
- Consequence: browsers, “web apps”, Electron wrappers, and helper processes can blur together.
  - Example: Google Meet in Chrome vs “Teams (Electron)” may not be perfectly separable.
  - The goal is still met: identify “where most traffic goes” in typical weeks.

### Resource Usage
- Sampling approach should be low CPU most of the time.
- Highest overhead will come from per-app attribution sampling; we will keep it optional and low-frequency.

## How You’ll Use The App

1. Launch LightNet Watch.
2. Click the menu bar icon.
3. Toggle `Monitoring` to `On`.
4. Leave it running during your work day(s).
5. Use `Open Logs` or `Export Logs` (later) to inspect CSVs or feed them into the dashboard.

## Data Location And Format

We will store logs in:
- `~/Library/Application Support/LightNetWatch/`

CSV files will be append-only and rotated (daily and/or size-based). Initial schema (will evolve):
- `timestamp_iso`
- `interface`
- `bytes_down_delta`
- `bytes_up_delta`
- `latency_ms` (optional / periodic)
- `status` (online/offline)
- `is_outlier` (0/1)
- `top_apps` (optional later: summarized string for the interval)

## Open And Edit In Xcode (macOS 15.x)

Once the Swift project exists in this repo:

1. Open `LightNetWatch.xcodeproj` (or `LightNetWatch.xcworkspace`) in Xcode.
2. In the left sidebar, select the top project node, then select the `LightNetWatch` target.
3. Set signing:
   - Click `Signing & Capabilities`.
   - Choose your `Team` (your Apple ID).
4. Run:
   - Choose `My Mac` as the run destination (top toolbar).
   - Press `Cmd+R`.
5. Debug menu bar apps:
   - The app runs without a Dock icon; use the menu bar icon to open the UI.
   - Use Xcode’s console to see logs (bottom debug area).

Where to edit what:
- Menu bar UI: `LightNetWatchApp.swift` and related SwiftUI views
- Sampling engine: `NetworkSampler.swift`
- CSV logging: `CSVLogger.swift`
- Settings: `Settings.swift` / `UserDefaults` wrapper

## Dashboard: Separate Project Or Same Repo?

Recommendation: **same repo, separate folder/project later**.
- Keep the macOS app tiny and stable.
- Add `dashboard/` later (Python, or a lightweight web viewer) that reads the CSV folder.
- This keeps build/signing/distribution for the app clean, while still keeping everything in one place for you.

## Current Status / Limitations (Right Now)

At the moment, this repository contains only the briefing documents. There is no Xcode project yet, no app binary, and no logging implementation.

Next step when you say “start”: create the SwiftUI menu bar app skeleton and implement Phase 1 from `BACKLOG.md`.

