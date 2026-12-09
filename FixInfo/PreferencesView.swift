import SwiftUI
import AppKit
import ServiceManagement

// MARK: - 视觉样式常量
enum UIConstants {
    static let labelWidth: CGFloat = 80
    static let cornerRadius: CGFloat = 10
    static let accentGreyGreen = Color(red: 0.45, green: 0.55, blue: 0.52)
}

// MARK: - 保存状态
private enum SaveState: Equatable { case idle, saved }

// MARK: - 连接测试状态
private enum TestState: Equatable {
    case idle, testing, success, failure(String)
    static func == (lhs: TestState, rhs: TestState) -> Bool {
        switch (lhs, rhs) {
        case (.idle, .idle), (.testing, .testing), (.success, .success): return true
        case (.failure(let a), .failure(let b)): return a == b
        default: return false
        }
    }
}

// MARK: - 卡片外观
struct CardSurface: ViewModifier {
    var radius: CGFloat = 14

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(.ultraThinMaterial)
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.07), lineWidth: 0.8)
            )
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .shadow(color: .black.opacity(0.07), radius: 10, x: 0, y: 3)
    }
}

extension View {
    func cardSurface(radius: CGFloat = 14) -> some View {
        modifier(CardSurface(radius: radius))
    }
}

// MARK: - 磨砂玻璃背景
struct VisualEffectView: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .hudWindow
    var blending: NSVisualEffectView.BlendingMode = .behindWindow

    func makeNSView(context: Context) -> NSVisualEffectView {
        let v = NSVisualEffectView()
        v.material = material
        v.blendingMode = blending
        v.state = .active
        return v
    }
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blending
    }
}

struct PreferencesView: View {
    /// 内容高度变化时通知宿主窗口调整尺寸，避免底部留白 / 内容被裁
    var onPreferredHeightChange: ((CGFloat) -> Void)? = nil

    // API
    @State private var apiKey: String = SettingsManager.shared.apiKey
    @State private var baseURL: String = SettingsManager.shared.baseURL
    @State private var model: String = SettingsManager.shared.model
    @State private var selectedProvider: APIProvider = SettingsManager.shared.provider
    // Hotkeys
    @State private var fixHotkey: String = SettingsManager.shared.fixHotkey
    @State private var polishHotkey: String = SettingsManager.shared.polishHotkey
    // Prompts
    @State private var fixPrompt: String = PromptManager.shared.fixPrompt
    @State private var polishPrompt: String = PromptManager.shared.polishPrompt
    // UI state
    @State private var isRecordingFix = false
    @State private var isRecordingPolish = false
    @State private var selectedTab = 0
    @State private var launchAtLogin: Bool = SettingsManager.shared.launchAtLogin
    @State private var saveState: SaveState = .idle
    @State private var isDirty = false
    @State private var showResetConfirm = false
    @State private var showAdvancedPrompt = false
    @State private var testState: TestState = .idle
    @State private var hotkeyConflict: String? = nil
    // Custom 端点
    @State private var customProtocol: APIProtocol = SettingsManager.shared.customProtocol
    @State private var customAuthStyle: AuthStyle = SettingsManager.shared.customAuthStyle
    // 模型列表
    @State private var remoteModels: [String] = []
    @State private var isFetchingModels = false
    @State private var modelFetchError: String? = nil

    var body: some View {
        ZStack {
            VisualEffectView(material: .hudWindow, blending: .behindWindow)
                .ignoresSafeArea()

            // 在玻璃上加一层薄底，保证深色壁纸下文字依然可读
            Color(nsColor: .windowBackgroundColor)
                .opacity(0.55)
                .ignoresSafeArea()
                .allowsHitTesting(false)

            // 极淡的绿色斜向渐层，和 accent 呼应，同时让大块玻璃不至于死板
            LinearGradient(
                colors: [
                    UIConstants.accentGreyGreen.opacity(0.14),
                    Color.clear,
                    UIConstants.accentGreyGreen.opacity(0.06)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
            .allowsHitTesting(false)

            VStack(spacing: 0) {
                // ── Tab 导航 ──
                HStack(spacing: 2) {
                    TabButton(title: "API",     icon: "network",     isSelected: selectedTab == 0) { selectedTab = 0 }
                    TabButton(title: "Hotkeys", icon: "command",     isSelected: selectedTab == 1) { selectedTab = 1 }
                    TabButton(title: "Prompts", icon: "text.bubble", isSelected: selectedTab == 2) { selectedTab = 2 }
                }
                .padding(5)
                .background(.ultraThinMaterial)
                .cornerRadius(12)
                .padding(.top, 24)
                .padding(.horizontal, 24)

                // ── 内容区 ──
                Group {
                    if selectedTab == 0      { apiTab }
                    else if selectedTab == 1 { hotkeyTab }
                    else                     { promptTab }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .padding(.top, 8)

                // ── 底部保存栏（Hotkeys Tab 不需要）──
                if selectedTab != 1 {
                    HStack {
                        if isDirty {
                            HStack(spacing: 4) {
                                Circle().fill(Color.orange.opacity(0.7)).frame(width: 5, height: 5)
                                Text("有未保存的更改").font(.system(size: 11)).foregroundColor(.secondary)
                            }
                            .transition(.opacity.combined(with: .move(edge: .leading)))
                        } else if selectedTab == 0 {
                            Button {
                                showResetConfirm = true
                            } label: {
                                Text("恢复默认")
                                    .font(.system(size: 11))
                                    .foregroundColor(.secondary)
                            }
                            .buttonStyle(.plain)
                            .help("清空当前 Provider 的地址、模型与本机保存的 Key")
                        }
                        Spacer()
                        saveButton
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 18)
                    .padding(.top, 6)
                    .animation(.easeInOut(duration: 0.2), value: isDirty)
                }
            }
        }
        .frame(width: 480, height: preferredHeight)
        .animation(.spring(response: 0.3, dampingFraction: 0.8), value: selectedTab)
        .onAppear { notifyHeight() }
        .onChange(of: selectedTab) { _, _ in notifyHeight() }
        .onChange(of: selectedProvider) { _, _ in notifyHeight() }
        .alert("恢复 \(selectedProvider.rawValue) 的默认配置？", isPresented: $showResetConfirm) {
            Button("取消", role: .cancel) {}
            Button("恢复默认", role: .destructive) { resetCurrentProvider() }
        } message: {
            Text("会清空这个 Provider 在本机保存的地址、模型和 API Key。其他 Provider 的配置不受影响。")
        }
    }

    /// Custom 会多一行「接口协议 / 鉴权方式」
    private var preferredHeight: CGFloat {
        let extra: CGFloat = (selectedTab == 0 && selectedProvider == .custom) ? 46 : 0
        return 458 + extra
    }

    private func notifyHeight() {
        onPreferredHeightChange?(preferredHeight)
    }

    // MARK: - 保存按钮

    @ViewBuilder
    private var saveButton: some View {
        Button(action: saveSettings) {
            HStack(spacing: 5) {
                if saveState == .saved {
                    Image(systemName: "checkmark").font(.system(size: 11, weight: .bold))
                    Text("已保存").font(.system(size: 13, weight: .medium))
                } else {
                    Image(systemName: "square.and.arrow.down").font(.system(size: 11))
                    Text("保存").font(.system(size: 13, weight: .medium))
                }
            }
            .foregroundColor(saveState == .saved ? UIConstants.accentGreyGreen : .white)
            .padding(.horizontal, 18).padding(.vertical, 7)
            .background(
                saveState == .saved
                    ? UIConstants.accentGreyGreen.opacity(0.12)
                    : (isDirty ? UIConstants.accentGreyGreen : UIConstants.accentGreyGreen.opacity(0.5))
            )
            .cornerRadius(8)
            .overlay(RoundedRectangle(cornerRadius: 8)
                .stroke(saveState == .saved ? UIConstants.accentGreyGreen.opacity(0.4) : Color.clear, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .animation(.easeInOut(duration: 0.2), value: saveState)
        .animation(.easeInOut(duration: 0.2), value: isDirty)
    }

    // MARK: - 统一保存逻辑

    private func saveSettings() {
        SettingsManager.shared.provider = selectedProvider
        SettingsManager.shared.saveConfig(model: model, baseURL: baseURL, for: selectedProvider)
        SettingsManager.shared.apiKey   = apiKey
        SettingsManager.shared.baseURL  = baseURL
        SettingsManager.shared.model    = model
        PromptManager.shared.fixPrompt    = fixPrompt
        PromptManager.shared.polishPrompt = polishPrompt
        SettingsManager.shared.customProtocol  = customProtocol
        SettingsManager.shared.customAuthStyle = customAuthStyle
        isDirty = false
        withAnimation { saveState = .saved }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            withAnimation { saveState = .idle }
        }
    }

    /// 把一个 Provider 恢复成"新装机"状态：地址/模型回落到默认（Custom 即空），Key 清空
    private func resetCurrentProvider() {
        let target = selectedProvider
        SettingsManager.shared.provider = target
        SettingsManager.shared.resetConfig(for: target)
        apiKey = ""
        baseURL = target.baseURL
        model   = target.defaultModel
        testState = .idle
        remoteModels = []
        modelFetchError = nil
        isDirty = false
        withAnimation { saveState = .idle }
    }

    // MARK: - API Tab

    private var apiTab: some View {
        VStack(spacing: 8) {
            VStack(spacing: 0) {
                FieldRow(label: "Provider") {
                    HStack(spacing: 8) {
                        Picker("", selection: $selectedProvider) {
                            ForEach(APIProvider.allCases) { Text($0.rawValue).tag($0) }
                        }
                        .labelsHidden().frame(width: 160)
                        .onChange(of: selectedProvider) { oldValue, newValue in
                            SettingsManager.shared.saveConfig(model: model, baseURL: baseURL, for: oldValue)
                            if let saved = SettingsManager.shared.savedConfig(for: newValue) {
                                model = saved.model; baseURL = saved.baseURL
                            } else {
                                // 该 provider 从没配过：回到它自己的默认值，Custom 就是全空
                                model = newValue.defaultModel; baseURL = newValue.baseURL
                            }
                            // Key 也按 provider 各自装载，不再串用上一家的 Key
                            apiKey = SettingsManager.shared.apiKey(for: newValue)
                            testState = .idle
                            isDirty = true
                            remoteModels = []
                            modelFetchError = nil
                        }
                        if selectedProvider.isLocal {
                            Text("LOCAL")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(UIConstants.accentGreyGreen)
                                .padding(.horizontal, 5).padding(.vertical, 2)
                                .background(UIConstants.accentGreyGreen.opacity(0.12))
                                .cornerRadius(4)
                        }
                    }
                }

                    if selectedProvider.requiresAPIKey || selectedProvider == .custom {
                        Divider().padding(.leading, 100)
                        FieldRow(label: "API Key") {
                            SecureField(selectedProvider == .custom ? "可留空（网关免鉴权时）" : "必填",
                                        text: $apiKey)
                                .textFieldStyle(.plain)
                                .onChange(of: apiKey) { _, _ in isDirty = true; testState = .idle }
                        }
                    }

                    Divider().padding(.leading, 100)
                    FieldRow(label: "Base URL") {
                        TextField(selectedProvider == .custom ? "https://your-gateway.com/v1" : "Endpoint",
                                  text: $baseURL)
                            .textFieldStyle(.plain)
                            .onChange(of: baseURL) { _, _ in
                                isDirty = true; testState = .idle
                                remoteModels = []; modelFetchError = nil
                            }
                    }

                    Divider().padding(.leading, 100)
                    FieldRow(label: "Model") {
                        HStack(spacing: 8) {
                            TextField(selectedProvider == .custom ? "如 gpt-4o-mini / deepseek-chat" : "模型名称",
                                      text: $model)
                                .textFieldStyle(.plain)
                                .onChange(of: model) { _, _ in isDirty = true; testState = .idle }

                            modelFetchControl
                        }
                    }

                // Custom 端点额外暴露协议与鉴权方式，否则很多网关根本连不上
                if selectedProvider == .custom {
                    Divider().padding(.leading, 100)
                    FieldRow(label: "接口协议") {
                        HStack(spacing: 8) {
                            Picker("", selection: $customProtocol) {
                                ForEach(APIProtocol.allCases) { Text($0.rawValue).tag($0) }
                            }
                            .labelsHidden().frame(width: 160)

                            Picker("", selection: $customAuthStyle) {
                                ForEach(AuthStyle.allCases) { Text($0.rawValue).tag($0) }
                            }
                            .labelsHidden().frame(width: 110)

                            Spacer(minLength: 0)
                        }
                        .onChange(of: customProtocol) { _, _ in isDirty = true; testState = .idle }
                        .onChange(of: customAuthStyle) { _, _ in isDirty = true; testState = .idle }
                    }
                }

                Divider().padding(.leading, 100)
                FieldRow(label: "Launch") {
                    Toggle("开机自启", isOn: $launchAtLogin)
                        .toggleStyle(.switch)
                        .onChange(of: launchAtLogin) { _, n in AppDelegate.setLaunchAtLogin(n) }
                }

                Divider().padding(.leading, 100)
                // 连接测试行（嵌入卡片，与其他字段对齐）
                HStack(spacing: 12) {
                    Button(action: runConnectionTest) {
                        HStack(spacing: 5) {
                            if testState == .testing {
                                ProgressView().scaleEffect(0.72).frame(width: 12, height: 12)
                            } else {
                                Image(systemName: "antenna.radiowaves.left.and.right")
                                    .font(.system(size: 11, weight: .medium))
                            }
                            Text(testState == .testing ? "测试中…" : "测试连接")
                                .font(.system(size: 12, weight: .medium))
                        }
                        .foregroundColor(testButtonForeground)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(testButtonBackground)
                        .cornerRadius(7)
                        .overlay(RoundedRectangle(cornerRadius: 7)
                            .stroke(testButtonBorder, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .disabled(testState == .testing)

                    switch testState {
                    case .success:
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 13)).foregroundColor(.green)
                            Text("连接成功")
                                .font(.system(size: 12, weight: .medium)).foregroundColor(.green)
                        }
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                    case .failure(let msg):
                        HStack(alignment: .top, spacing: 4) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 13)).foregroundColor(.red)
                                .padding(.top, 1)
                            Text(msg)
                                .font(.system(size: 11))
                                .foregroundColor(.red.opacity(0.85))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .transition(.opacity.combined(with: .scale(scale: 0.9)))
                    default:
                        EmptyView()
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 11)
                .frame(minHeight: 44)
                .animation(.spring(response: 0.3, dampingFraction: 0.8), value: testState)
            }
            .cardSurface()
            .padding(.horizontal, 24)
            .padding(.top, 8)

            // Provider 提示 + 恢复默认配置
            HStack(alignment: .top, spacing: 6) {
                if !selectedProvider.hint.isEmpty {
                    Image(systemName: selectedProvider.isLocal ? "laptopcomputer" : "info.circle")
                        .font(.system(size: 11)).foregroundColor(UIConstants.accentGreyGreen)
                    Text(selectedProvider.hint)
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                Spacer()
                let isModified = model != selectedProvider.defaultModel
                    || (!selectedProvider.isLocal && !selectedProvider.baseURL.isEmpty && baseURL != selectedProvider.baseURL)
                if isModified {
                    Button(action: {
                        withAnimation(.spring(response: 0.25)) {
                            model   = selectedProvider.defaultModel
                            baseURL = selectedProvider.baseURL
                        }
                        isDirty = true
                        testState = .idle
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.counterclockwise")
                                .font(.system(size: 10, weight: .medium))
                            Text("恢复默认配置")
                                .font(.system(size: 11))
                        }
                        .foregroundColor(UIConstants.accentGreyGreen)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(UIConstants.accentGreyGreen.opacity(0.08))
                        .cornerRadius(5)
                        .overlay(RoundedRectangle(cornerRadius: 5)
                            .stroke(UIConstants.accentGreyGreen.opacity(0.25), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .transition(.opacity.combined(with: .scale(scale: 0.9, anchor: .trailing)))
                }
            }
            .animation(.spring(response: 0.25), value: model)
            .animation(.spring(response: 0.25), value: baseURL)
            .padding(.horizontal, 30)
        }
    }

    private var testButtonForeground: Color {
        switch testState {
        case .success: return .green
        case .failure: return .red
        default:       return UIConstants.accentGreyGreen
        }
    }
    private var testButtonBackground: Color {
        switch testState {
        case .success: return Color.green.opacity(0.08)
        case .failure: return Color.red.opacity(0.06)
        default:       return UIConstants.accentGreyGreen.opacity(0.08)
        }
    }
    private var testButtonBorder: Color {
        switch testState {
        case .success: return Color.green.opacity(0.4)
        case .failure: return Color.red.opacity(0.3)
        default:       return UIConstants.accentGreyGreen.opacity(0.35)
        }
    }

    // MARK: - 模型列表

    @ViewBuilder
    private var modelFetchControl: some View {
        if isFetchingModels {
            ProgressView().scaleEffect(0.55).frame(width: 16, height: 16)
        } else if remoteModels.isEmpty {
            Button(action: fetchModels) {
                Text("获取模型")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(UIConstants.accentGreyGreen)
                    .padding(.horizontal, 9).padding(.vertical, 4)
                    .background(UIConstants.accentGreyGreen.opacity(0.08))
                    .cornerRadius(6)
                    .overlay(RoundedRectangle(cornerRadius: 6)
                        .stroke(UIConstants.accentGreyGreen.opacity(0.25), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .help(modelFetchError ?? "从接口的 /models 拉取可用模型")
        } else {
            Menu {
                ForEach(remoteModels, id: \.self) { name in
                    Button(name) {
                        model = name
                        isDirty = true
                        testState = .idle
                    }
                }
                Divider()
                Button("重新获取") { fetchModels() }
            } label: {
                Text("\(remoteModels.count) 个模型")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(UIConstants.accentGreyGreen)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
        }
    }

    private func fetchModels() {
        guard !isFetchingModels else { return }
        isFetchingModels = true
        modelFetchError = nil

        APIClient.shared.fetchModels(
            provider: selectedProvider,
            baseURL: baseURL,
            apiKey: apiKey,
            authStyle: resolvedAuthStyle,
            apiProtocol: resolvedProtocol
        ) { result in
            isFetchingModels = false
            switch result {
            case .success(let models):
                remoteModels = models
                if !models.contains(model), let first = models.first {
                    model = first
                    isDirty = true
                }
            case .failure(let error):
                remoteModels = []
                modelFetchError = error.localizedDescription
                testState = .failure(error.localizedDescription)
            }
        }
    }

    /// UI 里当前选择对应的鉴权方式 / 协议（尚未保存也生效）
    private var resolvedAuthStyle: AuthStyle {
        selectedProvider == .custom ? customAuthStyle : selectedProvider.defaultAuthStyle
    }

    private var resolvedProtocol: APIProtocol {
        selectedProvider == .custom ? customProtocol
                                   : (selectedProvider == .anthropic ? .anthropic : .openAI)
    }

    private func runConnectionTest() {
        testState = .testing
        APIClient.shared.testConnection(
            provider: selectedProvider,
            baseURL: baseURL,
            apiKey: apiKey,
            model: model,
            authStyle: resolvedAuthStyle,
            apiProtocol: resolvedProtocol
        ) { result in
            withAnimation {
                switch result {
                case .success:       testState = .success
                case .failure(let e): testState = .failure(e.localizedDescription)
                }
            }
        }
    }

    // MARK: - Hotkey Tab

    private var hotkeyTab: some View {
        VStack(spacing: 8) {
            VStack(spacing: 0) {
                FieldRow(label: "Fix") {
                    HotkeyRecorderView(hotkey: $fixHotkey, isRecording: $isRecordingFix) { newHotkey in
                        if newHotkey == polishHotkey {
                            fixHotkey = SettingsManager.shared.fixHotkey   // 还原
                            hotkeyConflict = "Fix 与 Polish 快捷键不能相同，已还原"
                        } else {
                            hotkeyConflict = nil
                            SettingsManager.shared.fixHotkey = newHotkey
                        }
                    }
                }
                Divider().padding(.leading, 100)
                FieldRow(label: "Polish") {
                    HotkeyRecorderView(hotkey: $polishHotkey, isRecording: $isRecordingPolish) { newHotkey in
                        if newHotkey == fixHotkey {
                            polishHotkey = SettingsManager.shared.polishHotkey  // 还原
                            hotkeyConflict = "Fix 与 Polish 快捷键不能相同，已还原"
                        } else {
                            hotkeyConflict = nil
                            SettingsManager.shared.polishHotkey = newHotkey
                        }
                    }
                }
            }
            .cardSurface()
            .padding(.horizontal, 24)
            .padding(.top, 16)

            // 冲突提示
            if let conflict = hotkeyConflict {
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 11)).foregroundColor(.orange)
                    Text(conflict).font(.system(size: 11)).foregroundColor(.secondary)
                    Spacer()
                }
                .padding(.horizontal, 30)
                .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: hotkeyConflict)
    }

    // MARK: - Prompt Tab

    private var promptTab: some View {
        ScrollView {
            VStack(spacing: 12) {
                // 两个模式各自说明做什么，普通用户看到这里就够了
                modeSummary(
                    icon: "checkmark.circle",
                    title: "⌘L 修正",
                    tint: UIConstants.accentGreyGreen,
                    detail: "改语法、拼写、标点；中文会按语境转成自然英文，不是逐字直译"
                )
                modeSummary(
                    icon: "sparkles",
                    title: "⌘P 润色",
                    tint: Color(red: 0.48, green: 0.42, blue: 0.92),
                    detail: "保留原意，把生硬、中式英语的说法改成本地人的表达"
                )

                // 高级：默认收起，避免用户瞎改
                VStack(spacing: 0) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) { showAdvancedPrompt.toggle() }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "gearshape.2")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundColor(.secondary)
                            Text("高级：自定义提示词")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundColor(.secondary)
                            Spacer()
                            Image(systemName: showAdvancedPrompt ? "chevron.up" : "chevron.down")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundColor(.secondary.opacity(0.7))
                        }
                        .padding(.horizontal, 12).padding(.vertical, 9)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if showAdvancedPrompt {
                        VStack(spacing: 12) {
                            PromptEditor(label: "Fix Prompt", icon: "checkmark.circle",
                                         description: "⌘L 使用的指令，改动会立即影响下一次修正",
                                         text: $fixPrompt, onChange: { isDirty = true })

                            PromptEditor(label: "Polish Prompt", icon: "sparkles",
                                         description: "⌘P 使用的指令，改动会立即影响下一次润色",
                                         text: $polishPrompt, onChange: { isDirty = true })

                            Button(action: {
                                PromptManager.shared.resetToDefaults()
                                fixPrompt    = PromptManager.shared.fixPrompt
                                polishPrompt = PromptManager.shared.polishPrompt
                                isDirty = false
                            }) {
                                HStack(spacing: 4) {
                                    Image(systemName: "arrow.counterclockwise").font(.system(size: 11))
                                    Text("恢复默认提示词").font(.system(size: 12))
                                }
                                .foregroundColor(.secondary)
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.horizontal, 12).padding(.bottom, 12).padding(.top, 2)
                    }
                }
                .cardSurface(radius: 12)
            }
            .padding(.horizontal, 24)
            .padding(.top, 14)
            .padding(.bottom, 8)
        }
    }

    private func modeSummary(icon: String, title: String, tint: Color, detail: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon).font(.system(size: 11, weight: .semibold))
                .foregroundColor(tint)
                .frame(width: 26, height: 26)
                .background(Circle().fill(tint.opacity(0.12)))

            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 12, weight: .semibold)).foregroundColor(.primary.opacity(0.85))
                Text(detail).font(.system(size: 10.5))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .cardSurface(radius: 12)
    }
}

// MARK: - FieldRow

struct FieldRow<Content: View>: View {
    let label: String
    let content: Content
    init(label: String, @ViewBuilder content: () -> Content) {
        self.label = label; self.content = content()
    }
    var body: some View {
        HStack(spacing: 0) {
            Text(label).font(.system(size: 13)).foregroundColor(.secondary)
                .frame(width: 90, alignment: .trailing).padding(.trailing, 16)
            content
            Spacer()
        }
        .padding(.horizontal, 16)
        .frame(height: 44)
    }
}

// MARK: - TabButton

struct TabButton: View {
    let title: String
    let icon: String
    let isSelected: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 11))
                Text(title).font(.system(size: 12, weight: isSelected ? .semibold : .regular))
            }
            .padding(.horizontal, 16).padding(.vertical, 7)
            .background(isSelected ? UIConstants.accentGreyGreen : Color.clear)
            .foregroundColor(isSelected ? .white : .primary.opacity(0.6))
            .cornerRadius(8)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - PromptEditor

struct PromptEditor: View {
    let label: String
    let icon: String
    let description: String
    @Binding var text: String
    var onChange: (() -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 11, weight: .semibold))
                    .foregroundColor(UIConstants.accentGreyGreen)
                Text(label).font(.system(size: 12, weight: .semibold)).foregroundColor(.primary.opacity(0.8))
                Spacer()
                Text("\(text.count) 字符").font(.system(size: 10)).foregroundColor(.secondary.opacity(0.6))
                    .monospacedDigit()
            }
            .padding(.horizontal, 12).padding(.top, 10).padding(.bottom, 3)

            Text(description).font(.system(size: 10)).foregroundColor(.secondary.opacity(0.65))
                .padding(.horizontal, 12).padding(.bottom, 8)

            Divider()

            TextEditor(text: $text)
                .font(.system(size: 12, design: .monospaced))
                .scrollContentBackground(.hidden)
                .padding(.horizontal, 8).padding(.vertical, 6)
                .frame(height: 96)
                .onChange(of: text) { _, _ in onChange?() }
        }
        .cardSurface(radius: 12)
    }
}

// MARK: - HotkeyRecorderView

struct HotkeyRecorderView: View {
    @Binding var hotkey: String
    @Binding var isRecording: Bool
    var onRecorded: (String) -> Void
    @State private var eventMonitor: Any?
    @State private var invalidAttempt = false

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                // 只读展示区
                Text(hotkey)
                    .font(.system(.body, design: .monospaced))
                    .foregroundColor(isRecording ? .secondary : .primary)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(.ultraThinMaterial)
                    .cornerRadius(6)

                // 录制按钮 / 录制中状态
                if isRecording {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(invalidAttempt ? Color.red : Color.orange)
                            .frame(width: 6, height: 6)
                        Text(invalidAttempt ? "需包含 ⌘ 或 ⌃" : "按下新快捷键…")
                            .font(.system(size: 12))
                            .foregroundColor(invalidAttempt ? .red : .orange)
                    }
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background((invalidAttempt ? Color.red : Color.orange).opacity(0.08))
                    .cornerRadius(6)
                    .overlay(RoundedRectangle(cornerRadius: 6)
                        .stroke((invalidAttempt ? Color.red : Color.orange).opacity(0.3), lineWidth: 1))
                    .onTapGesture { isRecording = false; invalidAttempt = false }
                } else {
                    Button(action: { isRecording = true; invalidAttempt = false }) {
                        Text("录制")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundColor(UIConstants.accentGreyGreen)
                            .padding(.horizontal, 10).padding(.vertical, 4)
                            .background(UIConstants.accentGreyGreen.opacity(0.08))
                            .cornerRadius(6)
                            .overlay(RoundedRectangle(cornerRadius: 6)
                                .stroke(UIConstants.accentGreyGreen.opacity(0.3), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }

            // 提示文字：录制中始终显示，无效时变红
            if isRecording {
                Text(invalidAttempt ? "快捷键必须包含 ⌘（Command）或 ⌃（Control）修饰键" : "需要包含 ⌘ 或 ⌃ 修饰键，点击提示区域可取消")
                    .font(.system(size: 10))
                    .foregroundColor(invalidAttempt ? .red.opacity(0.8) : .secondary.opacity(0.7))
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.15), value: isRecording)
        .animation(.easeInOut(duration: 0.12), value: invalidAttempt)
        .onAppear {
            eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                guard self.isRecording else { return event }
                self.handleKeyEvent(event)
                return nil
            }
        }
        .onDisappear {
            if let m = eventMonitor { NSEvent.removeMonitor(m); eventMonitor = nil }
        }
    }

    private func handleKeyEvent(_ event: NSEvent) {
        let flags = event.modifierFlags
        let hasCmd  = flags.contains(.command)
        let hasCtrl = flags.contains(.control)

        // 无修饰键（或仅有 Shift/Option）：拒绝并给提示
        guard hasCmd || hasCtrl else {
            withAnimation { invalidAttempt = true }
            // 1.5s 后自动恢复提示文字
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                withAnimation { invalidAttempt = false }
            }
            return
        }

        var modifiers = ""
        if hasCmd               { modifiers += "⌘" }
        if flags.contains(.shift)   { modifiers += "⇧" }
        if flags.contains(.option)  { modifiers += "⌥" }
        if hasCtrl              { modifiers += "⌃" }
        let keyName = keyForCode(event.keyCode)
        guard !keyName.isEmpty else { return }
        invalidAttempt = false
        hotkey = modifiers + keyName
        onRecorded(hotkey)
        isRecording = false
    }

    // 与 HotkeyManager.keyMap 对齐（同步扩展的完整键码表）
    private func keyForCode(_ code: UInt16) -> String {
        let map: [UInt16: String] = [
            // 字母
            0: "A",  1: "S",  2: "D",  3: "F",  4: "H",  5: "G",
            6: "Z",  7: "X",  8: "C",  9: "V",  11: "B",
            12: "Q", 13: "W", 14: "E", 15: "R", 16: "Y",
            17: "T", 32: "U", 34: "I", 31: "O", 35: "P",
            37: "L", 38: "J", 40: "K", 45: "N", 46: "M",
            // 数字
            18: "1", 19: "2", 20: "3", 21: "4", 23: "5",
            22: "6", 26: "7", 28: "8", 25: "9", 29: "0",
            // 功能键
            122: "F1",  120: "F2",  99: "F3",  118: "F4",
            96: "F5",   97: "F6",   98: "F7",   100: "F8",
            101: "F9",  109: "F10", 103: "F11", 111: "F12",
            // 方向键
            123: "←", 124: "→", 125: "↓", 126: "↑",
            // 特殊键
            36: "⏎", 51: "⌫", 48: "⇥", 49: "␣",
            // 符号
            27: "-", 24: "=", 33: "[", 30: "]", 42: "\\",
            41: ";", 39: "'", 43: ",", 47: ".", 44: "/", 50: "`"
        ]
        return map[code] ?? ""
    }
}
