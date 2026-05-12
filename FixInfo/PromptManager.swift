import Foundation

class PromptManager {
    static let shared = PromptManager()
    
    private let defaults = UserDefaults.standard
    
    private let fixPromptKey = "fixPrompt"
    private let polishPromptKey = "polishPrompt"
    
    static let defaultFixPrompt = "/no_think 你是一个严格的语言校对专家。请执行以下操作： 1. 纠正输入句子的语法、单词拼写及标点错误。 2. 如果句子中包含中文，请将其翻译并无缝融入英文句子。3. 保持原句意图。 4. 禁止进行额外的修辞润色，禁止输出任何解释。5. 直接输出修正后的纯文本。"

    static let defaultPolishPrompt = "/no_think 你是一个母语级英语润色顾问。请执行以下操作：1. 在不改变原意的前提下，优化句子的结构和流利度，使其更地道。 2. 约束条件：最大限度地保留用户原句中的单词，仅在语序或必要连接处做调整。 3. 修正不自然的表达方式。 4. 禁止添加原句中没有的信息，禁止输出任何解释。 5. 直接输出优化后的纯文本。"
    
    var fixPrompt: String {
        get {
            defaults.string(forKey: fixPromptKey) ?? Self.defaultFixPrompt
        }
        set {
            defaults.set(newValue, forKey: fixPromptKey)
        }
    }
    
    var polishPrompt: String {
        get {
            defaults.string(forKey: polishPromptKey) ?? Self.defaultPolishPrompt
        }
        set {
            defaults.set(newValue, forKey: polishPromptKey)
        }
    }
    
    func resetToDefaults() {
        fixPrompt = Self.defaultFixPrompt
        polishPrompt = Self.defaultPolishPrompt
    }
    
    private init() {}
}
