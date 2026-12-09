import Foundation

enum APIProvider: String, CaseIterable, Identifiable {
    // 国内云端
    case qwen      = "通义千问"
    case deepseek  = "DeepSeek"
    case kimi      = "Kimi"
    case zhipu     = "智谱 AI"
    case mimo      = "小米 MiMo"
    // 国外云端
    case openAI    = "OpenAI"
    case anthropic = "Anthropic"
    // 本地
    case ollama    = "Ollama"
    case lmStudio  = "LM Studio"
    // 自定义
    case custom    = "Custom"

    var id: String { rawValue }

    var requiresAPIKey: Bool {
        switch self {
        case .ollama, .lmStudio, .custom: return false
        default: return true
        }
    }

    var isLocal: Bool {
        switch self {
        case .ollama, .lmStudio: return true
        default: return false
        }
    }

    var baseURL: String {
        switch self {
        case .qwen:      return "https://dashscope.aliyuncs.com/compatible-mode/v1"
        case .deepseek:  return "https://api.deepseek.com/v1"
        case .kimi:      return "https://api.moonshot.cn/v1"
        case .zhipu:     return "https://open.bigmodel.cn/api/paas/v4"
        case .mimo:      return "https://api.xiaomimimo.com/v1"
        case .openAI:    return "https://api.openai.com/v1"
        case .anthropic: return "https://api.anthropic.com/v1"
        case .ollama:    return "http://localhost:11434/v1"
        case .lmStudio:  return "http://localhost:1234/v1"
        case .custom:    return ""
        }
    }

    var defaultModel: String {
        switch self {
        case .qwen:      return "qwen-plus"
        case .deepseek:  return "deepseek-chat"
        case .kimi:      return "moonshot-v1-32k"
        case .zhipu:     return "glm-4-air"
        case .mimo:      return "mimo-v2.5-pro"
        case .openAI:    return "gpt-4o-mini"
        case .anthropic: return "claude-haiku-4-5-20251001"
        case .ollama:    return "qwen3:1.7b"
        case .lmStudio:  return "local-model"
        case .custom:    return ""
        }
    }

    /// true = 使用 "api-key: <key>" header；false = 使用 "Authorization: Bearer <key>"
    var usesApiKeyHeader: Bool {
        switch self {
        case .mimo: return true
        default:    return false
        }
    }

    /// 默认鉴权方式（Custom 由设置里的下拉决定）
    var defaultAuthStyle: AuthStyle {
        switch self {
        case .mimo:            return .apiKeyHeader
        case .ollama, .lmStudio: return .none
        case .custom:          return .bearer
        default:               return .bearer
        }
    }

    var hint: String {
        switch self {
        case .ollama:   return "需要本地运行 Ollama 服务（默认端口 11434）"
        case .lmStudio: return "需要在 LM Studio 中启动本地服务器（默认端口 1234）"
        case .custom:   return "兼容 OpenAI / Anthropic 协议，Key 可留空"
        default:        return ""
        }
    }
}

// MARK: - 鉴权方式

enum AuthStyle: String, CaseIterable, Identifiable {
    case bearer       = "Bearer"
    case apiKeyHeader = "api-key"
    case xApiKey      = "x-api-key"
    case none         = "无鉴权"

    var id: String { rawValue }

    /// 存进 UserDefaults 的稳定标识（不受显示文案影响）
    var storageValue: String {
        switch self {
        case .bearer:       return "bearer"
        case .apiKeyHeader: return "api-key"
        case .xApiKey:      return "x-api-key"
        case .none:         return "none"
        }
    }

    init(storageValue: String?) {
        switch storageValue {
        case "api-key": self = .apiKeyHeader
        case "x-api-key": self = .xApiKey
        case "none": self = .none
        default: self = .bearer
        }
    }
}

// MARK: - 接口协议

enum APIProtocol: String, CaseIterable, Identifiable {
    case openAI    = "OpenAI 兼容"
    case anthropic = "Anthropic 兼容"

    var id: String { rawValue }

    var storageValue: String {
        switch self {
        case .openAI:    return "openai"
        case .anthropic: return "anthropic"
        }
    }

    init(storageValue: String?) {
        self = storageValue == "anthropic" ? .anthropic : .openAI
    }
}
