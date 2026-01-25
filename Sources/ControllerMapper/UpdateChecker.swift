import Foundation
import AppKit

struct UpdateInfo: Codable {
    let tagName: String
    let htmlUrl: String

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case htmlUrl = "html_url"
    }
}

enum UpdateChecker {
    private static let repo = "innoisotechnology/MashDeck"
    private static let apiURL = URL(string: "https://api.github.com/repos/\(repo)/releases/latest")

    static func check(completion: @escaping (Result<UpdateInfo?, Error>) -> Void) {
        guard let url = apiURL else {
            completion(.success(nil))
            return
        }
        var request = URLRequest(url: url)
        request.setValue("MashDeck", forHTTPHeaderField: "User-Agent")
        let task = URLSession.shared.dataTask(with: request) { data, response, error in
            if let error {
                completion(.failure(error))
                return
            }
            guard let data else {
                completion(.success(nil))
                return
            }
            do {
                let info = try JSONDecoder().decode(UpdateInfo.self, from: data)
                completion(.success(info))
            } catch {
                completion(.failure(error))
            }
        }
        task.resume()
    }

    static func currentVersion() -> String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.0.0"
    }

    static func isUpdateAvailable(current: String, latestTag: String) -> Bool {
        let latest = latestTag.hasPrefix("v") ? String(latestTag.dropFirst()) : latestTag
        return Version(latest) > Version(current)
    }

    struct Version: Comparable {
        let parts: [Int]

        init(_ raw: String) {
            let cleaned = raw.split(separator: "-").first.map(String.init) ?? raw
            self.parts = cleaned.split(separator: ".").map { Int($0) ?? 0 }
        }

        static func < (lhs: Version, rhs: Version) -> Bool {
            let maxCount = max(lhs.parts.count, rhs.parts.count)
            for i in 0..<maxCount {
                let l = i < lhs.parts.count ? lhs.parts[i] : 0
                let r = i < rhs.parts.count ? rhs.parts[i] : 0
                if l != r { return l < r }
            }
            return false
        }
    }
}
