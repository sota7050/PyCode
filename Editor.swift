import SwiftUI
import UIKit

struct Completion: Identifiable {
    let name: String
    let kind: String
    var id: String { name }

    // 候補の種類を、選ばれている言葉で表す
    var kindTitle: String {
        switch kind {
        case "関数": return L("関数", "function")
        case "属性": return L("属性", "attribute")
        case "キーワード": return L("キーワード", "keyword")
        case "組み込み": return L("組み込み", "built-in")
        case "このコード内": return L("このコード内", "in this code")
        default: return kind
        }
    }
}

// MARK: - エディタと補完の一覧をつなぐ

@MainActor
final class EditorBridge: ObservableObject {
    @Published var completions: [Completion] = []
    @Published var selected = 0
    @Published var caret = CGRect.zero
    // 検索と置換
    @Published var findVisible = false
    @Published var query = ""
    @Published var replacement = ""
    @Published var matchCase = false
    @Published var findStatus = ""
    @Published var findFocus = 0     // 増やすと、検索の欄にカーソルを移す
    var wordLength = 0
    var request = 0
    weak var coordinator: CodeEditor.Coordinator?

    func hideCompletions() {
        request += 1  // 後から届く古い候補は捨てる
        if !completions.isEmpty { completions = [] }
    }

    func accept(_ i: Int) { coordinator?.accept(i) }

    func openFind() {
        hideCompletions()
        // 文字を選んでいたら、それを検索する言葉にする
        if let word = coordinator?.selectedWord() { query = word }
        findVisible = true
        findFocus += 1
        DispatchQueue.main.async { [weak self] in self?.coordinator?.search() }
    }

    func closeFind() {
        findVisible = false
        coordinator?.endFind()
    }

    // どの入力欄を使っていても、キーボードを閉じる
    func endEditing() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder),
                                        to: nil, from: nil, for: nil)
    }
}

struct EditorArea: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            FindBar(bridge: model.editor, settings: model.settings)
            GeometryReader { proxy in
                ZStack(alignment: .topLeading) {
                    CodeEditor(model: model,
                               tabKey: model.activeKey,
                               version: model.textVersion,
                               settings: model.settings,
                               isPython: model.current.isPython)
                    CompletionList(bridge: model.editor, settings: model.settings, area: proxy.size)
                }
            }
            .clipped()
        }
    }
}

struct FindBar: View {
    @ObservedObject var bridge: EditorBridge
    let settings: AppSettings
    @FocusState private var focused: Bool

    var body: some View {
        if bridge.findVisible {
            VStack(spacing: 6) {
                findRow
                replaceRow
            }
            .padding(8)
            .background(settings.color("fg").opacity(0.08))
            .onAppear { focus() }
            .onChange(of: bridge.findFocus) { _ in focus() }
            .onChange(of: bridge.query) { _ in search() }
            .onChange(of: bridge.matchCase) { _ in search() }
        }
    }

    // 画面に出てから、カーソルを移す
    private func focus() {
        DispatchQueue.main.async { focused = true }
    }

    private func search() {
        DispatchQueue.main.async { bridge.coordinator?.search() }
    }

    private var findRow: some View {
        HStack(spacing: 4) {
            field(L("検索", "Find"), text: $bridge.query)
                .focused($focused)
                .submitLabel(.search)
                .onSubmit {
                    bridge.coordinator?.step(1)
                    focus()
                }
            Text(bridge.findStatus)
                .font(.caption)
                .foregroundColor(settings.color("comment"))
                .frame(minWidth: 44)
            Button { bridge.matchCase.toggle() } label: {
                Text("Aa")
                    .frame(width: 34, height: 34)
                    .background(bridge.matchCase ? settings.color("func").opacity(0.3) : Color.clear)
                    .cornerRadius(6)
            }
            .accessibilityLabel(L("大文字と小文字を区別する", "Match case"))
            small("chevron.up", L("前を検索", "Previous")) { bridge.coordinator?.step(-1) }
                .keyboardShortcut("g", modifiers: [.command, .shift])
            small("chevron.down", L("次を検索", "Next")) { bridge.coordinator?.step(1) }
                .keyboardShortcut("g", modifiers: .command)
            small("xmark", L("検索を閉じる", "Close search")) { bridge.closeFind() }
                .keyboardShortcut(.cancelAction)
        }
    }

    private var replaceRow: some View {
        HStack(spacing: 8) {
            field(L("置換後の文字", "Replace with"), text: $bridge.replacement)
            Button(L("置換", "Replace")) { bridge.coordinator?.replaceOne() }
            Button(L("すべて置換", "Replace All")) { bridge.coordinator?.replaceAll() }
        }
        .font(.subheadline)
    }

    private func field(_ title: String, text: Binding<String>) -> some View {
        TextField(title, text: text)
            .font(.system(size: 15, design: .monospaced))
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .padding(.horizontal, 8)
            .frame(height: 34)
            .background(settings.color("bg"))
            .cornerRadius(6)
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(settings.color("fg").opacity(0.25)))
    }

    private func small(_ icon: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).frame(width: 34, height: 34).contentShape(Rectangle())
        }
        .accessibilityLabel(label)
    }
}

struct CompletionList: View {
    @ObservedObject var bridge: EditorBridge
    let settings: AppSettings
    let area: CGSize

    var body: some View {
        if !bridge.completions.isEmpty {
            let width = min(300, area.width - 8)
            // せまい画面では、一覧を低くする
            let limit = min(190, max(area.height * 0.55, 76))
            let height = min(CGFloat(bridge.completions.count) * 38, limit)
            let below = bridge.caret.maxY + 4
            // 下に入らないときは、カーソルの上に出す
            let y = below + height > area.height && bridge.caret.minY > height
                ? bridge.caret.minY - height - 4 : below
            let x = max(4, min(bridge.caret.minX, area.width - width - 4))
            list
                .frame(width: width, height: height)
                .background(settings.color("bg"))
                .cornerRadius(8)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(settings.color("fg").opacity(0.25)))
                .shadow(radius: 8)
                .offset(x: x, y: y)
        }
    }

    private var list: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Array(bridge.completions.enumerated()), id: \.element.id) { i, item in
                        row(i, item).id(i)
                    }
                }
            }
            .onChange(of: bridge.selected) { i in scroll.scrollTo(i) }
        }
    }

    private func row(_ i: Int, _ item: Completion) -> some View {
        Button { bridge.accept(i) } label: {
            HStack {
                Text(item.name).font(.system(size: 15, design: .monospaced)).lineLimit(1)
                Spacer()
                Text(item.kindTitle).font(.caption).foregroundColor(settings.color("comment"))
            }
            .padding(.horizontal, 10)
            .frame(height: 38)
            .background(i == bridge.selected ? settings.color("fg").opacity(0.18) : Color.clear)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 行番号つきの入力欄

final class GutterView: UIView {
    weak var textView: CodeTextView?
    var numberColor = UIColor.gray
    var numberFont = UIFont.monospacedSystemFont(ofSize: 14, weight: .regular)

    override func draw(_ rect: CGRect) {
        guard let textView else { return }
        let manager = textView.layoutManager
        let container = textView.textContainer
        let text = textView.textStorage.string as NSString
        let inset = textView.textContainerInset.top
        let offset = textView.contentOffset.y
        let visible = CGRect(x: 0, y: max(offset - inset, 0),
                             width: container.size.width, height: textView.bounds.height)
        let attributes: [NSAttributedString.Key: Any] = [.font: numberFont, .foregroundColor: numberColor]

        func put(_ number: Int, _ y: CGFloat) {
            let label = "\(number)" as NSString
            let size = label.size(withAttributes: attributes)
            label.draw(at: CGPoint(x: bounds.width - size.width - 10, y: y + inset - offset + 2),
                       withAttributes: attributes)
        }

        let glyphs = manager.glyphRange(forBoundingRect: visible, in: container)
        var counted = 0   // ここまでの改行を数え終わった
        var line = 1
        manager.enumerateLineFragments(forGlyphRange: glyphs) { fragment, _, _, range, _ in
            let start = manager.characterRange(forGlyphRange: range, actualGlyphRange: nil).location
            while counted < start {
                if text.character(at: counted) == 10 { line += 1 }
                counted += 1
            }
            // 長い行が折り返した部分には、番号を付けない
            if start == 0 || text.character(at: start - 1) == 10 { put(line, fragment.minY) }
        }
        // 最後の空の行
        if text.length == 0 || text.character(at: text.length - 1) == 10 {
            let total = text.components(separatedBy: "\n").count
            let extra = manager.extraLineFragmentRect
            put(total, extra.minY)
        }
    }
}

final class CodeTextView: UITextView {
    let gutter = GutterView()
    var gutterWidth: CGFloat = 48
    var onKey: ((String) -> Void)?
    var hasCompletions: (() -> Bool)?

    func setUp() {
        gutter.textView = self
        gutter.isOpaque = false
        gutter.backgroundColor = .clear
        gutter.isUserInteractionEnabled = false
        addSubview(gutter)
        autocapitalizationType = .none
        autocorrectionType = .no
        spellCheckingType = .no
        smartQuotesType = .no
        smartDashesType = .no
        smartInsertDeleteType = .no
        alwaysBounceVertical = true
        keyboardDismissMode = .interactive
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        gutter.frame = CGRect(x: 0, y: contentOffset.y, width: gutterWidth, height: bounds.height)
        gutter.setNeedsDisplay()
    }

    // 候補が出ている間は、矢印キーなどを候補の操作に使う
    override var keyCommands: [UIKeyCommand]? {
        guard hasCompletions?() == true else { return super.keyCommands }
        let keys = [UIKeyCommand.inputUpArrow, UIKeyCommand.inputDownArrow, UIKeyCommand.inputEscape]
        return keys.map { key in
            let command = UIKeyCommand(input: key, modifierFlags: [], action: #selector(completionKey(_:)))
            command.wantsPriorityOverSystemBehavior = true
            return command
        }
    }

    @objc private func completionKey(_ command: UIKeyCommand) {
        if let input = command.input { onKey?(input) }
    }
}

// MARK: - iPhone用の、キーボードの上のボタン

final class KeyBar: UIInputView {
    var onPress: ((String) -> Void)?

    // (ボタンの文字, 入力する内容)
    private static let keys: [(String, String)] = [
        ("⇥", "\t"), (":", ":"), ("(", "("), (")", ")"), ("\"", "\""), ("'", "'"), ("=", "="),
        ("_", "_"), ("[", "["), ("]", "]"), (".", "."), (",", ","), ("#", "#"),
        ("+", "+"), ("-", "-"), ("*", "*"), ("/", "/"), ("<", "<"), (">", ">"), ("{", "{"), ("}", "}"),
    ]

    private var undoButton: UIButton?
    private var closeButton: UIButton?

    // ボタンの文字を、選ばれている言葉にする
    func updateTitles() {
        undoButton?.configuration?.title = L("元に戻す", "Undo")
        closeButton?.configuration?.title = L("閉じる", "Done")
    }

    init() {
        super.init(frame: CGRect(x: 0, y: 0, width: 375, height: 46), inputViewStyle: .keyboard)
        let scroll = UIScrollView()
        scroll.showsHorizontalScrollIndicator = false
        let row = UIStackView()
        row.spacing = 6
        for (title, value) in KeyBar.keys {
            let button = make(title: title, fontSize: 15) { [weak self] in self?.onPress?(value) }
            button.widthAnchor.constraint(greaterThanOrEqualToConstant: 38).isActive = true
            row.addArrangedSubview(button)
        }
        let undo = make(title: L("元に戻す", "Undo"), fontSize: 15) { [weak self] in self?.onPress?("undo") }
        undoButton = undo
        row.addArrangedSubview(undo)
        // キーボードを閉じるボタンは、いつも右はしに出す
        let close = make(title: L("閉じる", "Done"), fontSize: 13) { [weak self] in self?.onPress?("close") }
        closeButton = close
        for view in [scroll, row, close] { view.translatesAutoresizingMaskIntoConstraints = false }
        scroll.addSubview(row)
        addSubview(scroll)
        addSubview(close)
        NSLayoutConstraint.activate([
            close.trailingAnchor.constraint(equalTo: safeAreaLayoutGuide.trailingAnchor, constant: -6),
            close.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            close.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),
            close.widthAnchor.constraint(equalToConstant: 62),
            scroll.leadingAnchor.constraint(equalTo: safeAreaLayoutGuide.leadingAnchor, constant: 6),
            scroll.trailingAnchor.constraint(equalTo: close.leadingAnchor, constant: -8),
            scroll.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            scroll.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),
            row.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            row.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            row.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            row.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            row.heightAnchor.constraint(equalTo: scroll.frameLayoutGuide.heightAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("使いません") }

    private func make(title: String, fontSize: CGFloat, action: @escaping () -> Void) -> UIButton {
        var style = UIButton.Configuration.gray()
        style.title = title
        style.baseForegroundColor = .label
        let side: CGFloat = fontSize < 15 ? 2 : 8
        style.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: side, bottom: 0, trailing: side)
        // 2行にならないように、文字の大きさを決めて1行にする
        style.titleLineBreakMode = .byClipping
        style.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var attributes = incoming
            attributes.font = UIFont.systemFont(ofSize: fontSize)
            return attributes
        }
        return UIButton(configuration: style, primaryAction: UIAction { _ in action() })
    }
}

// MARK: - Pythonの文字の分け方

enum Syntax {
    static let pattern = ##"(#[^\n]*)|((?:\b[rRbBfFuU]{1,2})?(?:"""[\s\S]*?(?:"""|$)|'''[\s\S]*?(?:'''|$)|"(?:\\.|[^"\\\n])*"?|'(?:\\.|[^'\\\n])*'?))|(\b\d[\w.]*)|([\p{L}_][\p{L}\p{N}_]*)|([+\-*/%=<>!&|^~]+)|([()\[\]{}])"##
    static let token = try! NSRegularExpression(pattern: pattern)

    static let keywords: Set<String> = Set("False None True and as assert async await break class continue def del elif else except finally for from global if import in is lambda nonlocal not or pass raise return try while with yield match case".split(separator: " ").map(String.init))
    static let builtins: Set<String> = Set("abs all any bool bytes chr dict dir divmod enumerate filter float format getattr hasattr hex input int isinstance iter len list map max min next object open ord pow print range repr reversed round set setattr slice sorted str sum super tuple type zip".split(separator: " ").map(String.init))

    static func matches(_ pattern: String, _ text: String) -> Bool {
        text.range(of: pattern, options: .regularExpression) != nil
    }

    // カーソルが文字列の中なら引用符を、コメントの中なら "#" を返す。どちらでもなければ ""
    static func context(_ before: String) -> String {
        let text = before as NSString
        guard let last = token.matches(in: before, range: NSRange(location: 0, length: text.length)).last,
              NSMaxRange(last.range) == text.length else { return "" }
        if last.range(at: 1).location != NSNotFound { return "#" }
        if last.range(at: 2).location == NSNotFound { return "" }
        let whole = text.substring(with: last.range(at: 2))
        let quoted = String(whole.drop { $0.isLetter })
        guard let quote = quoted.first else { return "" }
        let triple = String(repeating: quote, count: 3)
        let mark = quoted.hasPrefix(triple) ? triple : String(quote)
        let closed = quoted.count >= mark.count * 2 && quoted.hasSuffix(mark)
        return closed ? "" : String(quote)
    }

    // これより長いファイルは、軽くするために、見えているあたりだけ色分けする
    static let largeLength = 100_000

    // import の行
    fileprivate struct ImportLine {
        let range: NSRange
        let namesStart: Int?    // from ○○ import △△ の △△ が始まる場所
    }

    // ファイル全体から集めた名前
    struct Names {
        var modules: Set<String> = []     // import した部品(モジュール)の名前
        var imported: Set<String> = []    // from ○○ import で取り出した名前
        var classes: Set<String> = []
        var functions: Set<String> = []
        fileprivate var importLines: [ImportLine] = []
    }

    private static let importPattern = try! NSRegularExpression(
        pattern: #"^[ \t]*(?:from[ \t]+([\p{L}\p{N}_.]+)[ \t]+import[ \t]*(\([^)]*\)|[^\n#;]+)|import[ \t]+([^\n#;]+))"#,
        options: [.anchorsMatchLines])
    private static let definitionPattern = try! NSRegularExpression(
        pattern: #"^[ \t]*(?:async[ \t]+)?(def|class)[ \t]+([\p{L}_][\p{L}\p{N}_]*)"#,
        options: [.anchorsMatchLines])

    // 大文字で始まり、小文字もある名前(クラスによくある形)
    private static func looksLikeClass(_ word: String) -> Bool {
        (word.first?.isUppercase ?? false) && word.contains { $0.isLowercase }
    }

    static func collectNames(_ source: String) -> Names {
        let text = source as NSString
        let all = NSRange(location: 0, length: text.length)
        var names = Names()
        for match in importPattern.matches(in: source, range: all) {
            let fromList = match.range(at: 2)
            let isFrom = fromList.location != NSNotFound
            let list = text.substring(with: isFrom ? fromList : match.range(at: 3))
            for part in list.split(separator: ",") {
                let words = part.split { $0.isWhitespace || $0 == "(" || $0 == ")" }.map(String.init)
                guard let first = words.first, first != "*" else { continue }
                let alias: String? = words.count >= 3 && words[1] == "as" ? words[2] : nil
                if isFrom {
                    let name = alias ?? first
                    if looksLikeClass(name) { names.classes.insert(name) }
                    else { names.imported.insert(name) }
                } else if let name = alias ?? first.split(separator: ".").first.map(String.init) {
                    names.modules.insert(name)
                }
            }
            names.importLines.append(ImportLine(range: match.range,
                                                namesStart: isFrom ? fromList.location : nil))
        }
        for match in definitionPattern.matches(in: source, range: all) {
            let name = text.substring(with: match.range(at: 2))
            if text.substring(with: match.range(at: 1)) == "class" { names.classes.insert(name) }
            else { names.functions.insert(name) }
        }
        return names
    }

    // 全体をふつうの文字の形に戻してから、色を付ける。大きいファイルの色は colorize で付ける
    static func highlight(_ storage: NSTextStorage, settings: AppSettings, font: UIFont,
                          maxIndent: CGFloat) {
        let text = storage.string as NSString
        let all = NSRange(location: 0, length: text.length)
        let paragraph = NSMutableParagraphStyle()
        paragraph.defaultTabInterval = (" " as NSString).size(withAttributes: [.font: font]).width * 4
        paragraph.tabStops = []
        storage.beginEditing()
        storage.setAttributes([.font: font, .foregroundColor: settings.uiColor("fg"),
                               .paragraphStyle: paragraph], range: all)
        if settings.wrapIndent {
            indentWrappedLines(storage, text: text, font: font, base: paragraph, maxIndent: maxIndent)
        }
        storage.endEditing()
    }

    // range の部分に色を付ける(range は行の始まりから始める)
    static func colorize(_ storage: NSTextStorage, range: NSRange, names: Names,
                         settings: AppSettings, font: UIFont) {
        let source = storage.string
        let text = source as NSString
        var colors: [String: UIColor] = [:]
        for key in ["comment", "string", "number", "keyword", "type", "func", "self", "builtin", "variable"] {
            colors[key] = settings.uiColor(key)
        }
        let bold = UIFont.monospacedSystemFont(ofSize: font.pointSize, weight: .bold)
        let bracketColors = ["number", "keyword", "builtin"]
        var depth = 0             // かっこが何重になっているか
        var previous = ""
        var moduleDot = -1        // 「pygame.」のような、部品の名前の後ろの「.」の場所
        var importIndex = 0

        storage.beginEditing()
        for match in token.matches(in: source, range: range) {
            let place = match.range.location
            var key: String?
            var isFunction = false
            if match.range(at: 1).location != NSNotFound {
                key = "comment"
            } else if match.range(at: 2).location != NSNotFound {
                key = "string"
            } else if match.range(at: 3).location != NSNotFound {
                key = "number"
            } else if match.range(at: 5).location != NSNotFound {
                key = "builtin"
            } else if match.range(at: 6).location != NSNotFound {
                if settings.rainbow {
                    let c = text.character(at: place)
                    let opening = c == 40 || c == 91 || c == 123   // ( [ {
                    if !opening { depth = Swift.max(depth - 1, 0) }
                    key = bracketColors[depth % bracketColors.count]
                    if opening { depth += 1 }
                }
            } else {
                let word = text.substring(with: match.range)
                var next = NSMaxRange(match.range)
                while next < text.length && (text.character(at: next) == 32 || text.character(at: next) == 9) {
                    next += 1
                }
                let call = next < text.length && text.character(at: next) == 40       // (
                let dotNext = next < text.length && text.character(at: next) == 46    // .
                let afterDot = place > 0 && text.character(at: place - 1) == 46
                while importIndex < names.importLines.count
                        && NSMaxRange(names.importLines[importIndex].range) <= place {
                    importIndex += 1
                }
                var importLine: ImportLine?
                if importIndex < names.importLines.count
                    && NSLocationInRange(place, names.importLines[importIndex].range) {
                    importLine = names.importLines[importIndex]
                }
                var isModule = false

                if word == "True" || word == "False" || word == "None" {
                    key = "number"
                } else if keywords.contains(word) {
                    key = "keyword"
                } else if previous == "class" {
                    key = "type"
                } else if previous == "def" {
                    key = "func"
                    isFunction = true
                } else if let line = importLine {
                    if let start = line.namesStart, place >= start,
                       !names.classes.contains(word), !names.modules.contains(word) {
                        // from ○○ import で取り出した名前
                        isModule = text.range(of: word + ".").location != NSNotFound
                        key = isModule ? "type" : "func"
                    } else {
                        key = "type"
                    }
                } else if afterDot {
                    // 「.」の後ろ: 部品の中の部品やクラスは黄色、そのほか(rect など)は青
                    let fromModule = place - 1 == moduleDot
                    if fromModule && dotNext {
                        key = "type"
                        isModule = true
                    } else if fromModule && looksLikeClass(word) {
                        key = "type"
                    } else {
                        key = "func"
                        isFunction = call
                    }
                } else if word == "self" || word == "cls" {
                    key = "self"
                } else if names.modules.contains(word) || (dotNext && names.imported.contains(word)) {
                    key = "type"
                    isModule = true
                } else if names.classes.contains(word) || word.hasSuffix("Error") || word == "Exception" {
                    key = "type"
                } else if names.functions.contains(word) {
                    key = "func"
                    isFunction = true
                } else if builtins.contains(word) {
                    key = "builtin"
                } else if call && !looksLikeClass(word) {
                    key = "func"
                    isFunction = true
                } else {
                    key = "variable"
                }
                if isModule && dotNext { moduleDot = next }
                previous = word
            }
            if let key, let color = colors[key] {
                storage.addAttribute(.foregroundColor, value: color, range: match.range)
            }
            if isFunction && settings.boldFunctions {
                storage.addAttribute(.font, value: bold, range: match.range)
            }
        }
        storage.endEditing()
    }

    // 長い行が折り返したとき、続きの部分も、その行の字下げの位置から始める
    private static func indentWrappedLines(_ storage: NSTextStorage, text: NSString, font: UIFont,
                                           base: NSParagraphStyle, maxIndent: CGFloat) {
        let space = (" " as NSString).size(withAttributes: [.font: font]).width
        var styles: [Int: NSParagraphStyle] = [:]   // 同じ字下げの形は使い回す
        var start = 0
        while start < text.length {
            let line = text.lineRange(for: NSRange(location: start, length: 0))
            var columns = 0
            var i = line.location
            while i < NSMaxRange(line) {
                let c = text.character(at: i)
                if c == 32 { columns += 1 }
                else if c == 9 { columns = (columns / 4 + 1) * 4 }
                else { break }
                i += 1
            }
            if columns > 0 {
                var style = styles[columns]
                if style == nil, let copy = base.mutableCopy() as? NSMutableParagraphStyle {
                    // 字下げがとても深いときは、読めるはばを残す
                    copy.headIndent = Swift.min(CGFloat(columns) * space, maxIndent)
                    style = copy
                    styles[columns] = style
                }
                if let style { storage.addAttribute(.paragraphStyle, value: style, range: line) }
            }
            start = NSMaxRange(line)
        }
    }
}

// MARK: - SwiftUIに組みこむ

struct CodeEditor: UIViewRepresentable {
    let model: AppModel
    let tabKey: String
    let version: Int
    let settings: AppSettings
    let isPython: Bool

    func makeCoordinator() -> Coordinator { Coordinator(model: model) }

    func makeUIView(context: Context) -> CodeTextView {
        let view = CodeTextView(frame: .zero, textContainer: nil)
        // 行番号の位置を調べやすい方式(TextKit 1)に切りかえる
        _ = view.layoutManager
        view.setUp()
        view.delegate = context.coordinator
        context.coordinator.attach(view)
        return view
    }

    func updateUIView(_ view: CodeTextView, context: Context) {
        context.coordinator.update(view, key: tabKey, version: version,
                                   settings: settings, isPython: isPython)
    }

    @MainActor
    final class Coordinator: NSObject, UITextViewDelegate {
        private let model: AppModel
        private var bridge: EditorBridge { model.editor }
        weak var textView: CodeTextView?

        private var key = ""
        private var version = -1
        private var settings = AppSettings()
        private var isPython = true
        private var applying = false   // プログラムから内容を変えている間は true
        private var typed = false
        private var keyBar: KeyBar?
        private var names = Syntax.Names()
        private var colored = NSRange(location: 0, length: 0)  // 色を付けた範囲
        private var styling = false  // 色を付けている間は true
        private var shownAt = 0         // 候補を出したときのカーソルの位置
        private var positions: [String: (NSRange, CGPoint)] = [:]
        private var matches: [NSRange] = []
        private var matchIndex = 0

        init(model: AppModel) {
            self.model = model
        }

        func attach(_ view: CodeTextView) {
            textView = view
            bridge.coordinator = self
            view.hasCompletions = { [weak self] in !(self?.bridge.completions.isEmpty ?? true) }
            view.onKey = { [weak self] key in self?.completionKey(key) }
            if UIDevice.current.userInterfaceIdiom == .phone {
                let bar = KeyBar()
                bar.onPress = { [weak self] value in self?.barKey(value) }
                keyBar = bar
            }
        }

        // キーボードの上のボタンが押されたとき
        private func barKey(_ value: String) {
            guard let view = textView else { return }
            if value == "close" {
                view.resignFirstResponder()
                return
            }
            if value == "undo" {
                typed = false
                bridge.hideCompletions()
                view.undoManager?.undo()
                return
            }
            if view.markedTextRange != nil { view.unmarkText() }
            let range = view.selectedRange
            // キーボードで打ったときと同じように、かっこの自動入力などを行う
            if handleInput(view, range, value) {
                replace(range, with: value, cursor: range.location + (value as NSString).length)
            }
        }

        private var font: UIFont {
            UIFont.monospacedSystemFont(ofSize: CGFloat(settings.size), weight: .regular)
        }

        func update(_ view: CodeTextView, key newKey: String, version newVersion: Int,
                    settings newSettings: AppSettings, isPython newPython: Bool) {
            let switched = newKey != key
            let reload = switched || newVersion != version
            let restyle = reload || newSettings != settings || newPython != isPython
            if !restyle { return }
            if switched && !key.isEmpty { positions[key] = (view.selectedRange, view.contentOffset) }
            key = newKey
            version = newVersion
            settings = newSettings
            isPython = newPython
            keyBar?.updateTitles()

            view.backgroundColor = settings.uiColor("bg")
            view.tintColor = settings.uiColor("func")
            view.keyboardAppearance = settings.isDark ? .dark : .light
            let narrow = UIDevice.current.userInterfaceIdiom == .phone
            view.gutterWidth = settings.lineNumbers ? CGFloat(settings.size) * (narrow ? 2.5 : 3) : 8
            view.gutter.isHidden = !settings.lineNumbers
            let accessory: UIView? = settings.keyBar ? keyBar : nil
            if view.inputAccessoryView !== accessory {
                view.inputAccessoryView = accessory
                if view.isFirstResponder { view.reloadInputViews() }
            }
            view.textContainerInset = UIEdgeInsets(top: 8, left: view.gutterWidth, bottom: 8, right: 8)
            view.gutter.numberColor = settings.uiColor("fg").withAlphaComponent(0.4)
            view.gutter.numberFont = UIFont.monospacedSystemFont(ofSize: CGFloat(settings.size) - 2, weight: .regular)

            applying = true
            if reload, let tab = model.tabs.first(where: { $0.key == newKey }) {
                view.text = tab.text
                view.undoManager?.removeAllActions()
                let length = (tab.text as NSString).length
                let saved = positions[newKey]
                let location = min(saved?.0.location ?? 0, length)
                view.selectedRange = NSRange(location: location, length: 0)
                view.setContentOffset(saved?.1 ?? .zero, animated: false)
            }
            findMatches(view, from: view.selectedRange.location)
            restyleText(view)
            applying = false
            view.setNeedsLayout()
            DispatchQueue.main.async { [weak self] in self?.bridge.hideCompletions() }
        }

        private func restyleText(_ view: CodeTextView) {
            styling = true
            defer { styling = false }
            let selection = view.selectedRange
            let textWidth = view.bounds.width > 0 ? view.bounds.width : UIScreen.main.bounds.width
            Syntax.highlight(view.textStorage, settings: settings, font: font,
                             maxIndent: Swift.max((textWidth - view.gutterWidth) * 0.6, 120))
            colored = NSRange(location: 0, length: 0)
            if isPython {
                names = Syntax.collectNames(view.textStorage.string)
                if view.textStorage.length <= Syntax.largeLength {
                    colored = NSRange(location: 0, length: view.textStorage.length)
                    Syntax.colorize(view.textStorage, range: colored, names: names,
                                    settings: settings, font: font)
                } else {
                    colorVisible(view)
                }
            }
            // 見つかった場所に色を付ける(今の場所は濃くする)
            let length = view.textStorage.length
            for (i, range) in matches.enumerated() where NSMaxRange(range) <= length {
                let alpha: CGFloat = i == matchIndex ? 0.55 : 0.2
                view.textStorage.addAttribute(.backgroundColor,
                                              value: settings.uiColor("number").withAlphaComponent(alpha),
                                              range: range)
            }
            view.typingAttributes = [.font: font, .foregroundColor: settings.uiColor("fg")]
            view.selectedRange = selection
            view.gutter.setNeedsDisplay()
        }

        // 大きいファイルは、見えているあたりに色が付いていなければ、そこだけ付ける
        private func colorVisible(_ view: CodeTextView) {
            let length = view.textStorage.length
            guard isPython, length > Syntax.largeLength, view.markedTextRange == nil else { return }
            let area = CGRect(x: 0,
                              y: Swift.max(view.contentOffset.y - view.textContainerInset.top, 0),
                              width: view.textContainer.size.width,
                              height: Swift.max(view.bounds.height, 600))
            let glyphs = view.layoutManager.glyphRange(forBoundingRect: area, in: view.textContainer)
            let visible = view.layoutManager.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
            if visible.location >= colored.location && NSMaxRange(visible) <= NSMaxRange(colored) {
                return
            }
            // 少し広めに色を付けておく
            let start = Swift.max(visible.location - 6000, 0)
            let end = Swift.min(NSMaxRange(visible) + 6000, length)
            let range = (view.textStorage.string as NSString)
                .lineRange(for: NSRange(location: start, length: end - start))
            colored = range
            let before = styling
            styling = true
            defer { styling = before }
            Syntax.colorize(view.textStorage, range: range, names: names, settings: settings, font: font)
            // 検索で見つかった場所の色は、そのまま残る(背景の色は変えないため)
        }

        // MARK: 文字の入れかえ(「元に戻す」が使える方法)

        private func replace(_ range: NSRange, with text: String, cursor: Int? = nil, length: Int = 0,
                             suggestAfter: Bool = true) {
            guard let view = textView,
                  let start = view.position(from: view.beginningOfDocument, offset: range.location),
                  let end = view.position(from: start, offset: range.length),
                  let target = view.textRange(from: start, to: end) else { return }
            applying = true
            view.replace(target, withText: text)
            if let cursor { view.selectedRange = NSRange(location: cursor, length: length) }
            applying = false
            typed = true
            changed(view)
            if suggestAfter { suggestSoon() }
        }

        private func changed(_ view: CodeTextView) {
            // 日本語の変換中は、色を変えない
            if view.markedTextRange == nil {
                findMatches(view, from: view.selectedRange.location)
                restyleText(view)
            }
            model.edited(key, view.text)
            view.setNeedsLayout()
        }

        func textViewDidChange(_ textView: UITextView) {
            guard !applying, let view = textView as? CodeTextView else { return }
            changed(view)
            if typed { suggestSoon() } else { bridge.hideCompletions() }
        }

        func textViewDidChangeSelection(_ textView: UITextView) {
            if applying || bridge.completions.isEmpty { return }
            if textView.selectedRange.location != shownAt { bridge.hideCompletions() }
        }

        func textViewDidEndEditing(_ textView: UITextView) {
            bridge.hideCompletions()
        }

        func scrollViewDidScroll(_ scrollView: UIScrollView) {
            scrollView.setNeedsLayout()
            if !applying, !styling, let view = scrollView as? CodeTextView { colorVisible(view) }
        }

        func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
            typed = false
            bridge.hideCompletions()
        }

        // MARK: 検索と置換

        // 曲がった引用符は、まっすぐなものにして検索する
        private func normalized(_ text: String) -> String {
            text.replacingOccurrences(of: "\u{2018}", with: "'")
                .replacingOccurrences(of: "\u{2019}", with: "'")
                .replacingOccurrences(of: "\u{201C}", with: "\"")
                .replacingOccurrences(of: "\u{201D}", with: "\"")
        }

        private func findMatches(_ view: CodeTextView, from position: Int) {
            matches = []
            matchIndex = 0
            let word = normalized(bridge.query)
            if bridge.findVisible && !word.isEmpty {
                let text = view.textStorage.string as NSString
                let options: NSString.CompareOptions = bridge.matchCase ? [.literal] : [.caseInsensitive]
                var start = 0
                while start < text.length && matches.count < 5000 {
                    let found = text.range(of: word, options: options,
                                           range: NSRange(location: start, length: text.length - start))
                    if found.location == NSNotFound || found.length == 0 { break }
                    matches.append(found)
                    start = NSMaxRange(found)
                }
                matchIndex = matches.firstIndex { $0.location >= position } ?? 0
            }
            showStatus()
        }

        private func showStatus() {
            let status: String
            if bridge.query.isEmpty { status = "" }
            else if matches.isEmpty { status = L("なし", "None") }
            else { status = "\(matchIndex + 1)/\(matches.count)" }
            DispatchQueue.main.async { [weak self] in
                if self?.bridge.findStatus != status { self?.bridge.findStatus = status }
            }
        }

        private func showMatch(_ view: CodeTextView) {
            guard matches.indices.contains(matchIndex) else { return }
            applying = true
            view.selectedRange = matches[matchIndex]
            restyleText(view)
            applying = false
            view.scrollRangeToVisible(matches[matchIndex])
            showStatus()
        }

        func selectedWord() -> String? {
            guard let view = textView, view.selectedRange.length > 0 else { return nil }
            let word = (view.textStorage.string as NSString).substring(with: view.selectedRange)
            return word.contains("\n") || word.count > 200 ? nil : word
        }

        func search() {
            guard let view = textView, view.markedTextRange == nil else { return }
            bridge.hideCompletions()
            findMatches(view, from: view.selectedRange.location)
            if matches.isEmpty {
                applying = true
                restyleText(view)
                applying = false
            } else {
                showMatch(view)
            }
        }

        func step(_ direction: Int) {
            guard let view = textView else { return }
            if matches.isEmpty {
                search()
                return
            }
            matchIndex = (matchIndex + direction + matches.count) % matches.count
            showMatch(view)
        }

        func replaceOne() {
            guard let view = textView, view.markedTextRange == nil,
                  matches.indices.contains(matchIndex) else { return }
            let range = matches[matchIndex]
            let value = bridge.replacement
            replace(range, with: value, cursor: range.location + (value as NSString).length,
                    suggestAfter: false)
            typed = false
            showMatch(view)
        }

        // まとめて1回で書きかえるので、「元に戻す」も1回で戻る
        func replaceAll() {
            guard let view = textView, view.markedTextRange == nil,
                  let first = matches.first, let last = matches.last else { return }
            let whole = NSRange(location: first.location, length: NSMaxRange(last) - first.location)
            let result = NSMutableString(string: (view.textStorage.string as NSString).substring(with: whole))
            for range in matches.reversed() {
                let local = NSRange(location: range.location - whole.location, length: range.length)
                result.replaceCharacters(in: local, with: bridge.replacement)
            }
            let count = matches.count
            let value = result as String
            replace(whole, with: value, cursor: whole.location, suggestAfter: false)
            typed = false
            DispatchQueue.main.async { [weak self] in self?.bridge.findStatus = L("\(count)件置換", "\(count) replaced") }
        }

        func endFind() {
            matches = []
            matchIndex = 0
            guard let view = textView else { return }
            applying = true
            restyleText(view)
            applying = false
            view.becomeFirstResponder()
        }

        // MARK: かっこ・引用符・字下げ

        func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange,
                      replacementText input: String) -> Bool {
            handleInput(textView, range, input)
        }

        // true なら、そのまま入力する。false なら、ここで入力を済ませた
        private func handleInput(_ textView: UITextView, _ range: NSRange, _ input: String) -> Bool {
            typed = input.count <= 1
            if textView.markedTextRange != nil { return true }

            if (input == "\n" || input == "\t") && !bridge.completions.isEmpty {
                accept(bridge.selected)
                return false
            }

            let text = textView.text as NSString
            let pairs: [String: String] = ["(": ")", "[": "]", "{": "}", "\"": "\"", "'": "'"]
            let start = range.location
            let before = text.substring(to: start)
            let end = NSMaxRange(range)
            let next = end < text.length ? text.substring(with: NSRange(location: end, length: 1)) : ""
            let previousBreak = (before as NSString).range(of: "\n", options: .backwards)
            let line = previousBreak.location == NSNotFound
                ? before : (before as NSString).substring(from: previousBreak.location + 1)

            let width = settings.indentWidth
            let unit = String(repeating: " ", count: width)

            if input == "\t" {
                replace(range, with: unit, cursor: start + width)
                return false
            }

            if input == "\n" {
                var indent = String(line.prefix { $0 == " " })
                let open = before.last.map { String($0) } ?? ""
                if settings.pair && ["(", "[", "{"].contains(open) && pairs[open] == next {
                    let first = "\n" + indent + unit
                    replace(range, with: first + "\n" + indent, cursor: start + (first as NSString).length)
                } else {
                    if line.trimmingCharacters(in: .whitespaces).hasSuffix(":") { indent += unit }
                    replace(range, with: "\n" + indent, cursor: start + 1 + (indent as NSString).length)
                }
                return false
            }

            // 削除キー
            if input.isEmpty && range.length == 1 && textView.selectedRange.length == 0 {
                let removed = text.substring(with: range)
                if settings.pair && !next.isEmpty && pairs[removed] == next {
                    replace(NSRange(location: start, length: 2), with: "", cursor: start)
                    return false
                }
                let head = text.substring(to: end)
                let headLine = head.components(separatedBy: "\n").last ?? ""
                if !headLine.isEmpty && headLine.allSatisfy({ $0 == " " }) {
                    let count = (headLine.count - 1) % width + 1
                    replace(NSRange(location: end - count, length: count), with: "", cursor: end - count)
                    return false
                }
                return true
            }

            if (input as NSString).length != 1 { return true }
            // 曲がった引用符は、まっすぐなものに直す
            let straight = ["\u{2018}": "'", "\u{2019}": "'", "\u{201C}": "\"", "\u{201D}": "\""]
            let ch = straight[input] ?? input
            let curly = ch != input
            let isQuote = ch == "\"" || ch == "'"
            let place = isPython ? Syntax.context(before) : ""

            // すでにある閉じる文字は、飛びこえるだけ
            if settings.pair && range.length == 0 && next == ch
                && ([")", "]", "}"].contains(ch) || (isQuote && place != "#")) {
                applying = true
                textView.selectedRange = NSRange(location: start + 1, length: 0)
                applying = false
                bridge.hideCompletions()
                return false
            }
            if !place.isEmpty {
                if curly && place == ch {
                    replace(range, with: ch, cursor: start + 1)
                    return false
                }
                return true
            }
            if settings.pair, let close = pairs[ch] {
                if range.length > 0 {  // 選んだ文字を囲む
                    let inside = text.substring(with: range)
                    replace(range, with: ch + inside + close, cursor: start + 1, length: range.length)
                    return false
                }
                let free = next.isEmpty || Syntax.matches("^[\\s)\\]},:.]", next)
                if isQuote {
                    if before.hasSuffix(ch + ch) && free {
                        replace(range, with: String(repeating: ch, count: 4), cursor: start + 1)
                        return false
                    }
                    let wordPart = String(line.reversed().prefix { $0.isLetter || $0.isNumber || $0 == "_" }.reversed())
                    let prefixes = ["r", "u", "b", "f", "rb", "br", "rf", "fr"]
                    if free && (wordPart.isEmpty || prefixes.contains(wordPart.lowercased())) {
                        replace(range, with: ch + ch, cursor: start + 1)
                        return false
                    }
                } else if free {
                    replace(range, with: ch + close, cursor: start + 1)
                    return false
                }
            }
            if curly {
                replace(range, with: ch, cursor: start + 1)
                return false
            }
            return true
        }

        // replaceは中で候補を調べないので、ここで予約する
        private func suggestSoon() {
            DispatchQueue.main.async { [weak self] in self?.suggest() }
        }

        // MARK: 入力補完

        private func suggest() {
            guard let view = textView, isPython, settings.complete, view.isFirstResponder,
                  view.markedTextRange == nil, view.selectedRange.length == 0 else {
                bridge.hideCompletions()
                return
            }
            let text = view.text as NSString
            let position = view.selectedRange.location
            let before = text.substring(to: position)
            let lastLine = before.components(separatedBy: "\n").last ?? ""

            let finder = try! NSRegularExpression(
                pattern: #"(?:([\p{L}_][\p{L}\p{N}_]*(?:\.[\p{L}_][\p{L}\p{N}_]*)*)\.)?([\p{L}_][\p{L}\p{N}_]*)?$"#)
            let lineText = lastLine as NSString
            var base = ""
            var prefix = ""
            if let m = finder.firstMatch(in: lastLine, range: NSRange(location: 0, length: lineText.length)) {
                if m.range(at: 1).location != NSNotFound { base = lineText.substring(with: m.range(at: 1)) }
                if m.range(at: 2).location != NSNotFound { prefix = lineText.substring(with: m.range(at: 2)) }
            }
            let enough = !base.isEmpty && prefix.isEmpty ? settings.dot : prefix.count >= settings.min
            let next = position < text.length ? text.substring(with: NSRange(location: position, length: 1)) : ""
            let orphanDot = base.isEmpty && String(lastLine.dropLast(prefix.count)).hasSuffix(".")
            if !enough || (base.isEmpty && prefix.isEmpty) || orphanDot
                || Syntax.matches("^[\\p{L}\\p{N}_]", next) || !Syntax.context(before).isEmpty {
                bridge.hideCompletions()
                return
            }

            bridge.request += 1
            let request = bridge.request
            let source: String = view.text
            model.runner.complete(source: source, base: base, prefix: prefix) { [weak self] items in
                guard let self, let view = self.textView, request == self.bridge.request,
                      view.text == source, view.selectedRange.location == position,
                      let cursor = view.selectedTextRange?.start else { return }
                let rect = view.caretRect(for: cursor)
                self.bridge.caret = rect.offsetBy(dx: 0, dy: -view.contentOffset.y)
                self.bridge.wordLength = (prefix as NSString).length
                self.bridge.selected = 0
                self.shownAt = position
                self.bridge.completions = items
            }
        }

        private func completionKey(_ input: String) {
            let count = bridge.completions.count
            if count == 0 { return }
            if input == UIKeyCommand.inputEscape {
                bridge.hideCompletions()
            } else {
                let step = input == UIKeyCommand.inputDownArrow ? 1 : -1
                bridge.selected = (bridge.selected + step + count) % count
            }
        }

        func accept(_ i: Int) {
            guard let view = textView, bridge.completions.indices.contains(i) else { return }
            let name = bridge.completions[i].name
            let end = view.selectedRange.location
            let start = max(end - bridge.wordLength, 0)
            bridge.hideCompletions()
            replace(NSRange(location: start, length: end - start), with: name,
                    cursor: start + (name as NSString).length, suggestAfter: false)
            typed = false
        }
    }
}
