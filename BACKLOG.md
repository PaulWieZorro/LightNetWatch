# LightNet Watch Backlog (Living Document)

This is the execution checklist between Product Owner (you) and Engineer (me). We keep it short, measurable, and we tick items only when the Definition of Done is met.

## Principles

- Default to low overhead, simple sampling, and CSV.
- Prefer “useful approximations” over “perfect measurement”.
- Make heavier features optional and low-frequency.

## Phase 0: Repo + Project Skeleton

- [x] Create Xcode project (SwiftUI macOS menu bar app)
- [x] No Dock icon, menu bar only
- [x] Basic app logging to Xcode console

Definition of Done:
- [ ] App launches and shows a menu bar icon
- [ ] App quits cleanly

## Phase 1: Monitoring Toggle + Basic UI

- [x] Menu shows `Monitoring: Off/On`
- [x] Toggle turns sampling loop on/off
- [x] UI shows current interface name (best effort)

Definition of Done:
- [ ] When `Off`, no sampling timers run
- [ ] When `On`, sampling ticks at configured interval

## Phase 2: Total Data Usage (Interface Totals)

- [x] Read per-interface byte counters
- [x] Compute deltas per interval (up/down)
- [x] Show “current interval” deltas in the menu

Definition of Done:
- [ ] Deltas increase during downloads/uploads
- [ ] Switching networks doesn’t crash the app

## Phase 3: CSV Logging + Rotation

- [x] Write append-only CSV rows per interval
- [x] Store under `~/Library/Application Support/LightNetWatch/`
- [x] Rotate by day (initial) and optionally by size (later)

Definition of Done:
- [ ] CSV is readable in Numbers/Excel
- [ ] App can run 1+ hour without log corruption

## Phase 4: Internet “Quality” Signals (Trends)

- [x] Connectivity status (online/offline)
- [x] Periodic latency probe every 15/30/60 minutes (configurable)
- [x] Log latency to CSV

Definition of Done:
- [ ] Going offline is recorded and visible in the menu
- [ ] Latency values appear at the configured cadence

## Phase 5: Today Summary + Outliers

- [x] “Today so far” totals in the menu (down/up)
- [x] Outlier flagging based on interval delta threshold
- [x] Log `is_outlier` to CSV

Definition of Done:
- [ ] Totals match rough expectations after known downloads/uploads
- [ ] Outliers are consistently flagged during big transfers

## Phase 6: Export / Open Logs

- [x] Menu item: `Open Logs Folder`
- [ ] Menu item: `Export Logs (zip)` (optional)

Definition of Done:
- [ ] Finder opens at the correct directory
- [ ] Export produces a zip with expected CSVs

## Phase 7: Per-App Usage (Best-Effort Approx)

- [x] Add optional per-app attribution sampler (low frequency)
- [x] Show Top-N apps today (approx) in menu
- [x] Log a compact representation to CSV (avoid huge rows)

Definition of Done:
- [ ] During a Zoom call, Zoom appears among top apps
- [ ] During a big browser download, browser appears among top apps
- [ ] Feature can be disabled

Known limitations (accepted):
- [ ] Browser tabs and embedded web apps are not separable
- [ ] Electron apps may attribute traffic across helper processes

## Phase 8: Dashboard (Later)

- [ ] Create `dashboard/` folder or separate project in repo
- [ ] Read CSVs and show:
- [ ] daily totals
- [ ] top apps by day
- [ ] latency trend
- [ ] outlier filter toggle
- [ ] Menu bar button: `Open Dashboard` (starts Streamlit)
- [ ] Menu bar button: `Stop Dashboard` (stops Streamlit)

Definition of Done:
- [ ] One command starts dashboard and points to log folder
- [ ] Charts match CSV content
