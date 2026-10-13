import Foundation
import SwiftUI

/// Scenes used by CI to capture the README screenshots on iPhone and iPad.
/// Launch with `-screenshot <scene>`; normal launches are unaffected.
///
/// Each scene fills the real form through the same API a person's typing goes through (setting
/// field values, leaving fields, submitting), waits for the real asynchronous checks, and only
/// then reports itself ready. No field is focused, so no keyboard is on screen.
enum ScreenshotScene: String {
    /// iPhone: the sign-up form with an available username, a valid password and two errors
    /// (an incomplete email and a password confirmation that doesn't match).
    case signup
    /// iPhone: the username availability check running, with its spinner.
    case checking
    /// iPhone: every field valid and the account created.
    case welcome
    /// iPad: the two-column checkout after a submit attempt, with a promo code applied and two
    /// payment fields to fix.
    case checkout

    static var current: ScreenshotScene? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "-screenshot"), arguments.indices.contains(index + 1) else {
            return nil
        }
        return ScreenshotScene(rawValue: arguments[index + 1])
    }

    /// The tab the scene opens.
    var tab: DemoTab {
        self == .checkout ? .checkout : .signUp
    }

    /// The account service for the scene: the `checking` scene's availability check never
    /// answers, so its spinner stays on screen; the others answer quickly.
    var accountService: AccountService {
        switch self {
        case .checking: AccountService(latency: .seconds(3600))
        case .signup, .welcome, .checkout: AccountService(latency: .milliseconds(300))
        }
    }
}

extension View {
    /// Tells scripts/screenshots.sh that the scene is on screen by writing `tmp/screenshot-ready`
    /// into the app container once `isReady` is true and the field animations have finished.
    func signalsScreenshotReady(_ scene: ScreenshotScene?, when isReady: Bool) -> some View {
        task(id: isReady) {
            guard let scene, isReady else { return }
            // Let the error messages, status icons and the submit button finish animating.
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            let marker = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("screenshot-ready")
            try? scene.rawValue.write(to: marker, atomically: true, encoding: .utf8)
        }
    }
}
