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

    // MARK: - API Key（Keychain 存储，按 provider 分别保存，含旧版迁移）

    private func keychainAccount(for provider: APIProvider) -> String {
        "apiKey.\(provider.rawValue)"
    }

    /// 读取指定 provider 的 Key；没有就返回空字符串（绝不回落到别的 provider）
    func apiKey(for provider: APIProvider) -> String {
        let account = keychainAccount(for: provider)
        if let key = KeychainHelper.load(key: account), !key.isEmpty {
            return key
        }
        // 迁移：老版本只有一把全局 Key，归属到当时的 provider，之后清掉旧条目
        if provider == self.provider, let legacy = KeychainHelper.load(key: apiKeyKey), !legacy.isEmpty {
            KeychainHelper.save(key: account, value: legacy)
            KeychainHelper.delete(key: apiKeyKey)
            return legacy
        }
        // 再迁移：更老版本存在 UserDefaults 明文
        if provider == self.provider, let legacy = defaults.string(forKey: apiKeyKey), !legacy.isEmpty {
            KeychainHelper.save(key: account, value: legacy)
            defaults.removeObject(forKey: apiKeyKey)
            return legacy
        }
        return ""
    }

    func setAPIKey(_ value: String, for provider: APIProvider) {
        let account = keychainAccount(for: provider)
        if value.isEmpty {
            KeychainHelper.delete(key: account)
        } else {
            KeychainHelper.save(key: account, value: value)
        }
    }

    /// 当前 provider 的 Key
    var apiKey: String {
        get { apiKey(for: provider) }
        set { setAPIKey(newValue, for: provider) }
    }

    /// 清掉某个 provider 的所有本地配置（地址、模型、Key），恢复成首次安装的样子
    func resetConfig(for provider: APIProvider) {
        var configs = (defaults.dictionary(forKey: perProviderKey) as? [String: [String: String]]) ?? [:]
        configs.removeValue(forKey: provider.rawValue)
        defaults.set(configs, forKey: perProviderKey)
        setAPIKey("", for: provider)
        if self.provider == provider {
            defaults.removeObject(forKey: baseURLKey)
            defaults.removeObject(forKey: modelKey)
        }
    }

    // MARK: - 其他设置（UserDefaults）

    var launchAtLogin: Bool {
        get { defaults.bool(forKey: "launchAtLogin") }
        set { defaults.set(newValue, forKey: "launchAtLogin") }
    }

    var baseURL: String {
        get {
            if let v = defaults.string(forKey: baseURLKey), !v.isEmpty { return v }
            // 没有存过就回落到当前 provider 的默认值（Custom 为 ""，即首次为空）
            return provider.baseURL
        }
        set { defaults.set(newValue, forKey: baseURLKey) }
    }

    var model: String {
        get {
            if let v = defaults.string(forKey: modelKey), !v.isEmpty { return v }
            return provider.defaultModel
        }
        set { defaults.set(newValue, forKey: modelKey) }
    }

    var provider: APIProvider {
        get {
            if let raw = defaults.string(forKey: providerKey),
               let p = APIProvider(rawValue: raw) { return p }
            return .openAI
        }
        set {
            // 只记录选择，不动 baseURL/model —— 各 provider 的地址与模型由界面切换时各自装载，
            // 否则切一次 provider 就会把用户刚填的地址冲掉
            defaults.set(newValue.rawValue, forKey: providerKey)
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
