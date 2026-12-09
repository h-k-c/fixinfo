import Foundation

class PromptManager {
    static let shared = PromptManager()

    private let defaults = UserDefaults.standard

    private let fixPromptKey = "fixPrompt"
    private let polishPromptKey = "polishPrompt"

    // MARK: - 默认提示词

    static let defaultFixPrompt = """
    /no_think 你是母语级英文编辑。按上下文处理用户选中的文本：
    1. 修正拼写、语法、时态、单复数、冠词、介词搭配和标点错误。
    2. 遇到中文：整段是中文就译成自然、地道的美式英语；中英混排就把中文片段按上下文融进英文表达。要意译，不要逐字对应，避免中式英语。
    3. 保持原意、语气和作者身份，不增删信息。
    4. 只做纠错和翻译，不做修辞润色；不加解释，不加引号，不加「以下是修改后的内容」这类引导语。
    5. 直接输出处理后的纯文本，保留原有换行与分段。
    """

    static let defaultPolishPrompt = """
    /no_think 你是英语母语的资深编辑，帮人把文字改成本地人自然写出来的样子。
    1. 保留原意与信息量，不新增内容。
    2. 优先改掉生硬、直译、中式英语的地方：调整语序，换更自然的动词和搭配；能用原文的词就不换新词。
    3. 语气和正式程度跟着原文走：原文口语就保持口语，正式就保持正式。
    4. 中英混排时，把中文部分写成地道的英文。
    5. 只输出结果文本，不要解释、不要标注改动、不要加引号，保留原有分段。
    """

    /// 旧版内置提示词，用于把"用户从未改过、只是被旧默认值写进本地"的情况迁移到新默认值
    private static let legacyFixPrompt = "/no_think 你是一个严格的语言校对专家。请执行以下操作： 1. 纠正输入句子的语法、单词拼写及标点错误。 2. 如果句子中包含中文，请将其翻译并无缝融入英文句子。3. 保持原句意图。 4. 禁止进行额外的修辞润色，禁止输出任何解释。5. 直接输出修正后的纯文本。"

    private static let legacyPolishPrompt = "/no_think 你是一个母语级英语润色顾问。请执行以下操作：1. 在不改变原意的前提下，优化句子的结构和流利度，使其更地道。 2. 约束条件：最大限度地保留用户原句中的单词，仅在语序或必要连接处做调整。 3. 修正不自然的表达方式。 4. 禁止添加原句中没有的信息，禁止输出任何解释。 5. 直接输出优化后的纯文本。"

    var fixPrompt: String {
        get { defaults.string(forKey: fixPromptKey) ?? Self.defaultFixPrompt }
        set { defaults.set(newValue, forKey: fixPromptKey) }
    }

    var polishPrompt: String {
        get { defaults.string(forKey: polishPromptKey) ?? Self.defaultPolishPrompt }
        set { defaults.set(newValue, forKey: polishPromptKey) }
    }

    func resetToDefaults() {
        fixPrompt = Self.defaultFixPrompt
        polishPrompt = Self.defaultPolishPrompt
    }

    /// 用户没改过、只是被旧默认值落盘时，升级到新的默认提示词
    private func migrateLegacyDefaults() {
        if let stored = defaults.string(forKey: fixPromptKey),
           stored.trimmingCharacters(in: .whitespacesAndNewlines)
                == Self.legacyFixPrompt.trimmingCharacters(in: .whitespacesAndNewlines) {
            fixPrompt = Self.defaultFixPrompt
        }
        if let stored = defaults.string(forKey: polishPromptKey),
           stored.trimmingCharacters(in: .whitespacesAndNewlines)
                == Self.legacyPolishPrompt.trimmingCharacters(in: .whitespacesAndNewlines) {
            polishPrompt = Self.defaultPolishPrompt
        }
    }

    private init() {
        migrateLegacyDefaults()
    }
}
