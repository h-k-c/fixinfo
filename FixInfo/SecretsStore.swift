import Foundation

/// API Key 等敏感配置的本地存储。
///
/// 不用钥匙串：钥匙串在每次重新签名/重装后会产生 ACL 提示，反而更麻烦。
/// 这里统一落成一个权限 600 的 JSON 文件，一个文件装全部 Key，方便查看、备份、彻底清除。
///
/// 位置：~/Library/Application Support/FixInfo/keys.json
final class SecretsStore {
    static let shared = SecretsStore()

    private struct Payload: Codable {
        var keys: [String: String] = [:]
    }

    private let directory: URL
    private let fileURL: URL
    private var payload = Payload()

    private init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        directory = support.appendingPathComponent("FixInfo", isDirectory: true)
        fileURL = directory.appendingPathComponent("keys.json")
        load()
    }

    // MARK: - 读写

    private func load() {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        guard let data = try? Data(contentsOf: fileURL) else { return }
        if let decoded = try? JSONDecoder().decode(Payload.self, from: data) {
            payload = decoded
        }
    }

    private func persist() {
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(payload)
            try data.write(to: fileURL, options: .atomic)
            // 只有本人可读写
            try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: fileURL.path)
        } catch {
            NSLog("FixInfo: 写入 keys.json 失败 — \(error.localizedDescription)")
        }
    }

    func key(for provider: String) -> String {
        payload.keys[provider] ?? ""
    }

    func setKey(_ value: String, for provider: String) {
        if value.isEmpty {
            payload.keys.removeValue(forKey: provider)
        } else {
            payload.keys[provider] = value
        }
        persist()
    }

    /// 彻底删掉本机的 Key 文件
    func removeAll() {
        payload = Payload()
        try? FileManager.default.removeItem(at: fileURL)
    }

    /// 配置文件路径，便于在界面上「在 Finder 中显示」或提示用户
    var filePath: String { fileURL.path }
}
