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
        case .ollama, .lmStudio: return false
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

    var hint: String {
        switch self {
        case .ollama:   return "需要本地运行 Ollama 服务（默认端口 11434）"
        case .lmStudio: return "需要在 LM Studio 中启动本地服务器（默认端口 1234）"
        case .custom:   return "兼容 OpenAI Chat Completions 接口的自定义端点"
        default:        return ""
        }
    }
}
