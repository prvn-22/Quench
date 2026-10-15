import Foundation

/// Checks GitHub Releases at most once per 24 h. No auto-install: it only tells the user a newer version exists.
final class UpdateChecker: ObservableObject {
    @Published private(set) var latestVersion: String?
    @Published private(set) var releaseURL: URL?
    @Published private(set) var isChecking = false
    @Published private(set) var lastCheckFailed = false

    private static let lastCheckKey = "quench.update.lastCheck"
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    var updateAvailable: Bool {
        guard let latest = latestVersion else { return false }
        return Self.isNewer(latest, than: AppInfo.version)
    }

    func checkIfDue() {
        let last = defaults.double(forKey: Self.lastCheckKey)
        if Date().timeIntervalSince1970 - last > 86_400 { check() }
    }

    func check() {
        guard !isChecking, let url = URL(string: "https://api.github.com/repos/\(AppInfo.repo)/releases/latest") else { return }
        isChecking = true
        var req = URLRequest(url: url, timeoutInterval: 15)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        URLSession.shared.dataTask(with: req) { [weak self] data, _, _ in
            var tag: String?, page: URL?
            if let data,
               let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let t = obj["tag_name"] as? String {
                tag = t
                page = (obj["html_url"] as? String).flatMap(URL.init(string:))
            }
            DispatchQueue.main.async {
                guard let self else { return }
                self.isChecking = false
                self.lastCheckFailed = tag == nil
                if let tag {
                    self.latestVersion = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
                    self.releaseURL = page
                    self.defaults.set(Date().timeIntervalSince1970, forKey: Self.lastCheckKey)
                }
            }
        }.resume()
    }

    /// Numeric dotted-version comparison ("1.10.0" > "1.9.2"); pre-release suffixes are ignored.
    static func isNewer(_ a: String, than b: String) -> Bool {
        func parts(_ s: String) -> [Int] {
            s.split(separator: "-").first.map(String.init)?.split(separator: ".").map { Int($0) ?? 0 } ?? [0]
        }
        let (x, y) = (parts(a), parts(b))
        for i in 0..<max(x.count, y.count) {
            let (p, q) = (i < x.count ? x[i] : 0, i < y.count ? y[i] : 0)
            if p != q { return p > q }
        }
        return false
    }
}
