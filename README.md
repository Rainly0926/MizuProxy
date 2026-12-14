# MizuProxy

A lightweight macOS menu bar proxy controller for [Mihomo (Clash.Meta)](https://github.com/MetaCubeX/mihomo), built with SwiftUI `MenuBarExtra`.

## Features

- **Menu Bar Native**: Pure `LSUIElement` macOS menu bar app with live upload/download speed display.
- **Mihomo Process Management**: Automatically locates the `mihomo` binary, initializes `~/.config/mizuproxy/config.yaml`, and manages the core lifecycle and logs.
- **System Proxy Control**: One-click HTTP / HTTPS / SOCKS system proxy toggling via `networksetup`.
- **Policy Groups & Delay Testing**: Switch proxy modes (`Rule` / `Global` / `Direct`), select nodes per group, and run concurrent latency checks via Mihomo REST API.

## Requirements

- macOS 14.0+ (Apple Silicon / Intel)
- Swift 6.0+ / Xcode Command Line Tools
- `mihomo` core:
  ```bash
  brew install mihomo
  ```

## Build & Run

```bash
# Build debug binary
swift build

# Package release MizuProxy.app
./scripts/bundle_app.sh
open build/MizuProxy.app
```

## Project Structure

```text
MizuProxy/
├── Sources/MizuProxy/
│   ├── App/        # MenuBarExtra entry point
│   ├── Core/       # Process manager, system proxy, central store
│   ├── Models/     # Mihomo API & proxy data models
│   ├── Network/    # REST API & traffic stream client
│   └── Views/      # Ice-blue SwiftUI menu bar UI
├── scripts/
│   └── bundle_app.sh
└── Package.swift
```
