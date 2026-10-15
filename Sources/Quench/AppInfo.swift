import Foundation

enum AppInfo {
    static let name = "Quench"
    static let repo = "prvn-22/quench"
    static let repoURL = URL(string: "https://github.com/\(repo)")!
    static let bundleID = "app.quench.mac"

    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.0.0-dev"
    }
}
