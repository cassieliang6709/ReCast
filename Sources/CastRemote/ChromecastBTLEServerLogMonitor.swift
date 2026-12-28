import Darwin
import Foundation

/// Parses `com.apple.bluetooth` NDJSON log lines emitted by `bluetoothd` and
/// `BTLEServer` so shortened BLE HID reports (for example Chromecast Remote
/// FW 26.7 sending 1-byte Report ID #1 packets that macOS drops before IOHID)
/// can be recovered with strict peripheral UUID attribution.
enum BTLEServerLogParser {
    struct Report: Equatable {
        let reportID: UInt32
        let payload: Data
    }

    enum ParsedLine: Equatable {
        case indication(peripheral: UUID, timestamp: TimeInterval)
        case report(Report, timestamp: TimeInterval)
        case redactedReport(reportID: UInt32, timestamp: TimeInterval)
    }

    static let predicate =
        "subsystem == \"com.apple.bluetooth\" AND (" +
        "(process == \"BTLEServer\" AND eventMessage BEGINSWITH \"Updated input report for ID #\") OR " +
        "(process == \"bluetoothd\" AND " +
        "(eventMessage BEGINSWITH \"Dispatching GATT indication for device\" OR " +
        "eventMessage BEGINSWITH \"Dispatching GATT notification for device\") " +
        "AND eventMessage CONTAINS \"BTLEServer\"))"

    private static func makeRegex(_ pattern: String) -> NSRegularExpression? {
        try? NSRegularExpression(pattern: pattern)
    }

    private static let indicationPattern = makeRegex(
        #"^Dispatching GATT (?:indication|notification) for device "([0-9A-Fa-f-]{36})" to session "#
    )
    private static let reportPattern = makeRegex(
        #"^Updated input report for ID #(\d+): \{length = (\d+), bytes = 0x([0-9a-fA-F]+)\}$"#
    )
    private static let redactedPattern = makeRegex(
        #"^Updated input report for ID #(\d+): <private>$"#
    )

    private static let formatterLock = NSLock()
    private static let timestampFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss.SSSSSSZ"
        return formatter
    }()

    static func parseTimestamp(_ text: String) -> TimeInterval? {
        formatterLock.lock()
        defer { formatterLock.unlock() }
        return timestampFormatter.date(from: text)?.timeIntervalSince1970
    }

    static func parse(ndjsonLine: String) -> ParsedLine? {
        guard let raw = ndjsonLine.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: raw) as? [String: Any],
              (object["subsystem"] as? String) == "com.apple.bluetooth",
              let message = object["eventMessage"] as? String,
              let timestampText = object["timestamp"] as? String,
              let timestamp = parseTimestamp(timestampText)
        else { return nil }
        return parse(message: message, timestamp: timestamp)
    }

    static func parse(message: String, timestamp: TimeInterval) -> ParsedLine? {
        let range = NSRange(message.startIndex..., in: message)
        if let match = indicationPattern?.firstMatch(in: message, range: range),
           let idRange = Range(match.range(at: 1), in: message),
           let peripheral = UUID(uuidString: String(message[idRange])) {
            return .indication(peripheral: peripheral, timestamp: timestamp)
        }
        if let match = redactedPattern?.firstMatch(in: message, range: range),
           let idRange = Range(match.range(at: 1), in: message),
           let reportID = UInt32(message[idRange]) {
            return .redactedReport(reportID: reportID, timestamp: timestamp)
        }
        guard let match = reportPattern?.firstMatch(in: message, range: range),
              let idRange = Range(match.range(at: 1), in: message),
              let lengthRange = Range(match.range(at: 2), in: message),
              let bytesRange = Range(match.range(at: 3), in: message),
              let reportID = UInt32(message[idRange]),
              let length = Int(message[lengthRange])
        else { return nil }

        let hex = message[bytesRange]
        guard length > 0, length <= 16, hex.count == length * 2 else { return nil }
        var bytes = [UInt8]()
        bytes.reserveCapacity(length)
        var index = hex.startIndex
        while index < hex.endIndex {
            let next = hex.index(index, offsetBy: 2)
            guard let byte = UInt8(hex[index..<next], radix: 16) else { return nil }
            bytes.append(byte)
            index = next
        }
        return .report(Report(reportID: reportID, payload: Data(bytes)), timestamp: timestamp)
    }
}

/// Correlates `bluetoothd` GATT dispatch lines with `BTLEServer` input report
/// lines within a tight time window so only reports belonging to the target
/// Chromecast Remote peripheral are emitted.
///
/// Unified logging streams lines from `bluetoothd` and `BTLEServer`
/// asynchronously, so `BTLEServer` can occasionally arrive one line before
/// `bluetoothd` for the same packet. Buffering both sides symmetrically
/// prevents dropped presses and stuck-down releases without adding delay.
final class BTLEServerReportAttributor {
    enum Event: Equatable {
        case report(BTLEServerLogParser.Report)
        case redacted(reportID: UInt32)
    }

    static let attributionWindow: TimeInterval = 0.15

    private struct PendingIndication {
        let peripheral: UUID
        let timestamp: TimeInterval
    }

    private struct PendingReport {
        let report: BTLEServerLogParser.Report
        let timestamp: TimeInterval
    }

    private struct PendingRedacted {
        let reportID: UInt32
        let timestamp: TimeInterval
    }

    private var pendingIndications: [PendingIndication] = []
    private var pendingReports: [PendingReport] = []
    private var pendingRedacted: [PendingRedacted] = []
    private var isTargetButtonHeld = false

    func reset() {
        pendingIndications.removeAll()
        pendingReports.removeAll()
        pendingRedacted.removeAll()
        isTargetButtonHeld = false
    }

    func accept(
        _ line: BTLEServerLogParser.ParsedLine,
        targetPeripheral: UUID?
    ) -> Event? {
        switch line {
        case let .indication(peripheral, timestamp):
            pruneExpired(before: timestamp)
            // If BTLEServer logged the input report one line before bluetoothd,
            // pair it immediately now that the peripheral identity arrived.
            if let repIdx = pendingReports.firstIndex(where: {
                abs(timestamp - $0.timestamp) <= Self.attributionWindow
            }) {
                let pending = pendingReports.remove(at: repIdx)
                let otherRecent = pendingIndications.contains {
                    $0.peripheral != peripheral &&
                    abs(pending.timestamp - $0.timestamp) <= Self.attributionWindow
                }
                let isRelease = pending.report.payload.allSatisfy { $0 == 0 }
                if otherRecent {
                    pendingIndications.removeAll()
                    if let targetPeripheral,
                       isRelease && isTargetButtonHeld && peripheral == targetPeripheral {
                        isTargetButtonHeld = false
                        return .report(pending.report)
                    }
                    return nil
                }
                guard let targetPeripheral, peripheral == targetPeripheral else {
                    return nil
                }
                isTargetButtonHeld = !isRelease
                return .report(pending.report)
            }
            if let redIdx = pendingRedacted.firstIndex(where: {
                abs(timestamp - $0.timestamp) <= Self.attributionWindow
            }) {
                let pending = pendingRedacted.remove(at: redIdx)
                guard let targetPeripheral, peripheral == targetPeripheral else {
                    return nil
                }
                return .redacted(reportID: pending.reportID)
            }

            pendingIndications.append(
                PendingIndication(peripheral: peripheral, timestamp: timestamp)
            )
            if pendingIndications.count > 32 {
                pendingIndications.removeFirst(pendingIndications.count - 32)
            }
            return nil

        case let .redactedReport(reportID, timestamp):
            pruneExpired(before: timestamp)
            guard reportID == 1, let targetPeripheral else { return nil }
            let matches = matchingIndications(for: timestamp)
            let distinct = Set(matches.map(\.peripheral))
            if distinct.isEmpty {
                pendingRedacted.append(
                    PendingRedacted(reportID: reportID, timestamp: timestamp)
                )
                if pendingRedacted.count > 16 {
                    pendingRedacted.removeFirst(pendingRedacted.count - 16)
                }
                return nil
            }
            guard distinct == [targetPeripheral], let first = matches.first else {
                return nil
            }
            removeIndication(first)
            return .redacted(reportID: reportID)

        case let .report(report, timestamp):
            pruneExpired(before: timestamp)
            guard report.reportID == 1,
                  (1...3).contains(report.payload.count),
                  let targetPeripheral
            else { return nil }

            let matches = matchingIndications(for: timestamp)
            let distinct = Set(matches.map(\.peripheral))
            let isRelease = report.payload.allSatisfy { $0 == 0 }

            if distinct.isEmpty {
                pendingReports.append(
                    PendingReport(report: report, timestamp: timestamp)
                )
                if pendingReports.count > 32 {
                    pendingReports.removeFirst(pendingReports.count - 32)
                }
                return nil
            }
            if distinct.count > 1 {
                pendingIndications.removeAll()
                // Never leave a button stuck down if another BLE device
                // happened to send a packet at the exact moment of release.
                if isRelease && isTargetButtonHeld && distinct.contains(targetPeripheral) {
                    isTargetButtonHeld = false
                    return .report(report)
                }
                return nil
            }

            guard let matched = matches.first else { return nil }
            removeIndication(matched)
            guard matched.peripheral == targetPeripheral else {
                return nil
            }

            isTargetButtonHeld = !isRelease
            return .report(report)
        }
    }

    private func matchingIndications(for timestamp: TimeInterval) -> [PendingIndication] {
        pendingIndications.filter {
            abs(timestamp - $0.timestamp) <= Self.attributionWindow
        }
    }

    private func removeIndication(_ target: PendingIndication) {
        if let idx = pendingIndications.firstIndex(where: {
            $0.peripheral == target.peripheral && $0.timestamp == target.timestamp
        }) {
            pendingIndications.remove(at: idx)
        }
    }

    private func pruneExpired(before timestamp: TimeInterval) {
        let cutoff = timestamp - Self.attributionWindow
        pendingIndications.removeAll { $0.timestamp < cutoff }
        pendingReports.removeAll { $0.timestamp < cutoff }
        pendingRedacted.removeAll { $0.timestamp < cutoff }
    }
}

/// Inspects macOS's `com.apple.bluetooth` logging subsystem configuration and
/// locates the bundled memory-only `.mobileconfig` profile for FW 26.7 remotes.
enum BluetoothLoggingProfileStatus: Equatable {
    case nativeHID
    case unlocked
    case redacted
    case notInstalled

    static let subsystemPlistPath =
        "/Library/Preferences/Logging/Subsystems/com.apple.bluetooth.plist"

    /// Evaluates a parsed `com.apple.bluetooth.plist` dictionary.
    /// Returns true only when both `Enable-Private-Data` is enabled and
    /// `Level.Enable` is `"Debug"`.
    static func isProfileEnabled(in plist: [String: Any]?) -> Bool {
        guard let defaults = plist?["DEFAULT-OPTIONS"] as? [String: Any] else {
            return false
        }
        let privateEnabled: Bool
        if let flag = defaults["Enable-Private-Data"] as? Bool {
            privateEnabled = flag
        } else if let num = defaults["Enable-Private-Data"] as? NSNumber {
            privateEnabled = num.boolValue
        } else {
            privateEnabled = false
        }
        let levelDict = defaults["Level"] as? [String: Any]
        let enableLevel = (levelDict?["Enable"] as? String)?.lowercased()
        return privateEnabled && enableLevel == "debug"
    }

    static func readSystemProfileInstalled(
        plistPath: String = subsystemPlistPath
    ) -> Bool {
        guard let dict = NSDictionary(contentsOfFile: plistPath) as? [String: Any] else {
            return false
        }
        return isProfileEnabled(in: dict)
    }

    static func detect(
        nativeHIDConnected: Bool,
        redactedObserved: Bool,
        unredactedObserved: Bool,
        plistPath: String = subsystemPlistPath
    ) -> BluetoothLoggingProfileStatus {
        if nativeHIDConnected { return .nativeHID }
        if unredactedObserved { return .unlocked }
        if redactedObserved { return .redacted }
        return readSystemProfileInstalled(plistPath: plistPath) ? .unlocked : .notInstalled
    }

    static func bundledProfileURL() -> URL? {
        let fm = FileManager.default
        let candidates: [URL?] = [
            Bundle.main.url(
                forResource: "CastRemote-Bluetooth-Logging",
                withExtension: "mobileconfig"
            ),
            Bundle.main.url(
                forResource: "CastRemote-Bluetooth-Logging",
                withExtension: "mobileconfig",
                subdirectory: "Profiles"
            ),
            URL(fileURLWithPath: fm.currentDirectoryPath, isDirectory: true)
                .appendingPathComponent("Profiles/CastRemote-Bluetooth-Logging.mobileconfig"),
            Bundle.main.bundleURL.deletingLastPathComponent()
                .appendingPathComponent("Profiles/CastRemote-Bluetooth-Logging.mobileconfig"),
        ]
        for candidate in candidates.compactMap({ $0 })
            where fm.fileExists(atPath: candidate.path)
        {
            return candidate
        }
        return nil
    }
}

/// Streams `/usr/bin/log stream --level debug --style ndjson` with a narrow
/// `com.apple.bluetooth` predicate and forwards attributed Report ID #1
/// payloads on the main queue.
final class ChromecastBTLEServerLogMonitor {
    var onReport: ((BTLEServerLogParser.Report) -> Void)?
    var onRedactedReport: ((UInt32) -> Void)?

    private static let queueKey = DispatchSpecificKey<UInt8>()
    private let queue: DispatchQueue = {
        let q = DispatchQueue(
            label: "site.liangyue.cast-remote.btleserver-log",
            qos: .userInteractive
        )
        q.setSpecific(key: queueKey, value: 1)
        return q
    }()
    private let uuidLock = NSLock()
    private var targetUUID: UUID?

    private var isRunning = false
    private var generation: UInt64 = 0
    private var process: Process?
    private var outputHandle: FileHandle?
    private var readSource: DispatchSourceRead?
    private var lineBuffer = Data()
    private let attributor = BTLEServerReportAttributor()

    private var lastLaunchAt: Date?
    private var restartCount = 0
    private var consecutiveQuickFailures = 0
    private var lastRedactedNoticeAt = Date.distantPast

    private static let maxLineBytes = 64 * 1024
    private static let maxQuickFailures = 5
    private static let quickFailureThreshold: TimeInterval = 3.0

    func updateTargetPeripheralUUID(_ uuid: UUID) {
        uuidLock.lock()
        let changed = targetUUID != uuid
        targetUUID = uuid
        uuidLock.unlock()
        if changed {
            print("[CAST-BTLE-LOG] target peripheral UUID=\(uuid.uuidString)")
        }
    }

    func loadSavedPeripheralUUIDIfNeeded() {
        uuidLock.lock()
        let alreadySet = targetUUID != nil
        uuidLock.unlock()
        guard !alreadySet else { return }

        let candidates = [
            AppStorage.applicationSupportDirectory
                .appendingPathComponent("chromecast-remote-uuid.txt").path,
            NSString(
                string: "~/Library/Application Support/vRemote/chromecast-remote-uuid.txt"
            ).expandingTildeInPath,
        ]
        for path in candidates {
            if let raw = try? String(contentsOfFile: path, encoding: .utf8),
               let uuid = UUID(
                uuidString: raw.trimmingCharacters(in: .whitespacesAndNewlines)
               )
            {
                updateTargetPeripheralUUID(uuid)
                return
            }
        }
    }

    func start() {
        loadSavedPeripheralUUIDIfNeeded()
        queue.async { [weak self] in
            guard let self, !self.isRunning else { return }
            self.isRunning = true
            self.generation &+= 1
            self.restartCount = 0
            self.consecutiveQuickFailures = 0
            self.lineBuffer.removeAll(keepingCapacity: false)
            self.attributor.reset()
            self.launchLocked(generation: self.generation)
        }
    }

    func stop() {
        let work = {
            let wasRunning = self.isRunning
            self.isRunning = false
            self.generation &+= 1
            self.teardownProcessLocked()
            self.lineBuffer.removeAll(keepingCapacity: false)
            self.attributor.reset()
            if wasRunning {
                print("[CAST-BTLE-LOG] stopped")
            }
        }
        if DispatchQueue.getSpecific(key: Self.queueKey) != nil {
            work()
        } else {
            queue.sync(execute: work)
        }
    }

    private func currentTargetUUID() -> UUID? {
        uuidLock.lock()
        defer { uuidLock.unlock() }
        return targetUUID
    }

    private func launchLocked(generation expectedGen: UInt64) {
        guard isRunning, generation == expectedGen else { return }
        teardownProcessLocked()
        lineBuffer.removeAll(keepingCapacity: true)
        attributor.reset()

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/log")
        proc.arguments = [
            "stream",
            "--level", "debug",
            "--style", "ndjson",
            "--predicate", BTLEServerLogParser.predicate,
        ]

        let stdoutPipe = Pipe()
        proc.standardOutput = stdoutPipe
        proc.standardError = FileHandle.nullDevice

        let readHandle = stdoutPipe.fileHandleForReading
        let fd = readHandle.fileDescriptor
        let flags = fcntl(fd, F_GETFL)
        if flags >= 0 {
            _ = fcntl(fd, F_SETFL, flags | O_NONBLOCK)
        }

        let source = DispatchSource.makeReadSource(fileDescriptor: fd, queue: queue)
        source.setEventHandler { [weak self] in
            self?.drainAvailableLocked(fd: fd, generation: expectedGen)
        }
        source.setCancelHandler {
            try? readHandle.close()
        }

        proc.terminationHandler = { [weak self] _ in
            self?.queue.async {
                self?.processDidExitLocked(generation: expectedGen)
            }
        }

        do {
            try proc.run()
            try? stdoutPipe.fileHandleForWriting.close()
            self.process = proc
            self.outputHandle = readHandle
            self.readSource = source
            self.lastLaunchAt = Date()
            source.resume()
            print("[CAST-BTLE-LOG] started BTLEServer log fallback stream")
        } catch {
            try? stdoutPipe.fileHandleForWriting.close()
            try? readHandle.close()
            print("[CAST-BTLE-LOG] launch failed: \(error.localizedDescription)")
            scheduleRestartLocked(generation: expectedGen, quickFailure: true)
        }
    }

    private func teardownProcessLocked() {
        if let source = readSource {
            readSource = nil
            source.cancel()
        } else if let handle = outputHandle {
            try? handle.close()
        }
        outputHandle = nil
        if let proc = process {
            process = nil
            proc.terminationHandler = nil
            if proc.isRunning {
                proc.terminate()
            }
        }
    }

    private func drainAvailableLocked(fd: Int32, generation expectedGen: UInt64) {
        guard isRunning, generation == expectedGen, process != nil else { return }
        var buffer = [UInt8](repeating: 0, count: 16 * 1024)
        while true {
            let count = Darwin.read(fd, &buffer, buffer.count)
            if count > 0 {
                consumeChunkLocked(Data(buffer[0..<count]), generation: expectedGen)
            } else if count == 0 {
                readSource?.cancel()
                readSource = nil
                outputHandle = nil
                break
            } else {
                if errno == EAGAIN || errno == EWOULDBLOCK {
                    break
                }
                if errno == EINTR {
                    continue
                }
                readSource?.cancel()
                readSource = nil
                outputHandle = nil
                break
            }
        }
    }

    private func consumeChunkLocked(_ chunk: Data, generation expectedGen: UInt64) {
        guard isRunning, generation == expectedGen else { return }
        lineBuffer.append(chunk)

        while let newlineIndex = lineBuffer.firstIndex(of: 0x0A) {
            let lineData = lineBuffer.subdata(in: lineBuffer.startIndex..<newlineIndex)
            let nextIndex = lineBuffer.index(after: newlineIndex)
            lineBuffer.removeSubrange(lineBuffer.startIndex..<nextIndex)
            processLineDataLocked(lineData, generation: expectedGen)
        }

        if lineBuffer.count > Self.maxLineBytes {
            lineBuffer.removeAll(keepingCapacity: true)
        }
    }

    private func processLineDataLocked(_ lineData: Data, generation expectedGen: UInt64) {
        guard isRunning, generation == expectedGen,
              !lineData.isEmpty,
              let line = String(data: lineData, encoding: .utf8),
              let parsed = BTLEServerLogParser.parse(ndjsonLine: line),
              let event = attributor.accept(parsed, targetPeripheral: currentTargetUUID())
        else { return }

        switch event {
        case let .report(report):
            restartCount = 0
            consecutiveQuickFailures = 0
            DispatchQueue.main.async { [weak self] in
                self?.onReport?(report)
            }
        case let .redacted(reportID):
            let now = Date()
            if now.timeIntervalSince(lastRedactedNoticeAt) >= 60.0 {
                lastRedactedNoticeAt = now
                print(
                    "[CAST-BTLE-LOG] report ID #\(reportID) is <private>; " +
                    "install Bluetooth logging profile to receive unredacted key bytes"
                )
                DispatchQueue.main.async { [weak self] in
                    self?.onRedactedReport?(reportID)
                }
            }
        }
    }

    private func processDidExitLocked(generation expectedGen: UInt64) {
        guard isRunning, generation == expectedGen else { return }
        teardownProcessLocked()
        let elapsed = lastLaunchAt.map { Date().timeIntervalSince($0) } ?? 0
        scheduleRestartLocked(
            generation: expectedGen,
            quickFailure: elapsed < Self.quickFailureThreshold
        )
    }

    private func scheduleRestartLocked(generation expectedGen: UInt64, quickFailure: Bool) {
        guard isRunning, generation == expectedGen else { return }
        if quickFailure {
            consecutiveQuickFailures += 1
        } else {
            consecutiveQuickFailures = 0
        }
        if consecutiveQuickFailures >= Self.maxQuickFailures {
            print("[CAST-BTLE-LOG] paused after \(consecutiveQuickFailures) rapid exits")
            return
        }
        restartCount += 1
        let delays: [TimeInterval] = [1.0, 2.0, 5.0, 10.0]
        let delay = delays[min(restartCount - 1, delays.count - 1)]
        print("[CAST-BTLE-LOG] stream exited; restarting in \(Int(delay))s")
        queue.asyncAfter(deadline: .now() + delay) { [weak self] in
            self?.launchLocked(generation: expectedGen)
        }
    }
}
