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
        .sheet(isPresented: $showSettings) {
            SettingsView(model: model)
                .preferredColorScheme(model.settings.isDark ? .dark : .light)
        }
        .onAppear { model.refresh() }
        .onChange(of: scenePhase) { phase in
            if phase == .active { model.refresh() } else { model.persist() }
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
                icon("doc.badge.plus", "新規") { model.newFile() }
                    .keyboardShortcut("n", modifiers: .command)
                icon("folder", "開く") { model.openFiles() }
                    .keyboardShortcut("o", modifiers: .command)
                icon("folder.badge.gearshape", "作業フォルダ") { model.chooseFolder() }
                icon("magnifyingglass", "検索と置換") { model.editor.openFind() }
                    .keyboardShortcut("f", modifiers: .command)
                icon("square.and.arrow.down", "保存") { model.saveCurrent() }
                    .keyboardShortcut("s", modifiers: .command)
                icon("square.and.arrow.up", "別名で保存") { model.saveCurrent(asNew: true) }
                    .keyboardShortcut("s", modifiers: [.command, .shift])
                Spacer()
                icon("sidebar.right", "実行画面") { togglePanel(typing: false) }
                icon("gearshape", "設定") { openSettings() }
                runButton
            }
            .padding(.horizontal, 8)
        }
    }

    // iPhone用: よく使うボタンだけを出して、残りは「…」の中に入れる
    private func compactToolbar(typing: Bool) -> some View {
        HStack(spacing: 0) {
            title.frame(maxWidth: .infinity)
            icon("magnifyingglass", "検索と置換", width: 40) { model.editor.openFind() }
                .keyboardShortcut("f", modifiers: .command)
            icon("square.and.arrow.down", "保存", width: 40) { model.saveCurrent() }
                .keyboardShortcut("s", modifiers: .command)
            icon("rectangle.bottomthird.inset.filled", "実行画面", width: 40) {
                togglePanel(typing: typing)
            }
            Menu {
                Button { model.newFile() } label: { Label("新規ファイル", systemImage: "doc.badge.plus") }
                Button { model.openFiles() } label: { Label("開く", systemImage: "folder") }
                Button { model.chooseFolder() } label: {
                    Label("作業フォルダ", systemImage: "folder.badge.gearshape")
                }
                Button { model.saveCurrent(asNew: true) } label: {
                    Label("別名で保存", systemImage: "square.and.arrow.up")
                }
                Button { openSettings() } label: { Label("設定", systemImage: "gearshape") }
            } label: {
                Image(systemName: "ellipsis.circle").font(.title3)
                    .frame(width: 40, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("そのほかの操作")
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
        .accessibilityLabel(runner.running ? "停止" : "実行")
        .disabled(disabled)
        .opacity(disabled ? 0.35 : 1)
    }

    private var statusText: String {
        if runner.failed { return "読み込みに失敗しました" }
        if !runner.ready { return "準備中…" }
        if runner.running { return "実行中" }
        return model.current.isPython ? "準備OK" : "実行できるのは .py だけです"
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
            .accessibilityLabel(tab.name + "を閉じる")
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
                colorSection
                Section("保存") {
                    Toggle("実行するときに元のファイルへ保存する", isOn: $model.settings.saveOnRun)
                    Toggle("入力中も元のファイルへ自動で保存する", isOn: $model.settings.autofile)
                }
                messageSection
                screenSection
                Section("エディタ") {
                    Picker("文字の大きさ", selection: $model.settings.size) {
                        ForEach([10, 12, 14, 16, 18, 20, 22, 24], id: \.self) { Text("\($0)").tag($0) }
                    }
                    Picker("字下げの空白の数", selection: $model.settings.indentWidth) {
                        ForEach([2, 4, 8], id: \.self) { Text("\($0)個").tag($0) }
                    }
                    Toggle("行番号を表示する", isOn: $model.settings.lineNumbers)
                    Toggle("かっこを重なりごとに色分けする", isOn: $model.settings.rainbow)
                    Toggle("関数の名前を太字にする", isOn: $model.settings.boldFunctions)
                    Toggle("折り返した行も字下げをそろえる", isOn: $model.settings.wrapIndent)
                    Toggle("かっこ・引用符を自動で閉じる", isOn: $model.settings.pair)
                    if UIDevice.current.userInterfaceIdiom == .phone {
                        Toggle("キーボードの上に記号ボタンを出す", isOn: $model.settings.keyBar)
                    }
                }
                Section("入力補完") {
                    Toggle("入力補完を使う", isOn: $model.settings.complete)
                    Picker("何文字目から候補を出すか", selection: $model.settings.min) {
                        ForEach([1, 2, 3, 4, 5], id: \.self) { Text("\($0)文字目").tag($0) }
                    }
                    Toggle("「.」の直後にも候補を出す", isOn: $model.settings.dot)
                }
                deviceSection
                Section {
                    Button("すべての設定を初めの状態に戻す", role: .destructive) {
                        model.settings = AppSettings()
                    }
                }
            }
            .navigationTitle("設定")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完了") { dismiss() }
                }
            }
        }
    }

    private var messageSection: some View {
        Section("開始・終了のお知らせ") {
            Toggle("実行を始めたことを表示する", isOn: $model.settings.startMessage)
            if model.settings.startMessage {
                Toggle("Pythonなどの版を表示する", isOn: $model.settings.startVersions)
                Toggle("ファイル名を表示する", isOn: $model.settings.startName)
                Toggle("始めた時刻を表示する", isOn: $model.settings.startTime)
            }
            Toggle("終わったときに実行時間を表示する", isOn: $model.settings.endTime)
        }
    }

    private var screenSection: some View {
        Section("実行画面") {
            Toggle("実行するたびに、前の文字を消す", isOn: $model.settings.clearOnRun)
            Picker("出力の文字の大きさ", selection: $model.settings.consoleSize) {
                ForEach([10, 12, 14, 16, 18, 20], id: \.self) { Text("\($0)").tag($0) }
            }
            Picker("実行画面の広さ", selection: $model.settings.panelPercent) {
                Text("せまい").tag(40)
                Text("ふつう").tag(50)
                Text("広い").tag(60)
            }
            Toggle("終了後もゲーム画面を残す", isOn: $model.settings.keepScreen)
            Picker("大きいゲーム画面の後ろの暗さ", selection: $model.settings.dim) {
                Text("うすい").tag(30)
                Text("ふつう").tag(60)
                Text("こい").tag(85)
                Text("真っ黒").tag(100)
            }
            Picker("大きい画面の停止ボタンの場所", selection: $model.settings.stopCorner) {
                Text("右上").tag("topRight")
                Text("左上").tag("topLeft")
                Text("右下").tag("bottomRight")
                Text("左下").tag("bottomLeft")
            }
            Picker("止まらないとき、強制停止までの時間", selection: $model.settings.stopDelay) {
                ForEach([2, 3, 5, 10], id: \.self) { Text("\($0)秒").tag($0) }
            }
        }
    }

    private var deviceSection: some View {
        Section("振動と傾き") {
            Toggle("振動を使う", isOn: $model.settings.vibration)
            Picker("振動の強さ", selection: $model.settings.vibrationPower) {
                ForEach([25, 50, 75, 100], id: \.self) { Text("\($0)%").tag($0) }
            }
            Toggle("傾きを使う間、画面の向きを固定する", isOn: $model.settings.lockRotation)
            Toggle("傾きを使う間、画面を暗くしない", isOn: $model.settings.keepAwake)
        }
    }

    private var colorSection: some View {
        Section("色") {
            Picker("テーマ", selection: themeBinding) {
                ForEach(Theme.names, id: \.self) { Text($0).tag($0) }
            }
            ForEach(Theme.editable) { entry in
                ColorPicker(entry.label, selection: colorBinding(entry.id), supportsOpacity: false)
            }
            Button("色をテーマの初期値に戻す") { model.settings.colors = [:] }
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
