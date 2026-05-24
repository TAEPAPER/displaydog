import FirebaseCore
import Foundation

/// One-shot Firebase bootstrap. Returns `true` if `GoogleService-Info.plist`
/// was found and `FirebaseApp.configure(options:)` succeeded. When the file is
/// missing the app silently falls back to Mock services.
enum FirebaseConfig {
    private static var didConfigure = false

    @discardableResult
    static func configureIfPresent() -> Bool {
        if didConfigure { return true }
        guard let url = locatePlist(),
              let options = FirebaseOptions(contentsOfFile: url.path) else {
            return false
        }
        FirebaseApp.configure(options: options)
        didConfigure = true
        print("[Social] Firebase configured (project: \(options.projectID ?? "?"))")
        return true
    }

    private static func locatePlist() -> URL? {
        let candidates: [URL?] = [
            Bundle.module.url(forResource: "GoogleService-Info",
                              withExtension: "plist",
                              subdirectory: "Resources"),
            Bundle.module.url(forResource: "GoogleService-Info",
                              withExtension: "plist"),
            Bundle.module.bundleURL
                .appendingPathComponent("Resources/GoogleService-Info.plist") as URL?,
            Bundle.main.url(forResource: "GoogleService-Info", withExtension: "plist"),
        ]
        return candidates
            .compactMap { $0 }
            .first(where: { FileManager.default.fileExists(atPath: $0.path) })
    }
}
