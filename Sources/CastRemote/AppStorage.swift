import Foundation

enum ModifierSide: String, CaseIterable, Identifiable, Codable {
    case left
    case right

    var id: String { rawValue }

    var title: String {
        switch self {
        case .left: L10n.text("左", "Left")
        case .right: L10n.text("右", "Right")
        }
    }
}

enum UIAppearanceTheme: String, CaseIterable, Identifiable, Codable {
    case apple
    case paper

    var id: String { rawValue }

    var title: String {
        switch self {
        case .apple: L10n.text("极简浅色", "Light")
        case .paper: L10n.text("暖纸极简", "Paper")
        }
    }
}

enum AppStorage {
    static let loggingEnabledKey = "loggingEnabled"
    static let recordingEnabledKey = "recordingEnabled"
    static let macInputEnabledKey = "macInputEnabled"
    static let remoteInputEnabledKey = "remoteInputEnabled"
    static let inputTriggerKeyKey = "inputTriggerKey"
    static let optionSideKey = "optionSide"
    static let uiThemeKey = "uiTheme"
    static let savedDefaultInputUIDKey = "savedDefaultInputUID"
    static let separateRemoteMicModeKey = "separateRemoteMicMode"
    static let invertScrollDirectionKey = "invertScrollDirection"
    static let voiceToolPresetKey = "voiceToolPreset"
    static let customVoiceShortcutKey = "customVoiceShortcut"

    static let logsDirectory: URL = {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs/CastRemote", isDirectory: true)
    }()

    static let logFile = logsDirectory.appendingPathComponent("CastRemote.log")

    static let applicationSupportDirectory: URL = {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/CastRemote", isDirectory: true)
    }()

    static let recordingsDirectory: URL = {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(
                "Library/Application Support/CastRemote/Recordings",
                isDirectory: true
            )
    }()

    static let configFile = applicationSupportDirectory.appendingPathComponent("config.json")

    static func prepare() {
        UserDefaults.standard.register(defaults: [
            loggingEnabledKey: true,
            recordingEnabledKey: false,
            macInputEnabledKey: true,
            remoteInputEnabledKey: true,
            inputTriggerKeyKey: InputTriggerKey.option.rawValue,
            optionSideKey: ModifierSide.right.rawValue,
            uiThemeKey: UIAppearanceTheme.apple.rawValue,
            separateRemoteMicModeKey: true,
            invertScrollDirectionKey: false,
            voiceToolPresetKey: VoiceToolPreset.doubao.rawValue,
        ])
        ensureDirectory(logsDirectory)
        ensureDirectory(applicationSupportDirectory)
        ensureDirectory(recordingsDirectory)

        // CastRemote has its own storage namespace and never mutates legacy data.
    }

    static var loggingEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: loggingEnabledKey) }
        set { UserDefaults.standard.set(newValue, forKey: loggingEnabledKey) }
    }

    static var recordingEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: recordingEnabledKey) }
        set { UserDefaults.standard.set(newValue, forKey: recordingEnabledKey) }
    }

    static var macInputEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: macInputEnabledKey) }
        set { UserDefaults.standard.set(newValue, forKey: macInputEnabledKey) }
    }

    static var remoteInputEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: remoteInputEnabledKey) }
        set { UserDefaults.standard.set(newValue, forKey: remoteInputEnabledKey) }
    }

    static var inputTriggerKey: InputTriggerKey {
        get {
            let raw = UserDefaults.standard.string(forKey: inputTriggerKeyKey)
            return InputTriggerKey(rawValue: raw ?? "") ?? .option
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: inputTriggerKeyKey)
        }
    }

    static var optionSide: ModifierSide {
        get {
            let raw = UserDefaults.standard.string(forKey: optionSideKey)
            return ModifierSide(rawValue: raw ?? "") ?? .right
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: optionSideKey)
        }
    }

    static var uiTheme: UIAppearanceTheme {
        get {
            let raw = UserDefaults.standard.string(forKey: uiThemeKey)
            return UIAppearanceTheme(rawValue: raw ?? "") ?? .apple
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: uiThemeKey)
        }
    }

    static var savedDefaultInputUID: String? {
        get {
            guard let raw = UserDefaults.standard.string(forKey: savedDefaultInputUIDKey),
                  !raw.isEmpty
            else { return nil }
            return raw
        }
        set {
            if let newValue, !newValue.isEmpty {
                UserDefaults.standard.set(newValue, forKey: savedDefaultInputUIDKey)
            } else {
                UserDefaults.standard.removeObject(forKey: savedDefaultInputUIDKey)
            }
        }
    }

    static var separateRemoteMicMode: Bool {
        get { UserDefaults.standard.bool(forKey: separateRemoteMicModeKey) }
        set { UserDefaults.standard.set(newValue, forKey: separateRemoteMicModeKey) }
    }

    static var invertScrollDirection: Bool {
        get { UserDefaults.standard.bool(forKey: invertScrollDirectionKey) }
        set { UserDefaults.standard.set(newValue, forKey: invertScrollDirectionKey) }
    }

    static var voiceToolPreset: VoiceToolPreset {
        get {
            let raw = UserDefaults.standard.string(forKey: voiceToolPresetKey)
            return VoiceToolPreset(rawValue: raw ?? "") ?? .doubao
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: voiceToolPresetKey)
        }
    }

    static var customVoiceShortcut: RemoteCustomShortcut? {
        get {
            guard let data = UserDefaults.standard.data(forKey: customVoiceShortcutKey) else {
                return nil
            }
            return try? JSONDecoder().decode(RemoteCustomShortcut.self, from: data)
        }
        set {
            if let newValue, let data = try? JSONEncoder().encode(newValue) {
                UserDefaults.standard.set(data, forKey: customVoiceShortcutKey)
            } else {
                UserDefaults.standard.removeObject(forKey: customVoiceShortcutKey)
            }
        }
    }

    static func ensureDirectory(_ url: URL) {
        try? FileManager.default.createDirectory(
            at: url,
            withIntermediateDirectories: true
        )
    }

    static func byteSize(of url: URL) -> UInt64 {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: url,
            includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else { return 0 }

        var total: UInt64 = 0
        for case let fileURL as URL in enumerator {
            guard let values = try? fileURL.resourceValues(
                forKeys: [.isRegularFileKey, .fileSizeKey]
            ), values.isRegularFile == true else { continue }
            total += UInt64(values.fileSize ?? 0)
        }
        return total
    }

    static func clearFiles(in directory: URL) {
        let fm = FileManager.default
        ensureDirectory(directory)
        guard let files = try? fm.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else { return }
        for file in files {
            try? fm.removeItem(at: file)
        }
    }

    static func formattedSize(_ bytes: UInt64) -> String {
        ByteCountFormatter.string(
            fromByteCount: Int64(bytes),
            countStyle: .file
        )
    }
}
