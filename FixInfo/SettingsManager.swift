import Foundation

class SettingsManager {
    static let shared = SettingsManager()

    private let defaults = UserDefaults.standard

    private let apiKeyKey        = "apiKey"
    private let baseURLKey       = "baseURL"
    private let modelKey         = "model"
    private let providerKey      = "provider"
    private let fixHotkeyKey     = "fixHotkey"
    private let polishHotkeyKey  = "polishHotkey"
    private let perProviderKey   = "perProviderConfigs"

    // MARK: - API Key（Keychain 存储，含旧版 UserDefaults 迁移）

    var apiKey: String {
        get {
            // 优先从 Keychain 读取
            if let key = KeychainHelper.load(key: apiKeyKey) {
                return key
            }
            // 迁移：老版本存在 UserDefaults，迁移后删除明文
            if let legacy = defaults.string(forKey: apiKeyKey), !legacy.isEmpty {
                KeychainHelper.save(key: apiKeyKey, value: legacy)
                defaults.removeObject(forKey: apiKeyKey)
                return legacy
            }
            return ""
        }
        set {
            KeychainHelper.save(key: apiKeyKey, value: newValue)
        }
    }

    // MARK: - 其他设置（UserDefaults）

    var launchAtLogin: Bool {
        get { defaults.bool(forKey: "launchAtLogin") }
        set { defaults.set(newValue, forKey: "launchAtLogin") }
    }

    var baseURL: String {
        get { defaults.string(forKey: baseURLKey) ?? APIProvider.openAI.baseURL }
        set { defaults.set(newValue, forKey: baseURLKey) }
    }

    var model: String {
        get { defaults.string(forKey: modelKey) ?? APIProvider.openAI.defaultModel }
        set { defaults.set(newValue, forKey: modelKey) }
    }

    var provider: APIProvider {
        get {
            if let raw = defaults.string(forKey: providerKey),
               let p = APIProvider(rawValue: raw) { return p }
            return .openAI
        }
        set {
            defaults.set(newValue.rawValue, forKey: providerKey)
            if newValue != .custom {
                baseURL = newValue.baseURL
                model   = newValue.defaultModel
            }
        }
    }

    var fixHotkey: String {
        get { defaults.string(forKey: fixHotkeyKey) ?? "⌘L" }
        set { defaults.set(newValue, forKey: fixHotkeyKey) }
    }

    var polishHotkey: String {
        get { defaults.string(forKey: polishHotkeyKey) ?? "⌘P" }
        set { defaults.set(newValue, forKey: polishHotkeyKey) }
    }

    // MARK: - Custom 接口的协议与鉴权方式

    var customProtocol: APIProtocol {
        get { APIProtocol(storageValue: defaults.string(forKey: "customProtocol")) }
        set { defaults.set(newValue.storageValue, forKey: "customProtocol") }
    }

    var customAuthStyle: AuthStyle {
        get { AuthStyle(storageValue: defaults.string(forKey: "customAuthStyle")) }
        set { defaults.set(newValue.storageValue, forKey: "customAuthStyle") }
    }

    /// 当前 provider 实际使用的鉴权方式
    var resolvedAuthStyle: AuthStyle {
        provider == .custom ? customAuthStyle : provider.defaultAuthStyle
    }

    /// 当前 provider 实际使用的接口协议
    var resolvedProtocol: APIProtocol {
        provider == .custom ? customProtocol : (provider == .anthropic ? .anthropic : .openAI)
    }

    // MARK: - 按 provider 记住 model + baseURL

    func saveConfig(model: String, baseURL: String, for provider: APIProvider) {
        var configs = (defaults.dictionary(forKey: perProviderKey) as? [String: [String: String]]) ?? [:]
        configs[provider.rawValue] = ["model": model, "baseURL": baseURL]
        defaults.set(configs, forKey: perProviderKey)
    }

    func savedConfig(for provider: APIProvider) -> (model: String, baseURL: String)? {
        guard let configs = defaults.dictionary(forKey: perProviderKey) as? [String: [String: String]],
              let config  = configs[provider.rawValue],
              let model   = config["model"] else { return nil }
        return (model: model, baseURL: config["baseURL"] ?? provider.baseURL)
    }

    private init() {}
}
