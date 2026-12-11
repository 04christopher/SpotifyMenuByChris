import AppKit
import Foundation

@MainActor
final class UpdateChecker: ObservableObject {
    static let repo = "04christopher/SpotifyMenuByChris"
    static let releasesPageURL = URL(string: "https://github.com/04christopher/SpotifyMenuByChris/releases/latest")!

    enum Status: Equatable {
        case idle
        case checking
        case upToDate(current: String)
        case updateAvailable(version: String, downloadURL: URL)
        case failed(String)
    }

    @Published private(set) var status: Status = .idle

    var availableVersion: String? {
        if case .updateAvailable(let version, _) = status {
            return version
        }
        return nil
    }

    var availableDownloadURL: URL? {
        if case .updateAvailable(_, let url) = status {
            return url
        }
        return nil
    }

    var currentVersion: String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0.0"
    }

    private let lastCheckKey = "lastUpdateCheckTimestamp"
    private let quietInterval: TimeInterval = 12 * 60 * 60 // 12 hours

    func checkQuietlyOnLaunch() {
        let lastCheck = UserDefaults.standard.double(forKey: lastCheckKey)
        let now = Date().timeIntervalSince1970
        if lastCheck > 0 && (now - lastCheck) < quietInterval {
            return
        }
        checkForUpdates(userInitiated: false)
    }

    func checkForUpdates(userInitiated: Bool) {
        if case .checking = status { return }
        if userInitiated {
            status = .checking
        }

        Task {
            do {
                var request = URLRequest(
                    url: URL(string: "https://api.github.com/repos/\(Self.repo)/releases/latest")!
                )
                request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
                request.setValue("SpotifyMenuByChris/\(currentVersion)", forHTTPHeaderField: "User-Agent")
                request.timeoutInterval = 10

                let (data, response) = try await URLSession.shared.data(for: request)
                guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                    if userInitiated {
                        status = .failed("Couldn't reach GitHub Releases.")
                    }
                    return
                }

                let release = try JSONDecoder().decode(GitHubRelease.self, from: data)
                UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: lastCheckKey)

                if Self.isNewer(remote: release.tagName, current: currentVersion) {
                    let dmgURL = release.assets
                        .first(where: { $0.name.lowercased().hasSuffix(".dmg") })
                        .flatMap { URL(string: $0.browserDownloadURL) }
                    let targetURL = dmgURL ?? URL(string: release.htmlURL) ?? Self.releasesPageURL
                    status = .updateAvailable(version: release.tagName, downloadURL: targetURL)
                } else if userInitiated {
                    status = .upToDate(current: currentVersion)
                } else {
                    status = .idle
                }
            } catch {
                if userInitiated {
                    status = .failed("Update check failed.")
                }
            }
        }
    }

    func openDownloadPage() {
        NSWorkspace.shared.open(availableDownloadURL ?? Self.releasesPageURL)
    }

    /// Compares semantic versions like "v1.1.0" vs "1.0.0" (treating "v1.0" == "1.0.0").
    static func isNewer(remote: String, current: String) -> Bool {
        let r = parseVersion(remote)
        let c = parseVersion(current)
        let maxLen = max(r.count, c.count)
        for i in 0..<maxLen {
            let rv = i < r.count ? r[i] : 0
            let cv = i < c.count ? c[i] : 0
            if rv != cv {
                return rv > cv
            }
        }
        return false
    }

    private static func parseVersion(_ raw: String) -> [Int] {
        let cleaned = raw
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "^[vV]", with: "", options: .regularExpression)
            .split(separator: "-").first
            .map(String.init) ?? raw
        return cleaned.split(separator: ".").map { Int($0) ?? 0 }
    }

    private struct GitHubRelease: Decodable {
        let tagName: String
        let htmlURL: String
        let assets: [Asset]

        enum CodingKeys: String, CodingKey {
            case tagName = "tag_name"
            case htmlURL = "html_url"
            case assets
        }

        struct Asset: Decodable {
            let name: String
            let browserDownloadURL: String

            enum CodingKeys: String, CodingKey {
                case name
                case browserDownloadURL = "browser_download_url"
            }
        }
    }
}
