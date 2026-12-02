import SwiftUI
import UIKit

@main
struct PyEditorApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            ContentView(model: model, runner: model.runner)
        }
    }
}

struct ContentView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var runner: Runner
    @Environment(\.scenePhase) private var scenePhase
    @State private var showSettings = false

    var body: some View {
        let settings = model.settings
        ZStack {
            // 上下の余白やキーボードの周りも、同じ色にする
            settings.color("bg").ignoresSafeArea()
            if runner.fullScreen {
                // 上下の余白も暗くする
                Color.black.opacity(Double(settings.dim) / 100).ignoresSafeArea()
            }
            GeometryReader { proxy in
                workspace(size: proxy.size)
            }
        }
        .foregroundColor(settings.color("fg"))
        .tint(settings.color("func"))
        .preferredColorScheme(settings.isDark ? .dark : .light)
        .sheet(isPresented: $showSettings, onDismiss: { model.releaseHint() }) {
            SettingsView(model: model)
                .preferredColorScheme(model.settings.isDark ? .dark : .light)
        }
        .sheet(isPresented: $runner.showPlots) {
            PlotsView(runner: runner)
                .preferredColorScheme(model.settings.isDark ? .dark : .light)
        }
        .fullScreenCover(isPresented: $model.showGuide) {
            NavigationStack {
                GuideView(model: model, onDone: { model.finishGuide() })
            }
            .preferredColorScheme(model.settings.isDark ? .dark : .light)
        }
        .onAppear { model.refresh() }
        .onChange(of: scenePhase) { phase in
            if phase == .active { model.updateLanguage(); model.refresh() } else { model.persist() }
        }
    }

    // 画面全体の配置。ゲーム画面(WebView)は消さずに、場所と大きさだけを変える
    private func workspace(size: CGSize) -> some View {
        let compact = size.width < 760          // iPhoneなどのせまい画面
        let short = size.height < 500           // 低い画面(iPhoneの横向き、キーボード表示中)
        let tiny = size.height < 260            // とても低いときは、タブを隠す
        let toolbarHeight: CGFloat = short ? 44 : 52
        let tabHeight: CGFloat = tiny ? 0 : (short ? 40 : 44)
        let top = toolbarHeight + tabHeight + 1
        // はばがせまいときは、キーボードで低くなっても横向きの配置にしない
        let landscape = size.width >= size.height && size.width >= 500
        // iPhoneを縦で使っていてキーボードが出ている間は、実行画面を一時的に隠して広く使う
        let typing = size.width < 500 && size.height < 500
        let panelShown = runner.showPanel && !typing
        let bodyHeight = max(size.height - top, 1)
        let ratio = CGFloat(model.settings.panelPercent) / 100
        let panelWidth = landscape ? size.width * ratio : size.width
        let panelHeight = landscape ? bodyHeight : bodyHeight * ratio
        let panelX = landscape ? size.width - panelWidth : 0
        let panelY = landscape ? top : top + bodyHeight - panelHeight
        let canvasHeight = panelHeight * 0.65
        // pygameの画面がないときは、黒い場所を出さずに、文字の出る場所だけにする
        let screenShown = runner.hasScreen
        let consoleHeight: CGFloat = screenShown ? panelHeight - canvasHeight
            : (landscape ? panelHeight : min(max(panelHeight * 0.4, 110), panelHeight))
        let shownHeight: CGFloat = screenShown || landscape ? panelHeight : consoleHeight
        let shownY: CGFloat = landscape ? top : top + bodyHeight - shownHeight
        let consoleY: CGFloat = shownY + shownHeight - consoleHeight
        let editorWidth = panelShown && landscape ? size.width - panelWidth : size.width
        let editorHeight = panelShown && !landscape ? bodyHeight - shownHeight : bodyHeight

        // ゲーム画面の大きさは、出していないときも同じにしておく
        let panelFrame = CGRect(x: panelX, y: panelY, width: panelWidth, height: canvasHeight)
        let fullFrame = CGRect(origin: .zero, size: size)
        let webFrame = runner.fullScreen ? fullFrame : panelFrame
        // 隠すときは、画面の外へ動かす
        let webShown = runner.fullScreen || (panelShown && screenShown)
        let hiddenShift: CGFloat = webShown ? 0 : size.width * 2
        let stopLeft = model.settings.stopCorner.hasSuffix("Left")
        let stopBottom = model.settings.stopCorner.hasPrefix("bottom")

        return ZStack(alignment: .topLeading) {
            VStack(spacing: 0) {
                toolbar(compact: compact, typing: typing).frame(height: toolbarHeight)
                TabBar(model: model).frame(height: tabHeight).clipped()
                model.settings.color("fg").opacity(0.18).frame(height: 1)
                EditorArea(model: model)
                    .frame(width: editorWidth, height: editorHeight)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            .background(model.settings.color("bg"))

            if panelShown {
                console
                    .frame(width: panelWidth, height: consoleHeight)
                    .position(x: panelX + panelWidth / 2, y: consoleY + consoleHeight / 2)
                model.settings.color("fg").opacity(0.18)
                    .frame(width: landscape ? 1 : panelWidth, height: landscape ? panelHeight : 1)
                    .position(x: landscape ? panelX : panelWidth / 2,
                              y: landscape ? panelY + panelHeight / 2 : shownY)
            }

            if runner.fullScreen {
                // 後ろのボタンを押せないようにする
                Color.black.opacity(Double(model.settings.dim) / 100)
            }

            RunnerView(runner: runner, generation: runner.generation)
                .frame(width: webFrame.width, height: webFrame.height)
                .position(x: webFrame.midX + hiddenShift, y: webFrame.midY)

            if runner.fullScreen {
                Button { runner.stop() } label: {
                    Image(systemName: "stop.fill")
                        .font(.title2)
                        .foregroundColor(model.settings.color("self"))
                        .frame(width: 48, height: 48)
                        .background(Circle().fill(Color.black.opacity(0.6)))
                }
                .position(x: stopLeft ? 32 : size.width - 32,
                          y: stopBottom ? size.height - 32 : 32)
            }
        }
        .onAppear { runner.setLayout(panel: panelFrame.size, app: size) }
        .onChange(of: [panelFrame.width, panelFrame.height, size.width, size.height]) { v in
            runner.setLayout(panel: CGSize(width: v[0], height: v[1]),
                             app: CGSize(width: v[2], height: v[3]))
        }
    }

    @ViewBuilder
    private func toolbar(compact: Bool, typing: Bool) -> some View {
        if compact {
            compactToolbar(typing: typing)
        } else {
            wideToolbar
        }
    }

    private var title: some View {
        VStack(spacing: 0) {
            Text(model.current.name).font(.headline).lineLimit(1)
            Text(statusText).font(.caption2).lineLimit(1)
                .foregroundColor(model.settings.color("comment"))
        }
    }

    // iPad用: すべてのボタンを並べる
    private var wideToolbar: some View {
        ZStack {
            title.padding(.horizontal, 272)

            HStack(spacing: 2) {
                icon("doc.badge.plus", L("新規", "New")) { model.newFile() }
                    .keyboardShortcut("n", modifiers: .command)
                icon("folder", L("開く", "Open")) { model.openFiles() }
                    .keyboardShortcut("o", modifiers: .command)
                icon("folder.badge.gearshape", L("作業フォルダ", "Work Folder")) { model.chooseFolder() }
                icon("magnifyingglass", L("検索と置換", "Find and Replace")) { model.editor.openFind() }
                    .keyboardShortcut("f", modifiers: .command)
                icon("square.and.arrow.down", L("保存", "Save")) { model.saveCurrent() }
                    .keyboardShortcut("s", modifiers: .command)
                icon("square.and.arrow.up", L("別名で保存", "Save As")) { model.saveCurrent(asNew: true) }
                    .keyboardShortcut("s", modifiers: [.command, .shift])
                Spacer()
                icon("sidebar.right", L("実行画面", "Output")) { togglePanel(typing: false) }
                icon("gearshape", L("設定", "Settings")) { openSettings() }
                runButton
            }
            .padding(.horizontal, 8)
        }
    }

    // iPhone用: よく使うボタンだけを出して、残りは「…」の中に入れる
    private func compactToolbar(typing: Bool) -> some View {
        HStack(spacing: 0) {
            title.frame(maxWidth: .infinity)
            icon("magnifyingglass", L("検索と置換", "Find and Replace"), width: 40) { model.editor.openFind() }
                .keyboardShortcut("f", modifiers: .command)
            icon("square.and.arrow.down", L("保存", "Save"), width: 40) { model.saveCurrent() }
                .keyboardShortcut("s", modifiers: .command)
            icon("rectangle.bottomthird.inset.filled", L("実行画面", "Output"), width: 40) {
                togglePanel(typing: typing)
            }
            Menu {
                Button { model.newFile() } label: { Label(L("新規ファイル", "New File"), systemImage: "doc.badge.plus") }
                Button { model.openFiles() } label: { Label(L("開く", "Open"), systemImage: "folder") }
                Button { model.chooseFolder() } label: {
                    Label(L("作業フォルダ", "Work Folder"), systemImage: "folder.badge.gearshape")
                }
                Button { model.saveCurrent(asNew: true) } label: {
                    Label(L("別名で保存", "Save As"), systemImage: "square.and.arrow.up")
                }
                Button { openSettings() } label: { Label(L("設定", "Settings"), systemImage: "gearshape") }
            } label: {
                Image(systemName: "ellipsis.circle").font(.title3)
                    .frame(width: 40, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(L("そのほかの操作", "More"))
            runButton
        }
        .padding(.horizontal, 6)
    }

    private func togglePanel(typing: Bool) {
        model.editor.hideCompletions()
        if typing {
            // キーボードのために隠れているので、閉じてから表示する
            model.editor.endEditing()
            runner.showPanel = true
        } else {
            runner.showPanel.toggle()
        }
    }

    private func openSettings() {
        model.editor.hideCompletions()
        model.editor.endEditing()
        showSettings = true
    }

    private var runButton: some View {
        let isPython = model.current.isPython
        let disabled = !runner.ready || (!runner.running && !isPython)
        return Button { model.runOrStop() } label: {
            Image(systemName: runner.running ? "stop.fill" : "play.fill")
                .font(.title2)
                .foregroundColor(model.settings.color(runner.running ? "self" : "string"))
                .frame(width: 48, height: 44)
                .contentShape(Rectangle())
        }
        .keyboardShortcut("r", modifiers: .command)
        .accessibilityLabel(runner.running ? L("停止", "Stop") : L("実行", "Run"))
        .disabled(disabled)
        .opacity(disabled ? 0.35 : 1)
    }

    private var statusText: String {
        if runner.failed { return L("読み込みに失敗しました", "Failed to load") }
        if !runner.ready { return L("準備中…", "Preparing...") }
        if runner.running { return L("実行中", "Running") }
        return model.current.isPython ? L("準備OK", "Ready") : L("実行できるのは .py だけです", "Only .py can run")
    }

    private func icon(_ name: String, _ label: String, width: CGFloat = 42,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: name).font(.title3).frame(width: width, height: 44)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(label)
    }

    private var console: some View {
        VStack(spacing: 0) {
            model.settings.color("fg").opacity(0.18).frame(height: 1)
            if runner.failed {
                Button { runner.reload() } label: {
                    Label(L("もう一度読み込む", "Try loading again"), systemImage: "arrow.clockwise")
                        .font(.subheadline)
                        .padding(.vertical, 6)
                }
            }
            if !runner.plots.isEmpty {
                Button { runner.showPlots = true } label: {
                    Label(L("グラフを見る(\(runner.plots.count)枚)", "Show charts (\(runner.plots.count))"),
                          systemImage: "chart.xyaxis.line")
                        .font(.subheadline)
                        .padding(.vertical, 6)
                }
            }
            ScrollViewReader { scroll in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(runner.output)
                            .font(.system(size: CGFloat(model.settings.consoleSize), design: .monospaced))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Color.clear.frame(height: 1).id("end")
                    }
                    .padding(10)
                }
                .onChange(of: runner.output) { _ in scroll.scrollTo("end", anchor: .bottom) }
            }
        }
    }
}

struct TabBar: View {
    @ObservedObject var model: AppModel

    var body: some View {
        ScrollViewReader { scroll in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 0) {
                    ForEach(model.tabs) { tab in
                        item(tab).id(tab.key)
                    }
                }
            }
            .background(Color.black.opacity(0.1))
            .onChange(of: model.activeKey) { key in scroll.scrollTo(key) }
        }
    }

    private func item(_ tab: EditorTab) -> some View {
        let active = tab.key == model.activeKey
        let settings = model.settings
        return HStack(spacing: 0) {
            Button { model.select(tab.key) } label: {
                Text((tab.isDirty ? "● " : "") + tab.name)
                    .font(.subheadline)
                    .lineLimit(1)
                    .padding(.leading, 14)
                    .frame(maxWidth: 220, maxHeight: .infinity)
                    .fixedSize(horizontal: true, vertical: false)
                    .contentShape(Rectangle())
            }
            Button { model.close(tab.key) } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .semibold))
                    .frame(width: 52)
                    .frame(maxHeight: .infinity)
                    // 「×」の線だけでなく、まわりの四角全体を押せるようにする
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(L("\(tab.name)を閉じる", "Close \(tab.name)"))
        }
        .buttonStyle(.plain)
        .foregroundColor(settings.color(active ? "fg" : "comment"))
        .background(active ? settings.color("bg") : Color.clear)
        .overlay(alignment: .top) {
            if active { settings.color("func").frame(height: 2) }
        }
        .overlay(alignment: .trailing) { settings.color("fg").opacity(0.18).frame(width: 1) }
    }
}

struct SettingsView: View {
    @ObservedObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                helpSection
                colorSection
                Section(L("保存", "Saving")) {
                    Toggle(L("実行するときに元のファイルへ保存する", "Save to the file when running"), isOn: $model.settings.saveOnRun)
                    Toggle(L("入力中も元のファイルへ自動で保存する", "Auto-save while typing"), isOn: $model.settings.autofile)
                }
                messageSection
                screenSection
                Section(L("エディタ", "Editor")) {
                    Picker(L("文字の大きさ", "Text size"), selection: $model.settings.size) {
                        ForEach([10, 12, 14, 16, 18, 20, 22, 24], id: \.self) { Text("\($0)").tag($0) }
                    }
                    Picker(L("字下げの空白の数", "Indent width"), selection: $model.settings.indentWidth) {
                        ForEach([2, 4, 8], id: \.self) { Text(L("\($0)個", "\($0) spaces")).tag($0) }
                    }
                    Toggle(L("行番号を表示する", "Show line numbers"), isOn: $model.settings.lineNumbers)
                    Toggle(L("かっこを重なりごとに色分けする", "Color brackets by depth"), isOn: $model.settings.rainbow)
                    Toggle(L("関数の名前を太字にする", "Bold function names"), isOn: $model.settings.boldFunctions)
                    Toggle(L("折り返した行も字下げをそろえる", "Indent wrapped lines"), isOn: $model.settings.wrapIndent)
                    Toggle(L("かっこ・引用符を自動で閉じる", "Auto-close brackets and quotes"), isOn: $model.settings.pair)
                    if UIDevice.current.userInterfaceIdiom == .phone {
                        Toggle(L("キーボードの上に記号ボタンを出す", "Symbol buttons above keyboard"), isOn: $model.settings.keyBar)
                    }
                }
                Section(L("入力補完", "Autocomplete")) {
                    Toggle(L("入力補完を使う", "Use autocomplete"), isOn: $model.settings.complete)
                    Picker(L("何文字目から候補を出すか", "Suggest after"), selection: $model.settings.min) {
                        ForEach([1, 2, 3, 4, 5], id: \.self) { Text(L("\($0)文字目", "\($0) letters")).tag($0) }
                    }
                    Toggle(L("「.」の直後にも候補を出す", "Suggest right after \".\""), isOn: $model.settings.dot)
                }
                deviceSection
                Section {
                    Button(L("すべての設定を初めの状態に戻す", "Reset all settings"), role: .destructive) {
                        model.settings = AppSettings()
                    }
                }
            }
            .id(model.langRevision)
            .navigationTitle(L("設定", "Settings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("完了", "Done")) { dismiss() }
                }
            }
        }
    }

    private var helpSection: some View {
        Section(L("言語と説明", "Language and help")) {
            LanguagePicker(model: model)
            NavigationLink {
                GuideView(model: model, onDone: nil)
            } label: {
                Label(L("操作説明", "How to use"), systemImage: "book")
            }
            NavigationLink {
                FolderManagerView(model: model)
            } label: {
                Label(L("作業フォルダーの管理", "Manage work folders"), systemImage: "folder.badge.gearshape")
            }
            NavigationLink {
                HintView(model: model, close: { dismiss() })
            } label: {
                Label(L("ヒント(書き方の一覧)", "Hints (code reference)"), systemImage: "lightbulb")
            }
        }
    }

    private var messageSection: some View {
        Section(L("開始・終了のお知らせ", "Start and finish messages")) {
            Toggle(L("実行を始めたことを表示する", "Show a message when starting"), isOn: $model.settings.startMessage)
            if model.settings.startMessage {
                Toggle(L("Pythonなどの版を表示する", "Show versions"), isOn: $model.settings.startVersions)
                Toggle(L("ファイル名を表示する", "Show file name"), isOn: $model.settings.startName)
                Toggle(L("始めた時刻を表示する", "Show start time"), isOn: $model.settings.startTime)
            }
            Toggle(L("終わったときに実行時間を表示する", "Show run time at the end"), isOn: $model.settings.endTime)
        }
    }

    private var screenSection: some View {
        Section(L("実行画面", "Output")) {
            Toggle(L("実行するたびに、前の文字を消す", "Clear output on each run"), isOn: $model.settings.clearOnRun)
            Picker(L("出力の文字の大きさ", "Output text size"), selection: $model.settings.consoleSize) {
                ForEach([10, 12, 14, 16, 18, 20], id: \.self) { Text("\($0)").tag($0) }
            }
            Picker(L("実行画面の広さ", "Output area size"), selection: $model.settings.panelPercent) {
                Text(L("せまい", "Small")).tag(40)
                Text(L("ふつう", "Medium")).tag(50)
                Text(L("広い", "Large")).tag(60)
            }
            Toggle(L("終了後もゲーム画面を残す", "Keep game screen after finish"), isOn: $model.settings.keepScreen)
            Picker(L("大きいゲーム画面の後ろの暗さ", "Dimming behind large screen"), selection: $model.settings.dim) {
                Text(L("うすい", "Light")).tag(30)
                Text(L("ふつう", "Medium")).tag(60)
                Text(L("こい", "Dark")).tag(85)
                Text(L("真っ黒", "Black")).tag(100)
            }
            Picker(L("大きい画面の停止ボタンの場所", "Stop button position"), selection: $model.settings.stopCorner) {
                Text(L("右上", "Top right")).tag("topRight")
                Text(L("左上", "Top left")).tag("topLeft")
                Text(L("右下", "Bottom right")).tag("bottomRight")
                Text(L("左下", "Bottom left")).tag("bottomLeft")
            }
            Picker(L("止まらないとき、強制停止までの時間", "Force stop after"), selection: $model.settings.stopDelay) {
                ForEach([2, 3, 5, 10], id: \.self) { Text(L("\($0)秒", "\($0) s")).tag($0) }
            }
        }
    }

    private var deviceSection: some View {
        Section(L("振動と傾き", "Vibration and motion")) {
            Toggle(L("振動を使う", "Use vibration"), isOn: $model.settings.vibration)
            Picker(L("振動の強さ", "Vibration strength"), selection: $model.settings.vibrationPower) {
                ForEach([25, 50, 75, 100], id: \.self) { Text("\($0)%").tag($0) }
            }
            Toggle(L("傾きを使う間、画面の向きを固定する", "Lock rotation while using motion"), isOn: $model.settings.lockRotation)
            Toggle(L("傾きを使う間、画面を暗くしない", "Keep screen on while using motion"), isOn: $model.settings.keepAwake)
        }
    }

    private var colorSection: some View {
        Section(L("色", "Colors")) {
            Picker(L("テーマ", "Theme"), selection: themeBinding) {
                ForEach(Theme.names, id: \.self) { Text(Theme.title($0)).tag($0) }
            }
            ForEach(Theme.editable) { entry in
                ColorPicker(entry.label, selection: colorBinding(entry.id), supportsOpacity: false)
            }
            Button(L("色をテーマの初期値に戻す", "Reset colors to theme")) { model.settings.colors = [:] }
        }
    }

    private var themeBinding: Binding<String> {
        Binding(get: { model.settings.theme }, set: { name in
            var next = model.settings
            next.theme = name
            next.colors = [:]
            model.settings = next
        })
    }

    private func colorBinding(_ key: String) -> Binding<Color> {
        Binding(get: { model.settings.color(key) },
                set: { model.settings.colors[key] = UIColor($0).hexString })
    }
}
