import SwiftUI

struct MenuBarView: View {
    @Bindable var store: ProxyStore

    private let iceBlue = Color(red: 0.22, green: 0.74, blue: 0.97)
    private let deepSky = Color(red: 0.05, green: 0.55, blue: 0.85)
    private let mistSurface = Color(red: 0.94, green: 0.98, blue: 1.0)
    private let inkPrimary = Color(red: 0.07, green: 0.15, blue: 0.25)
    private let inkSecondary = Color(red: 0.33, green: 0.44, blue: 0.55)

    var body: some View {
        VStack(spacing: 12) {
            headerSection
            controlCards
            if store.isCoreRunning {
                modePicker
                trafficBanner
                groupsSection
            } else {
                offlinePlaceholder
            }

            if let message = store.statusMessage {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
                    .background(Color.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
            }

            if store.showLogs {
                logsDrawer
            }

            footerBar
        }
        .padding(14)
        .frame(width: 340)
        .background(
            LinearGradient(
                colors: [mistSurface, Color.white],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .foregroundStyle(inkPrimary)
        .environment(\.colorScheme, .light)
    }

    private var headerSection: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [iceBlue, deepSky],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 30, height: 30)
                Image(systemName: "drop.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text("MizuProxy")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(inkPrimary)
                HStack(spacing: 5) {
                    Circle()
                        .fill(store.isCoreRunning ? Color.green : Color.gray.opacity(0.6))
                        .frame(width: 6, height: 6)
                    Text(store.isCoreRunning ? "核心運行中" : "已停止")
                        .font(.caption2)
                        .foregroundStyle(inkSecondary)
                }
            }

            Spacer()

            Button {
                Task { await store.syncFromRunningCore() }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(inkSecondary)
            }
            .buttonStyle(.borderless)
            .help("重新同步狀態")
        }
    }

    private var controlCards: some View {
        HStack(spacing: 8) {
            ToggleCard(
                title: "代理核心",
                subtitle: store.isCoreRunning ? "Mihomo 運行中" : "點擊啟動",
                icon: "bolt.fill",
                isOn: store.isCoreRunning,
                accent: deepSky
            ) {
                store.toggleCore()
            }

            ToggleCard(
                title: "系統代理",
                subtitle: store.isSystemProxyEnabled ? "已接管 HTTP/SOCKS" : "未接管",
                icon: "network",
                isOn: store.isSystemProxyEnabled,
                accent: iceBlue
            ) {
                store.toggleSystemProxy()
            }
        }
    }

    private var modePicker: some View {
        Picker("代理模式", selection: Binding(
            get: { store.currentMode },
            set: { store.setMode($0) }
        )) {
            ForEach(ProxyMode.allCases) { mode in
                Text(mode.displayName).tag(mode)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
    }

    private var trafficBanner: some View {
        HStack {
            Label(RateFormatter.formatBytesPerSecond(store.traffic.up), systemImage: "arrow.up")
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(deepSky)

            Spacer()

            Label(RateFormatter.formatBytesPerSecond(store.traffic.down), systemImage: "arrow.down")
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(.primary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(iceBlue.opacity(0.10), in: RoundedRectangle(cornerRadius: 10))
    }

    private var groupsSection: some View {
        ScrollView {
            VStack(spacing: 8) {
                if store.groups.isEmpty {
                    Text("尚未讀取到策略組，請確認 config.yaml 配置。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 16)
                } else {
                    ForEach(store.groups) { group in
                        GroupDisclosureCard(
                            group: group,
                            isExpanded: store.expandedGroup == group.name,
                            isTesting: store.isTestingLatency,
                            accent: deepSky,
                            onToggleExpand: {
                                withAnimation(.easeInOut(duration: 0.18)) {
                                    store.expandedGroup = store.expandedGroup == group.name ? nil : group.name
                                }
                            },
                            onSelectNode: { node in
                                store.selectNode(group: group.name, node: node)
                            },
                            onTestDelay: {
                                store.testGroupDelays(groupName: group.name)
                            }
                        )
                    }
                }
            }
        }
        .frame(maxHeight: 260)
    }

    private var offlinePlaceholder: some View {
        VStack(alignment: .leading, spacing: 6) {
            if store.hasMihomoBinary {
                Text("點擊上方「代理核心」啟動 Mihomo，即可在選單列切換節點與查看即時網速。")
                    .font(.caption)
                    .foregroundStyle(inkSecondary)
            } else {
                Text("尚未偵測到 mihomo 核心")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(inkPrimary)
                Text("請在終端機執行 brew install mihomo，安裝後點擊右上角重新整理即可啟動。")
                    .font(.caption2)
                    .foregroundStyle(inkSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Color.white.opacity(0.9), in: RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(iceBlue.opacity(0.25), lineWidth: 1)
        )
    }

    private var logsDrawer: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 2) {
                ForEach(Array(store.logs.enumerated()), id: \.offset) { _, line in
                    Text(line)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(height: 90)
        .padding(8)
        .background(Color.black.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
    }

    private var footerBar: some View {
        HStack(spacing: 12) {
            Button {
                store.openConfigFolder()
            } label: {
                Label("配置目錄", systemImage: "folder")
                    .font(.caption)
                    .foregroundStyle(inkSecondary)
            }
            .buttonStyle(.borderless)

            Button {
                withAnimation(.easeInOut(duration: 0.15)) {
                    store.showLogs.toggle()
                }
            } label: {
                Label("日誌", systemImage: "terminal")
                    .font(.caption)
                    .foregroundStyle(inkSecondary)
            }
            .buttonStyle(.borderless)

            Spacer()

            Button("結束") {
                store.quitApp()
            }
            .font(.caption)
            .buttonStyle(.borderless)
            .foregroundStyle(inkSecondary)
        }
        .padding(.top, 2)
    }
}

private struct ToggleCard: View {
    let title: String
    let subtitle: String
    let icon: String
    let isOn: Bool
    let accent: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(isOn ? .white : accent)
                    .frame(width: 26, height: 26)
                    .background(
                        isOn ? accent : accent.opacity(0.12),
                        in: RoundedRectangle(cornerRadius: 7)
                    )

                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color(red: 0.07, green: 0.15, blue: 0.25))
                    Text(subtitle)
                        .font(.system(size: 10))
                        .foregroundStyle(Color(red: 0.33, green: 0.44, blue: 0.55))
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(9)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(isOn ? accent.opacity(0.55) : Color.black.opacity(0.06), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

private struct GroupDisclosureCard: View {
    let group: ProxyGroup
    let isExpanded: Bool
    let isTesting: Bool
    let accent: Color
    let onToggleExpand: () -> Void
    let onSelectNode: (String) -> Void
    let onTestDelay: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: onToggleExpand) {
                    HStack(spacing: 6) {
                        Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.secondary)
                        Text(group.name)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Color(red: 0.07, green: 0.15, blue: 0.25))
                        Spacer()
                        Text(group.now)
                            .font(.system(size: 11))
                            .foregroundStyle(accent)
                            .lineLimit(1)
                    }
                }
                .buttonStyle(.plain)

                Button(action: onTestDelay) {
                    Image(systemName: "speedometer")
                        .font(.system(size: 11))
                        .foregroundStyle(isTesting ? accent : .secondary)
                }
                .buttonStyle(.borderless)
                .disabled(isTesting)
                .help("測速")
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)

            if isExpanded {
                Divider().opacity(0.5)
                VStack(spacing: 2) {
                    ForEach(group.nodes) { node in
                        let selected = node.name == group.now
                        Button {
                            onSelectNode(node.name)
                        } label: {
                            HStack {
                                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 11))
                                    .foregroundStyle(selected ? accent : .secondary.opacity(0.5))
                                Text(node.name)
                                    .font(.system(size: 11))
                                    .foregroundStyle(Color(red: 0.07, green: 0.15, blue: 0.25))
                                    .lineLimit(1)
                                Spacer()
                                if let delay = node.delay {
                                    Text("\(delay) ms")
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundStyle(delayColor(delay))
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(selected ? accent.opacity(0.08) : Color.clear, in: RoundedRectangle(cornerRadius: 6))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(6)
            }
        }
        .background(Color.white, in: RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color.black.opacity(0.06), lineWidth: 1)
        )
    }

    private func delayColor(_ delay: Int) -> Color {
        if delay < 150 { return .green }
        if delay < 350 { return .orange }
        return .red
    }
}
