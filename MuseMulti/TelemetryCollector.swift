import Foundation
import UIKit

final class TelemetryCollector {
    func collectLocalSnapshot(
        multiProfileSupported: Bool,
        warmWebViewCount: Int,
        cookieProfileCount: Int,
        previous: HomeTelemetry
    ) -> HomeTelemetry {
        var snapshot = previous
        let residentBytes = Self.appResidentBytes()
        snapshot.appHeapUsedMb = max(0, Int(residentBytes / (1024 * 1024)))
        let totalBytes = ProcessInfo.processInfo.physicalMemory
        snapshot.appHeapMaxMb = max(1, Int(totalBytes / (1024 * 1024)))
        snapshot.deviceRamTotalGb = Double(totalBytes) / (1024 * 1024 * 1024)
        let availableBytes = Double(os_proc_available_memory())
        let usedBytes = max(0, Double(totalBytes) - availableBytes)
        snapshot.deviceRamUsedGb = usedBytes / (1024 * 1024 * 1024)
        snapshot.deviceRamPercent = totalBytes > 0 ? Int((usedBytes / Double(totalBytes) * 100).rounded()) : 0
        snapshot.profileStorageBytes = Self.profileStorageBytes()
        snapshot.deviceFreeGb = Self.freeDiskGb()
        snapshot.webViewVersion = "iOS \(UIDevice.current.systemVersion)"
        snapshot.multiProfileSupported = multiProfileSupported
        snapshot.warmWebViewCount = warmWebViewCount
        snapshot.cookieProfileCount = cookieProfileCount
        snapshot.lastUpdatedText = Self.timeNow()
        return snapshot
    }

    func probeMuseEndpoint(_ current: HomeTelemetry) async -> HomeTelemetry {
        let start = Date()
        var online = false
        var statusCode: Int?
        var latencyMs: Int64?
        do {
            let url = URL(string: MuseAccount.museBaseURL)!
            var request = URLRequest(url: url, timeoutInterval: 4.5)
            request.httpMethod = "HEAD"
            request.setValue("MuseMultiContainer/1.0", forHTTPHeaderField: "User-Agent")
            let (_, headResponse) = try await URLSession.shared.data(for: request)
            var code = (headResponse as? HTTPURLResponse)?.statusCode
            if code == 405 || code == 501 {
                var getRequest = URLRequest(url: url, timeoutInterval: 4.5)
                getRequest.httpMethod = "GET"
                getRequest.setValue("MuseMultiContainer/1.0", forHTTPHeaderField: "User-Agent")
                getRequest.setValue("bytes=0-0", forHTTPHeaderField: "Range")
                let (_, getResponse) = try await URLSession.shared.data(for: getRequest)
                code = (getResponse as? HTTPURLResponse)?.statusCode
            }
            if let code = code {
                statusCode = code
                online = (200..<500).contains(code)
                latencyMs = max(1, Int64(Date().timeIntervalSince(start) * 1000))
            }
        } catch {
            online = false
        }
        var updated = current
        updated.museOnline = online
        updated.museLatencyMs = latencyMs
        updated.museHttpStatus = statusCode
        updated.isProbing = false
        updated.lastUpdatedText = Self.timeNow()
        return updated
    }

    private static func appResidentBytes() -> UInt64 {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size) / 4
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return 0 }
        return UInt64(info.resident_size)
    }

    private static func profileStorageBytes() -> Int64 {
        let fileManager = FileManager.default
        guard let library = fileManager.urls(for: .libraryDirectory, in: .userDomainMask).first else { return 0 }
        let candidates: [URL] = [
            library.appendingPathComponent("WebKit"),
            library.appendingPathComponent("Caches"),
            fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first
        ].compactMap { $0 }
        return candidates.reduce(0) { $0 + directorySize($1) }
    }

    private static func directorySize(_ url: URL) -> Int64 {
        guard let enumerator = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey]) else { return 0 }
        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            if let size = try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize {
                total += Int64(size)
            }
        }
        return total
    }

    private static func freeDiskGb() -> Double {
        guard let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first,
              let values = try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
              let free = values.volumeAvailableCapacityForImportantUsage else { return 0 }
        return Double(free) / (1024 * 1024 * 1024)
    }

    private static func timeNow() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter.string(from: Date())
    }
}
