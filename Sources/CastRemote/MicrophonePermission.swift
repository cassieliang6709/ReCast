import AVFoundation
import Foundation

enum MicrophoneAccess {
    case notDetermined
    case granted
    case denied
}

protocol MicrophoneAuthorizing {
    var authorizationStatus: AVAuthorizationStatus { get }
    func requestAccess(completion: @escaping (Bool) -> Void)
}

struct SystemMicrophoneAuthorizer: MicrophoneAuthorizing {
    var authorizationStatus: AVAuthorizationStatus {
        AVCaptureDevice.authorizationStatus(for: .audio)
    }

    func requestAccess(completion: @escaping (Bool) -> Void) {
        AVCaptureDevice.requestAccess(for: .audio, completionHandler: completion)
    }
}

/// The single place that asks for Microphone access. macOS lists an app under
/// Privacy & Security → Microphone only after it has asked once.
/// Call it from the main thread; completions also run there.
final class MicrophonePermission {
    static let shared = MicrophonePermission(authorizer: SystemMicrophoneAuthorizer())

    private let authorizer: MicrophoneAuthorizing
    private var pendingCompletions: [(MicrophoneAccess) -> Void] = []

    init(authorizer: MicrophoneAuthorizing) {
        self.authorizer = authorizer
    }

    var access: MicrophoneAccess {
        switch authorizer.authorizationStatus {
        case .authorized: return .granted
        case .notDetermined: return .notDetermined
        case .denied, .restricted: return .denied
        @unknown default: return .denied
        }
    }

    /// Shows the system prompt only when the user has never answered it.
    func requestIfNeeded(completion: @escaping (MicrophoneAccess) -> Void) {
        let current = access
        guard current == .notDetermined else {
            completion(current)
            return
        }
        // The window and the audio pipe both ask at launch; share one prompt.
        pendingCompletions.append(completion)
        guard pendingCompletions.count == 1 else { return }
        print("[AUDIO] 请求麦克风权限…")
        authorizer.requestAccess { [weak self] granted in
            DispatchQueue.main.async {
                self?.finishRequest(granted ? .granted : .denied)
            }
        }
    }

    private func finishRequest(_ result: MicrophoneAccess) {
        let completions = pendingCompletions
        pendingCompletions.removeAll()
        completions.forEach { $0(result) }
    }
}
