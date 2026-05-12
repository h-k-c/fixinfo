import Foundation

enum APIError: LocalizedError {
    case invalidURL
    case noAPIKey
    case emptyModel
    case emptyBaseURL
    case invalidResponse
    case networkError(Error)
    case decodingError(Error)
    case apiError(String)
    case timeout
    case cancelled

    var errorDescription: String? {
        switch self {
        case .invalidURL:    return "接口地址无效，请检查设置中的 Base URL 是否正确"
        case .noAPIKey:      return "未填写 API Key，请前往设置页面配置后重试"
        case .emptyModel:    return "未填写模型名称，请在设置中配置 Model"
        case .emptyBaseURL:  return "未填写接口地址，请在设置中配置 Base URL"
        case .invalidResponse: return "收到异常响应，请确认模型名称是否正确"
        case .networkError:  return "网络请求失败，请检查网络连接或代理设置"
        case .decodingError: return "响应解析失败，请确认接口地址与所选服务商一致"
        case .apiError(let msg): return msg
        case .timeout:       return "请求超时，请检查网络后重试"
        case .cancelled:     return ""
        }
    }
}

class APIClient {
    static let shared = APIClient()
    private var currentTask: URLSessionDataTask?
    private init() {}

    func cancel() {
        currentTask?.cancel()
        currentTask = nil
    }

    // MARK: - 主入口：发送前统一校验

    func processText(text: String, systemPrompt: String, completion: @escaping (Result<String, APIError>) -> Void) {
        let provider = SettingsManager.shared.provider

        if provider.requiresAPIKey && SettingsManager.shared.apiKey.isEmpty {
            completion(.failure(.noAPIKey)); return
        }
        let model   = SettingsManager.shared.model.trimmingCharacters(in: .whitespacesAndNewlines)
        let baseURL = SettingsManager.shared.baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !model.isEmpty   else { completion(.failure(.emptyModel));   return }
        guard !baseURL.isEmpty else { completion(.failure(.emptyBaseURL)); return }

        if provider == .anthropic {
            processAnthropic(text: text, systemPrompt: systemPrompt, completion: completion)
        } else {
            processOpenAICompatible(text: text, systemPrompt: systemPrompt, completion: completion)
        }
    }

    // MARK: - 连接测试（使用当前 UI 中的参数，不依赖 SettingsManager）

    func testConnection(
        provider: APIProvider,
        baseURL: String,
        apiKey: String,
        model: String,
        completion: @escaping (Result<String, APIError>) -> Void
    ) {
        let trimmedBase  = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedModel = model.trimmingCharacters(in: .whitespacesAndNewlines)

        if provider.requiresAPIKey && apiKey.isEmpty {
            completion(.failure(.noAPIKey)); return
        }
        guard !trimmedModel.isEmpty   else { completion(.failure(.emptyModel));   return }
        guard !trimmedBase.isEmpty    else { completion(.failure(.emptyBaseURL)); return }

        let endpoint = (provider == .anthropic) ? "/messages" : "/chat/completions"
        guard let url = URL(string: "\(trimmedBase)\(endpoint)") else {
            completion(.failure(.invalidURL)); return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 12
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any]
        if provider == .anthropic {
            request.setValue(apiKey,       forHTTPHeaderField: "x-api-key")
            request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
            body = ["model": trimmedModel, "max_tokens": 1,
                    "messages": [["role": "user", "content": "hi"]]]
        } else {
            let key = provider.requiresAPIKey ? apiKey : "local"
            if provider.usesApiKeyHeader {
                request.setValue(key, forHTTPHeaderField: "api-key")
            } else {
                request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
            }
            body = ["model": trimmedModel,
                    "messages": [["role": "user", "content": "hi"]]]
        }
        guard let httpBody = try? JSONSerialization.data(withJSONObject: body) else {
            completion(.failure(.decodingError(NSError()))); return
        }
        request.httpBody = httpBody

        // 使用独立 task，不影响 currentTask
        URLSession.shared.dataTask(with: request) { data, _, error in
            DispatchQueue.main.async {
                if let error = error {
                    let code = (error as NSError).code
                    if code == NSURLErrorCancelled    { return }
                    if code == NSURLErrorTimedOut     { completion(.failure(.timeout)); return }
                    completion(.failure(.networkError(error))); return
                }
                guard let data = data,
                      let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                    completion(.failure(.invalidResponse)); return
                }
                if let errObj = json["error"] as? [String: Any],
                   let msg = errObj["message"] as? String {
                    completion(.failure(.apiError(msg))); return
                }
                completion(.success("连接成功"))
            }
        }.resume()
    }

    // MARK: - OpenAI 兼容接口（含一次重试）

    private func processOpenAICompatible(
        text: String,
        systemPrompt: String,
        retries: Int = 1,
        completion: @escaping (Result<String, APIError>) -> Void
    ) {
        let provider = SettingsManager.shared.provider
        guard let url = URL(string: "\(SettingsManager.shared.baseURL)/chat/completions") else {
            completion(.failure(.invalidURL)); return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let apiKey = provider.requiresAPIKey ? SettingsManager.shared.apiKey : "local"
        if provider.usesApiKeyHeader {
            request.setValue(apiKey, forHTTPHeaderField: "api-key")
        } else {
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }

        let body: [String: Any] = [
            "model": SettingsManager.shared.model,
            "messages": [
                ["role": "system", "content": systemPrompt],
                ["role": "user",   "content": text]
            ]
        ]
        guard let httpBody = try? JSONSerialization.data(withJSONObject: body) else {
            completion(.failure(.decodingError(NSError()))); return
        }
        request.httpBody = httpBody

        currentTask = URLSession.shared.dataTask(with: request) { [weak self] data, _, error in
            // 网络抖动自动重试一次
            if retries > 0, let error = error {
                let code = (error as NSError).code
                if code == NSURLErrorTimedOut || code == NSURLErrorNetworkConnectionLost {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        self?.processOpenAICompatible(text: text, systemPrompt: systemPrompt,
                                                      retries: retries - 1, completion: completion)
                    }
                    return
                }
            }
            self?.handleOpenAIResponse(data: data, error: error, completion: completion)
        }
        currentTask?.resume()
    }

    // MARK: - Anthropic Messages API（含一次重试）

    private func processAnthropic(
        text: String,
        systemPrompt: String,
        retries: Int = 1,
        completion: @escaping (Result<String, APIError>) -> Void
    ) {
        guard let url = URL(string: "\(SettingsManager.shared.baseURL)/messages") else {
            completion(.failure(.invalidURL)); return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(SettingsManager.shared.apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01",                 forHTTPHeaderField: "anthropic-version")

        let body: [String: Any] = [
            "model":      SettingsManager.shared.model,
            "max_tokens": 4096,
            "system":     systemPrompt,
            "messages":   [["role": "user", "content": text]]
        ]
        guard let httpBody = try? JSONSerialization.data(withJSONObject: body) else {
            completion(.failure(.decodingError(NSError()))); return
        }
        request.httpBody = httpBody

        currentTask = URLSession.shared.dataTask(with: request) { [weak self] data, _, error in
            if retries > 0, let error = error {
                let code = (error as NSError).code
                if code == NSURLErrorTimedOut || code == NSURLErrorNetworkConnectionLost {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        self?.processAnthropic(text: text, systemPrompt: systemPrompt,
                                               retries: retries - 1, completion: completion)
                    }
                    return
                }
            }
            self?.handleAnthropicResponse(data: data, error: error, completion: completion)
        }
        currentTask?.resume()
    }

    // MARK: - 响应解析：OpenAI 格式

    private func handleOpenAIResponse(data: Data?, error: Error?,
                                      completion: (Result<String, APIError>) -> Void) {
        if let error = error {
            let code = (error as NSError).code
            if code == NSURLErrorCancelled { completion(.failure(.cancelled)) }
            else if code == NSURLErrorTimedOut { completion(.failure(.timeout)) }
            else { completion(.failure(.networkError(error))) }
            return
        }
        guard let data = data else { completion(.failure(.invalidResponse)); return }

        do {
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                completion(.failure(.invalidResponse)); return
            }
            if let errObj  = json["error"] as? [String: Any],
               let message = errObj["message"] as? String {
                completion(.failure(.apiError(message))); return
            }
            if let choices = json["choices"] as? [[String: Any]],
               let first   = choices.first,
               let msg     = first["message"] as? [String: Any] {
                // 优先读 content，MiMo 等推理模型会把内容放在 reasoning_content
                let content = msg["content"] as? String ?? ""
                let reasoning = msg["reasoning_content"] as? String ?? ""
                let text = content.isEmpty ? reasoning : content
                if !text.isEmpty {
                    completion(.success(cleanContent(text)))
                } else {
                    completion(.failure(.invalidResponse))
                }
            } else {
                completion(.failure(.invalidResponse))
            }
        } catch {
            completion(.failure(.decodingError(error)))
        }
    }

    // MARK: - 响应解析：Anthropic 格式

    private func handleAnthropicResponse(data: Data?, error: Error?,
                                         completion: (Result<String, APIError>) -> Void) {
        if let error = error {
            let code = (error as NSError).code
            if code == NSURLErrorCancelled { completion(.failure(.cancelled)) }
            else if code == NSURLErrorTimedOut { completion(.failure(.timeout)) }
            else { completion(.failure(.networkError(error))) }
            return
        }
        guard let data = data else { completion(.failure(.invalidResponse)); return }

        do {
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                completion(.failure(.invalidResponse)); return
            }
            if let errObj  = json["error"] as? [String: Any],
               let message = errObj["message"] as? String {
                completion(.failure(.apiError(message))); return
            }
            if let contentArr = json["content"] as? [[String: Any]],
               let first      = contentArr.first(where: { $0["type"] as? String == "text" }),
               let text       = first["text"] as? String {
                completion(.success(cleanContent(text)))
            } else {
                completion(.failure(.invalidResponse))
            }
        } catch {
            completion(.failure(.decodingError(error)))
        }
    }

    // MARK: - 清理思维链标签（DeepSeek-R1 / Qwen 等）

    private func cleanContent(_ content: String) -> String {
        content
            .replacingOccurrences(of: "<think>[\\s\\S]*?</think>", with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
