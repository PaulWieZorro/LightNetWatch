# Build and Run (Standalone .app)

This app runs as a menu bar app. If you run it from Xcode, it stops when Xcode stops.
Use these steps to create a standalone `.app` you can double‑click.

## Build a standalone app

1. Open `LightNetWatch.xcodeproj` in Xcode.
2. Select the `LightNetWatch` scheme and `My Mac` as the destination.
3. `Product → Archive`.
4. In Organizer, click `Distribute App`.
5. Choose `Copy App`.
6. Save the `.app` anywhere (recommended: `/Applications` or `~/Applications`).

## Run

Double‑click the `.app`. It will appear in the menu bar and run in the background.

## Quit

Use the menu bar menu: `Quit LightNet Watch`.

## Notes

- If App Sandbox is enabled, the dashboard may fail to start.
- Logs default to `~/Documents/LightNetWatch/` unless you set a custom path in the app.

