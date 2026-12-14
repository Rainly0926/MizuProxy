import Foundation

enum RateFormatter {
    static func formatBytesPerSecond(_ bytes: Int64) -> String {
        if bytes < 1024 {
            return "\(bytes) B/s"
        }
        let kb = Double(bytes) / 1024.0
        if kb < 1024 {
            return String(format: "%.0f KB/s", kb)
        }
        let mb = kb / 1024.0
        return String(format: "%.1f MB/s", mb)
    }
}
