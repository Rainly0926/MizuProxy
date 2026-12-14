# MizuProxy

A lightweight menu bar / system tray proxy controller for [Mihomo (Clash.Meta)](https://github.com/MetaCubeX/mihomo), supporting **macOS (native SwiftUI)**, **Windows**, and **Linux**.

## Features

- **Native Tray / Menu Bar**: macOS `MenuBarExtra` (`LSUIElement`) + Windows/Linux Electron system tray popover.
- **Mihomo Process Management**: Locates `mihomo` / `mihomo.exe`, initializes `~/.config/mizuproxy/config.yaml`, and manages core lifecycle & logs.
- **Cross-OS System Proxy**:
  - **macOS**: `networksetup`
  - **Windows**: `HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings` registry
  - **Linux**: `gsettings` (`org.gnome.system.proxy`)
- **Policy Groups & Delay Testing**: Switch modes (`Rule` / `Global` / `Direct`), select nodes, test latency, and stream `/traffic`.

## Build & Run

### macOS (Native SwiftUI)

```bash
./scripts/bundle_app.sh
open build/MizuProxy.app
```

### Windows / Linux (`desktop/`)

```bash
cd desktop
npm install
npm start

# Build distributables
npm run build:win    # Windows portable .exe
npm run build:linux  # Linux .AppImage
```

## Project Structure

```text
MizuProxy/
├── Sources/MizuProxy/        # Native macOS SwiftUI MenuBarExtra app
├── desktop/                  # Cross-platform Windows / Linux / macOS Electron tray app
├── scripts/bundle_app.sh     # macOS .app bundler
├── .github/workflows/        # Multi-OS CI release pipeline (macOS / Windows / Linux)
└── Package.swift
```
