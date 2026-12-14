import SwiftUI

struct MenuBarLabel: View {
    let store: ProxyStore

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: store.isCoreRunning ? "drop.fill" : "drop")
                .symbolRenderingMode(.hierarchical)
            if store.isCoreRunning {
                Text(RateFormatter.formatBytesPerSecond(store.traffic.down))
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
            }
        }
    }
}
