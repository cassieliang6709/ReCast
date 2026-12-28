import AppKit
import Foundation

struct QuickAppBinding: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var bundleID: String
}

struct CastRemoteConfig: Codable, Equatable {
    var version: Int
    var separateRemoteMicMode: Bool
    var inputTriggerKey: String
    var optionSide: String
    var uiTheme: String
    var chromecastPeripheralUUID: String?
    var invertScrollDirection: Bool
    var voiceToolPreset: String
    var customVoiceShortcut: RemoteCustomShortcut?
    var quickApps: [QuickAppBinding]
    var mappings: [String: [String: String]]

    enum CodingKeys: String, CodingKey {
        case version
        case separateRemoteMicMode
        case inputTriggerKey
        case optionSide
        case uiTheme
        case chromecastPeripheralUUID
        case invertScrollDirection
        case voiceToolPreset
        case customVoiceShortcut
        case quickApps
        case mappings
    }

    init(
        version: Int,
        separateRemoteMicMode: Bool,
        inputTriggerKey: String,
        optionSide: String,
        uiTheme: String,
        chromecastPeripheralUUID: String?,
        invertScrollDirection: Bool = false,
        voiceToolPreset: String = VoiceToolPreset.doubao.rawValue,
        customVoiceShortcut: RemoteCustomShortcut? = nil,
        quickApps: [QuickAppBinding],
        mappings: [String: [String: String]]
    ) {
        self.version = version
        self.separateRemoteMicMode = separateRemoteMicMode
        self.inputTriggerKey = inputTriggerKey
        self.optionSide = optionSide
        self.uiTheme = uiTheme
        self.chromecastPeripheralUUID = chromecastPeripheralUUID
        self.invertScrollDirection = invertScrollDirection
        self.voiceToolPreset = voiceToolPreset
        self.customVoiceShortcut = customVoiceShortcut
        self.quickApps = quickApps
        self.mappings = mappings
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        version = try container.decode(Int.self, forKey: .version)
        separateRemoteMicMode = try container.decode(Bool.self, forKey: .separateRemoteMicMode)
        inputTriggerKey = try container.decode(String.self, forKey: .inputTriggerKey)
        optionSide = try container.decode(String.self, forKey: .optionSide)
        uiTheme = try container.decode(String.self, forKey: .uiTheme)
        chromecastPeripheralUUID = try container.decodeIfPresent(
            String.self,
            forKey: .chromecastPeripheralUUID
        )
        invertScrollDirection = try container.decodeIfPresent(
            Bool.self,
            forKey: .invertScrollDirection
        ) ?? false
        voiceToolPreset = try container.decodeIfPresent(
            String.self,
            forKey: .voiceToolPreset
        ) ?? VoiceToolPreset.doubao.rawValue
        customVoiceShortcut = try container.decodeIfPresent(
            RemoteCustomShortcut.self,
            forKey: .customVoiceShortcut
        )
        quickApps = try container.decode([QuickAppBinding].self, forKey: .quickApps)
        mappings = try container.decode([String: [String: String]].self, forKey: .mappings)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(version, forKey: .version)
        try container.encode(separateRemoteMicMode, forKey: .separateRemoteMicMode)
        try container.encode(inputTriggerKey, forKey: .inputTriggerKey)
        try container.encode(optionSide, forKey: .optionSide)
        try container.encode(uiTheme, forKey: .uiTheme)
        // Always emit `null` explicitly when unset so exported JSON mirrors Config/default-config.json.
        try container.encode(chromecastPeripheralUUID, forKey: .chromecastPeripheralUUID)
        try container.encode(invertScrollDirection, forKey: .invertScrollDirection)
        try container.encode(voiceToolPreset, forKey: .voiceToolPreset)
        try container.encodeIfPresent(customVoiceShortcut, forKey: .customVoiceShortcut)
        try container.encode(quickApps, forKey: .quickApps)
        try container.encode(mappings, forKey: .mappings)
    }

    static let vibeCodingPreset = CastRemoteConfig(
        version: 1,
        separateRemoteMicMode: true,
        inputTriggerKey: "option",
        optionSide: "right",
        uiTheme: "apple",
        chromecastPeripheralUUID: nil,
        invertScrollDirection: false,
        voiceToolPreset: VoiceToolPreset.doubao.rawValue,
        customVoiceShortcut: nil,
        quickApps: [
            QuickAppBinding(id: "openApp1", name: "Chrome", bundleID: "com.google.Chrome"),
            QuickAppBinding(id: "openApp2", name: "微信", bundleID: "com.tencent.xinWeChat"),
            QuickAppBinding(id: "openApp3", name: "Obsidian", bundleID: "md.obsidian"),
        ],
        mappings: [
            "chromecast": [
                "01": "lockScreen",
                "03": "arrowUp",
                "04": "arrowDown",
                "05": "arrowLeft",
                "06": "arrowRight",
                "07": "returnKey",
                "08": "deleteBackward",
                "0A": "appSwitcher",
                "0B": "escape",
                "0C": "scrollUp",
                "0D": "scrollDown",
                "0E": "openApp1",
                "0F": "openApp2",
                "11": "openApp3",
            ],
        ]
    )

    static let defaultTemplate = vibeCodingPreset
}

enum CastRemoteConfigError: LocalizedError {
    case unsupportedVersion(Int)
    case invalidInputTriggerKey(String)
    case invalidOptionSide(String)
    case invalidUITheme(String)
    case invalidPeripheralUUID(String)
    case invalidQuickApp(String)
    case invalidRemoteID(String)
    case invalidMappingTarget(remote: String, button: String, target: String)

    var errorDescription: String? {
        switch self {
        case .unsupportedVersion(let version):
            "Unsupported config version: \(version)"
        case .invalidInputTriggerKey(let value):
            "Invalid inputTriggerKey: \(value)"
        case .invalidOptionSide(let value):
            "Invalid optionSide: \(value)"
        case .invalidUITheme(let value):
            "Invalid uiTheme: \(value)"
        case .invalidPeripheralUUID(let value):
            "Invalid chromecastPeripheralUUID: \(value)"
        case .invalidQuickApp(let value):
            "Invalid quickApp entry: \(value)"
        case .invalidRemoteID(let value):
            "Unknown remote identifier in mappings: \(value)"
        case .invalidMappingTarget(let remote, let button, let target):
            "Unknown mapping target '\(target)' for \(remote).\(button)"
        }
    }
}

final class CastRemoteConfigStore: ObservableObject {
    static let shared = CastRemoteConfigStore()

    private static let chromecastUUIDFilename = "chromecast-remote-uuid.txt"

    @Published private(set) var config: CastRemoteConfig

    private init() {
        config = Self.loadInitialConfig()
    }

    func load() {
        config = Self.loadInitialConfig()
    }

    func save() {
        let targetURL = AppStorage.configFile
        AppStorage.ensureDirectory(targetURL.deletingLastPathComponent())
        do {
            let data = try Self.encodeJSON(config)
            try data.write(to: targetURL, options: .atomic)
        } catch {
            print("[CONFIG] save failed: \(error.localizedDescription)")
        }
    }

    func export(to url: URL) throws {
        let snapshot = buildLiveSnapshot()
        config = snapshot
        AppStorage.ensureDirectory(url.deletingLastPathComponent())
        let data = try Self.encodeJSON(snapshot)
        try data.write(to: url, options: .atomic)
        print("[CONFIG] exported config to \(url.path)")
    }

    func importConfig(from url: URL) throws {
        let data = try Data(contentsOf: url)
        let decoded = try JSONDecoder().decode(CastRemoteConfig.self, from: data)
        try Self.validate(decoded)

        let trigger = InputTriggerKey(rawValue: decoded.inputTriggerKey)!
        let side = ModifierSide(rawValue: decoded.optionSide)!
        let theme = UIAppearanceTheme(rawValue: decoded.uiTheme)!

        AppStorage.separateRemoteMicMode = decoded.separateRemoteMicMode
        AppStorage.inputTriggerKey = trigger
        AppStorage.optionSide = side
        AppStorage.uiTheme = theme
        AppStorage.invertScrollDirection = decoded.invertScrollDirection
        AppStorage.voiceToolPreset = VoiceToolPreset(rawValue: decoded.voiceToolPreset) ?? .doubao
        AppStorage.customVoiceShortcut = decoded.customVoiceShortcut

        Self.applyMappings(decoded.mappings)

        if let rawUUID = decoded.chromecastPeripheralUUID?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !rawUUID.isEmpty,
           let uuid = UUID(uuidString: rawUUID)
        {
            Self.writeChromecastUUID(uuid.uuidString)
        }

        config = decoded
        save()
        print("[CONFIG] imported config from \(url.path)")
    }

    func quickApp(for slotID: String) -> QuickAppBinding? {
        config.quickApps.first(where: { $0.id == slotID })
            ?? CastRemoteConfig.defaultTemplate.quickApps.first(where: { $0.id == slotID })
    }

    func updateQuickApp(slotID: String, name: String, bundleID: String) {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedBundleID = bundleID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty, !trimmedBundleID.isEmpty else { return }

        var updated = config
        if let index = updated.quickApps.firstIndex(where: { $0.id == slotID }) {
            updated.quickApps[index] = QuickAppBinding(
                id: slotID,
                name: trimmedName,
                bundleID: trimmedBundleID
            )
        } else {
            updated.quickApps.append(
                QuickAppBinding(id: slotID, name: trimmedName, bundleID: trimmedBundleID)
            )
        }
        config = updated
        save()
        RemoteMappingStore.shared.notifyChanged()
        print("[CONFIG] updated quickApp \(slotID) -> \(trimmedName) (\(trimmedBundleID))")
    }

    static let popularQuickApps: [(name: String, bundleID: String)] = [
        ("Chrome", "com.google.Chrome"),
        ("微信", "com.tencent.xinWeChat"),
        ("Obsidian", "md.obsidian"),
        ("Cursor", "com.todesktop.230313mzl4w4u92"),
        ("VS Code", "com.microsoft.VSCode"),
        ("Terminal", "com.apple.Terminal"),
        ("Ghostty", "com.mitchellh.ghostty"),
        ("Safari", "com.apple.Safari"),
    ]

    func launchQuickApp(slotID: String) {
        guard let binding = quickApp(for: slotID) else {
            print("[CAST-APP] unknown quick app slot=\(slotID)")
            return
        }
        guard let appURL = NSWorkspace.shared.urlForApplication(
            withBundleIdentifier: binding.bundleID
        ) else {
            print(
                "[CAST-APP] app not found for slot=\(slotID) " +
                "name=\(binding.name) bundleID=\(binding.bundleID)"
            )
            return
        }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        NSWorkspace.shared.openApplication(at: appURL, configuration: configuration) { _, error in
            if let error {
                print(
                    "[CAST-APP] failed to launch \(binding.name) " +
                    "(\(binding.bundleID)): \(error.localizedDescription)"
                )
            } else {
                print("[CAST-APP] launched \(binding.name) (\(binding.bundleID))")
            }
        }
    }

    func migrateLegacyVRemoterIfNeeded() {
        let fm = FileManager.default
        guard !fm.fileExists(atPath: AppStorage.configFile.path) else { return }

        AppStorage.ensureDirectory(AppStorage.applicationSupportDirectory)

        var initialConfig = Self.loadTemplateOnly()
        let legacyUUIDURL = fm.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/vRemote", isDirectory: true)
            .appendingPathComponent(Self.chromecastUUIDFilename)
        let currentUUIDURL = Self.chromecastUUIDFileURL

        if let raw = try? String(contentsOf: legacyUUIDURL, encoding: .utf8) {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if let uuid = UUID(uuidString: trimmed) {
                if !fm.fileExists(atPath: currentUUIDURL.path) {
                    Self.writeChromecastUUID(uuid.uuidString)
                    print("[CONFIG] migrated legacy Chromecast UUID from vRemote")
                }
                initialConfig.chromecastPeripheralUUID = uuid.uuidString
            }
        } else if let existing = Self.readChromecastUUID() {
            initialConfig.chromecastPeripheralUUID = existing
        }

        if let trigger = InputTriggerKey(rawValue: initialConfig.inputTriggerKey) {
            AppStorage.inputTriggerKey = trigger
        }
        if let side = ModifierSide(rawValue: initialConfig.optionSide) {
            AppStorage.optionSide = side
        }
        if let theme = UIAppearanceTheme(rawValue: initialConfig.uiTheme) {
            AppStorage.uiTheme = theme
        }
        AppStorage.separateRemoteMicMode = initialConfig.separateRemoteMicMode

        Self.applyMappings(initialConfig.mappings)
        RemoteMappingStore.shared.setEnabled(true, for: .chromecast)

        config = initialConfig
        save()
        print("[CONFIG] initialized default CastRemote config")
    }

    // MARK: - Private helpers

    private func buildLiveSnapshot() -> CastRemoteConfig {
        let store = RemoteMappingStore.shared
        var exportedMappings = config.mappings
        for remote in SupportedRemoteID.allCases {
            var buttonMap: [String: String] = [:]
            for button in RemoteProfiles.buttons(for: remote)
            where button.remappable && !button.voiceControlled {
                buttonMap[button.id] = store.target(for: button, remote: remote).rawValue
            }
            if remote == .chromecast || store.isEnabled(remote) {
                exportedMappings[remote.rawValue] = buttonMap
            }
        }
        return CastRemoteConfig(
            version: config.version,
            separateRemoteMicMode: AppStorage.separateRemoteMicMode,
            inputTriggerKey: AppStorage.inputTriggerKey.rawValue,
            optionSide: AppStorage.optionSide.rawValue,
            uiTheme: AppStorage.uiTheme.rawValue,
            chromecastPeripheralUUID: Self.readChromecastUUID() ?? config.chromecastPeripheralUUID,
            invertScrollDirection: AppStorage.invertScrollDirection,
            voiceToolPreset: AppStorage.voiceToolPreset.rawValue,
            customVoiceShortcut: AppStorage.customVoiceShortcut,
            quickApps: config.quickApps,
            mappings: exportedMappings
        )
    }

    private static var chromecastUUIDFileURL: URL {
        AppStorage.applicationSupportDirectory
            .appendingPathComponent(chromecastUUIDFilename)
    }

    private static func readChromecastUUID() -> String? {
        guard let raw = try? String(contentsOf: chromecastUUIDFileURL, encoding: .utf8) else {
            return nil
        }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let uuid = UUID(uuidString: trimmed) else { return nil }
        return uuid.uuidString
    }

    private static func writeChromecastUUID(_ uuidString: String) {
        AppStorage.ensureDirectory(AppStorage.applicationSupportDirectory)
        try? uuidString.write(
            to: chromecastUUIDFileURL,
            atomically: true,
            encoding: .utf8
        )
    }

    private static func applyMappings(_ mappings: [String: [String: String]]) {
        let store = RemoteMappingStore.shared
        for (remoteKey, buttonMap) in mappings {
            guard let remote = SupportedRemoteID(rawValue: remoteKey) else { continue }
            let buttonsByID = Dictionary(
                uniqueKeysWithValues: RemoteProfiles.buttons(for: remote).map { ($0.id, $0) }
            )
            for (buttonID, targetRaw) in buttonMap {
                guard let button = buttonsByID[buttonID],
                      let target = RemoteMappingTarget(rawValue: targetRaw)
                else { continue }
                store.setTarget(target, for: button, remote: remote)
            }
        }
    }

    private static func validate(_ config: CastRemoteConfig) throws {
        guard config.version >= 1 else {
            throw CastRemoteConfigError.unsupportedVersion(config.version)
        }
        guard InputTriggerKey(rawValue: config.inputTriggerKey) != nil else {
            throw CastRemoteConfigError.invalidInputTriggerKey(config.inputTriggerKey)
        }
        guard ModifierSide(rawValue: config.optionSide) != nil else {
            throw CastRemoteConfigError.invalidOptionSide(config.optionSide)
        }
        guard UIAppearanceTheme(rawValue: config.uiTheme) != nil else {
            throw CastRemoteConfigError.invalidUITheme(config.uiTheme)
        }
        if let rawUUID = config.chromecastPeripheralUUID?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !rawUUID.isEmpty,
           UUID(uuidString: rawUUID) == nil
        {
            throw CastRemoteConfigError.invalidPeripheralUUID(rawUUID)
        }
        for app in config.quickApps {
            if app.id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                || app.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                || app.bundleID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            {
                throw CastRemoteConfigError.invalidQuickApp("\(app.id) (\(app.name))")
            }
        }
        for (remoteKey, buttonMap) in config.mappings {
            guard SupportedRemoteID(rawValue: remoteKey) != nil else {
                throw CastRemoteConfigError.invalidRemoteID(remoteKey)
            }
            for (buttonID, targetRaw) in buttonMap {
                guard RemoteMappingTarget(rawValue: targetRaw) != nil else {
                    throw CastRemoteConfigError.invalidMappingTarget(
                        remote: remoteKey,
                        button: buttonID,
                        target: targetRaw
                    )
                }
            }
        }
    }

    private static func encodeJSON(_ config: CastRemoteConfig) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(config)
    }

    private static func loadInitialConfig() -> CastRemoteConfig {
        if let data = try? Data(contentsOf: AppStorage.configFile),
           let decoded = try? JSONDecoder().decode(CastRemoteConfig.self, from: data)
        {
            return decoded
        }
        return loadTemplateOnly()
    }

    private static func loadTemplateOnly() -> CastRemoteConfig {
        let fm = FileManager.default
        var candidates: [URL] = []

        if let bundled = Bundle.main.url(
            forResource: "default-config",
            withExtension: "json"
        ) {
            candidates.append(bundled)
        }
        if let bundledSubdir = Bundle.main.url(
            forResource: "default-config",
            withExtension: "json",
            subdirectory: "Config"
        ) {
            candidates.append(bundledSubdir)
        }
        let cwdURL = URL(fileURLWithPath: fm.currentDirectoryPath, isDirectory: true)
            .appendingPathComponent("Config/default-config.json")
        candidates.append(cwdURL)

        let bundleParent = Bundle.main.bundleURL.deletingLastPathComponent()
            .appendingPathComponent("Config/default-config.json")
        candidates.append(bundleParent)

        for url in candidates {
            if let data = try? Data(contentsOf: url),
               let decoded = try? JSONDecoder().decode(CastRemoteConfig.self, from: data)
            {
                return decoded
            }
        }
        return .defaultTemplate
    }
}
