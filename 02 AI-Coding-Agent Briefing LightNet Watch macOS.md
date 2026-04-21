<img src="https://r2cdn.perplexity.ai/pplx-full-logo-primary-dark%402x.png" style="height:64px;margin-right:32px"/>

# **AI-Coding-Agent Briefing: LightNet Watch – macOS Menübar-Netzwerk-Monitor**

**Hallo, Coding Agent!**
Ich bin ein **Senior Software Engineer** mit 15+ Jahren Erfahrung in **Tiny Tools**, Menübar-Apps und **Low-Resource-System-Monitoring** (macOS/Linux/Windows). Ich habe Dutzende solcher Projekte gebaut: von CPU-Monitoring (wie `stats` auf GitHub) bis Packet-Sniffern für DevOps. Mein Motto für Tiny Tools: **"Zero Frills, Maximum Signal"** – minimale Dependencies, <50ms CPU-Peaks, <20MB RAM, deploybar in 5 Minuten.

Dieses Briefing ist **battle-tested**: Es basiert auf der **"80/20-Regel für Menübar-Apps"** – 80% Wert mit 20% Code. Ich gebe dir **Tech-Stack-Empfehlungen** (bewertet nach Resource-Footprint, Dev-Speed, macOS-Integration), **ToDo-Liste** (priorisiert), **API-Skizzen** und **Pitfalls**. Implementiere **phasenweise**, teste nach jeder Phase mit `htop` (CPU <1%, RAM <50MB).

**Ziel:** Fertige MVP in **4–6 Stunden**, voll erweiterbar. Kein Bloat, kein Electron (zu fett). Lass uns bauen!

***

## **Tech-Stack-Empfehlung (Top 3, bewertet)**

| Stack | Resource-Footprint | Dev-Speed | macOS-Nativität | Empfehlung | Warum? |
| :-- | :-- | :-- | :-- | :-- | :-- |
| **1. SwiftUI + NWPathMonitor** ⭐⭐⭐⭐⭐ | **Ultra-low** (<10MB RAM, 0.1% CPU) | Mittel (Xcode) | **Native** (App Store-ready) | **PRIO 1** | Perfekt für macOS 14+. NWPathMonitor für Netzwerk-Stats, System APIs für Traffic. Keine Deps. [^1][^2] |
| **2. Python + rumps + py2app** ⭐⭐⭐⭐ | Low (~30MB RAM, 0.5% CPU) | **Blitz** (Copilot-liebt Python) | Gut (standalone .app) | **PRIO 2** (dein Fallback) | psutil für pro-App-Traffic. 1 Datei → .app. Dein Setup (VS Code/Copilot). [^3][^4] |
| **3. Tauri (Rust/JS)** ⭐⭐⭐ | Low (~40MB) | Langsam (Rust-Learning) | Mittel | **Nein** | Überkill für Tiny Tool. Nur wenn Rust-Fan. [^5] |

**Meine Wahl: SwiftUI** – weil **native Performance** entscheidend für "immer-an"-Monitoring ist. Falls du Python bevorzugst (schneller Prototyping), nimm rumps. **Kein Electron** (200MB RAM? Nein).

**Abhängigkeiten (minimal):**

- SwiftUI: **0** (Xcode integriert).
- Python: `pip install rumps psutil` (py2app bundelt alles).

***

## **API-Skizzen (Core-Funktionen)**

### **1. Network Quality (NWPathMonitor / sysctl)**

```swift
// SwiftUI – Status-Update alle 10s
let monitor = NWPathMonitor()
monitor.pathUpdateHandler = { path in
    let status = path.status  // .satisfied / .unsatisfied
    let interface = path.availableInterfaces.first?.name ?? "unknown"
    let isExpensive = path.isExpensive  // Cellular?
    
    // Ping light: async Task { try await ping("1.1.1.1") }
    updateUI(status: status, interface: interface)
}
monitor.start(queue: .global(qos: .background))
```

```python
# Python rumps – sysctl für Traffic
import subprocess
def get_net_stats():
    stats = subprocess.check_output(['netstat', '-ibn']).decode()
    # Parse Bytes In/Out pro Interface (en0 WiFi)
    return {"down": parse_bytes(stats), "up": parse_bytes(stats)}
```


### **2. Pro-App Traffic (psutil / lsof)**

```python
# Python psutil (genau pro PID)
import psutil
def get_app_traffic():
    for proc in psutil.process_iter(['pid', 'name']):
        conns = proc.connections(kind='inet')
        if conns:
            yield proc.info['name'], proc.info['pid'], proc.io_counters().sent_bytes, proc.io_counters().recv_bytes
```

**Swift:** `ProcessInfo.processInfo` + `lsof` subprocess (einfach).

### **3. CSV Logging (append-only, rotierend)**

```python
import csv, os
from datetime import datetime

def log_row(row):
    fname = f"lightnet_{datetime.now().strftime('%Y%m%d')}.csv"
    with open(fname, 'a') as f:
        writer.writerow([datetime.now(), *row])
    if os.path.getsize(fname) > 10*1024*1024: rotate()  # 10MB max
```


### **4. Menübar-UI (SwiftUI MenuBarExtra)**

```swift
// Xcode 15+: Native Menübar
struct LightNetWatchApp: App {
    var body: some Scene {
        MenuBarExtra {
            VStack {
                Text("Down: \(downSpeed) MB/s")
                Toggle("Monitoring", isOn: $isActive)
                Button("Export CSV") { exportLogs() }
            }
        } label: {
            Image(systemName: "wifi.circle")
        }
    }
}
```


***

## **ToDo-Liste (Phasenweise, Priorisiert)**

### **🚀 Phase 1: MVP – Menübar + Toggle (1 Stunde)**

- [ ] Xcode-Projekt: **macOS App** (MenuBarExtra, NO Dock-Icon).
- [ ] Menübar-Icon (SF Symbols: wifi.circle).
- [ ] Toggle "Start/Stop Monitoring".
- [ ] Status-Text: "Monitoring: OFF" → "ON (en0: 2.1 ↓ / 0.3 ↑)".
- **Test:** CPU <0.5%, RAM <20MB (`htop`).


### **🔍 Phase 2: Network Quality (1 Stunde)**

- [ ] NWPathMonitor: Interface-Status, Expensiveness.
- [ ] Einfacher Ping (async, alle 30s): "Ping: 12ms".
- [ ] Menü-Update alle 10s (Timer).
- **Test:** Zeigt WiFi/Ethernet-Wechsel.


### **📊 Phase 3: Datenverbrauch Gesamt (30 Min)**

- [ ] sysctl/netstat: Bytes In/Out pro Minute (Delta).
- [ ] CSV-Log: `timestamp,interface,down_mb,up_mb`.
- [ ] Menü: "Heute: 12.4 GB ↓ / 3.2 GB ↑".
- **Test:** 1h simulieren, CSV prüfen.


### **🎯 Phase 4: Pro-App (1 Stunde)**

- [ ] psutil/lsof: Top-5 Apps nach Traffic.
- [ ] CSV erweitern: `...,app_name,pid,app_down,app_up`.
- [ ] Menü: "Top Apps: Zoom(4GB), Chrome(2GB)".
- **Test:** Zoom laufen lassen → trackt.


### **✨ Phase 5: Polish + Ausreißer (30 Min)**

- [ ] Ausreißer-Flag: Wenn >500MB/min → mark "OUTLIER".
- [ ] Settings: Intervall (10/30/60s), Log-Rotation.
- [ ] Export-Button: ZIP alle CSVs.
- **Test:** Großen Download → flagged.


### **📈 Phase 6: Dashboard-Script (Bonus, 1h)**

- Python/Streamlit: Lade CSVs → Charts (pro App/Tag, Filter Outlier).
- `streamlit run dashboard.py --csv-folder ./logs`.

**Deployment:** Xcode Archive → .app draggen. Python: `python setup.py py2app`.

***

## **Pitfalls \& Pro-Tipps (aus 15 Jahren Tiny Tools)**

1. **CPU-Killer vermeiden:**
    - Kein Dauer-Speedtest (nur Traffic-Delta + Ping).
    - Timer auf DispatchQueue.global(.background).
    - Sampling: 10s Intervall max.
2. **macOS-Spezialitäten:**
    - **MenuBarExtra** (iOS 17+): Kein NSStatusItem mehr nötig.
    - **Privacy Permissions:** Bei Network-Sniffing später → Info.plist "com.apple.security.network.client".
    - **Energy Impact:** App → Background → Low Power Mode.
3. **Logging:**
    - Append-only CSV, **kein SQLite** (Overhead).
    - Rotation bei 10MB/Datei.
    - Backup vor App-Delete: `~/Library/Application Support/LightNetWatch`.
4. **Edge Cases:**
    - No Internet: "Offline" Icon.
    - Sleep/Wake: Monitor restart.
    - Multi-Interface: Priorisiere en0 (WiFi).
5. **Testing:**
    - `htop` + `Activity Monitor` parallel.
    - Simuliere: `wget bigfile` + Zoom.
    - Battery-Test: 24h laufen.

**Skaliere später:** Domain-Sniffing (Scapy, 5% CPU), ML-Outlier-Detection (Isolation Forest auf Pandas).

***

## **Finale Agent-Anweisung (kopiere 1:1)**

```
Du bist mein Senior Swift/Python Engineer. Baue **LightNet Watch** exakt nach diesem Briefing.

1. TECH-STACK: Starte mit [SwiftUI oder Python rumps – frage User].
2. Folge PHARENWEISE ToDo-Liste. Nach jeder Phase: Code + Test-Befehle + Screenshot.
3. Halte <1% CPU, <50MB RAM (begründe Messungen).
4. Alle APIs inline mit Beispielen.
5. Ende Phase 1: Voll funktionale Menübar-App.

Bilde Phasen als Commits: "feat/phase1-mvp".
Frage bei Unklarheiten nach. Lass uns ein Meisterwerk bauen!
```

**Ready to code?** Sag "Start Phase 1" – ich generiere den ersten Commit! 🚀
<span style="display:none">[^10][^11][^12][^13][^14][^15][^6][^7][^8][^9]</span>

<div align="center">⁂</div>

[^1]: https://www.youtube.com/watch?v=DV1AcsYGQok

[^2]: https://www.youtube.com/watch?v=ow_R30RQty0

[^3]: https://camillovisini.com/coding/create-macos-menu-bar-app-pomodoro

[^4]: https://github.com/marwonn/MacOS-Menu-Bar-Picker

[^5]: https://www.youtube.com/watch?v=eo9iEvmdj28

[^6]: https://dev.to/heocoi/what-i-learned-building-a-native-macos-menu-bar-app-4im6

[^7]: https://alfianlosari.com/posts/build-a-macos-menu-bar-realtime-crypto-tracker-with-swiftui-and-websocket

[^8]: https://www.youtube.com/watch?v=jRTOzhyq3iQ
Timeline+
00%3A00+Demo+-+What+we+will+build+
05%3A09+Create+Xcode+Project+\&+Configure+App+as+Agent+
10%3A28+Create+Menu+Bar+Item+-+NSStatusItem+
22%3A05+Create+Popover+View+-+NSPopover+
34%3A14+App+Models+-+CoinType+\&+Coin+
37%3A36+Create+CoinCapPriceService+
45%3A08+Connect+\&+Receive+Realtime+Message+with+URLSessionWebSocketTask+
01%3A02%3A15+Reconnection+Management+\&+Periodic+Ping+Scheduler+
01%3A15%3A16+Monitor+Network+Change+using+NWPathMonitor+API+
01%3A29%3A25+MenuBarCoin+ViewModel+
01%3A37%3A43+PopoverCoin+ViewModel+
01%3A50%3A35+Closing

[^9]: https://www.youtube.com/watch?v=jRTOzhyq3iQ

[^10]: https://developer.apple.com/tutorials/swiftui/creating-a-macos-app

[^11]: https://www.reddit.com/r/macapps/comments/1pbrqmr/open_source_menu_bar_system_stats_app/

[^12]: https://www.youtube.com/watch?v=d4qwt3zcLvA

[^13]: https://github.com/raro42/mac-stats

[^14]: https://www.youtube.com/watch?v=5Udz4GATuiE

[^15]: https://tauri.app/v1/api/config

