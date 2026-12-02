import SwiftUI
import UIKit

// MARK: - 言葉を選ぶ

struct LanguagePicker: View {
    @ObservedObject var model: AppModel

    var body: some View {
        Picker("言語 / Language", selection: $model.settings.language) {
            Text(L("端末の設定に合わせる", "System default")).tag("system")
            Text("日本語").tag("ja")
            Text("English").tag("en")
        }
    }
}

// MARK: - 操作説明

private struct GuideItem: Identifiable {
    let icon: String
    let text: String
    var id: String { icon + text }
}

private struct GuidePage: Identifiable {
    let id: Int
    let icon: String
    let title: String
    let items: [GuideItem]
}

struct GuideView: View {
    @ObservedObject var model: AppModel
    let onDone: (() -> Void)?     // 初めて開いたときだけ使う。設定から開いたときは nil
    @Environment(\.dismiss) private var dismiss
    @State private var page = 0

    // ほかのファイルから作れるように、作り方を書いておく
    init(model: AppModel, onDone: (() -> Void)?) {
        self.model = model
        self.onDone = onDone
    }

    private var pages: [GuidePage] {
        let phone = UIDevice.current.userInterfaceIdiom == .phone
        let screen: [GuideItem] = [
            GuideItem(icon: "play.fill", text: L("実行します。実行中は ■ になり、押すと停止します。", "Run. While running it becomes a stop button.")),
            GuideItem(icon: "magnifyingglass", text: L("検索と置換です。", "Find and replace.")),
            GuideItem(icon: "square.and.arrow.down", text: phone ? L("保存します。", "Save.")
                      : L("保存します。となりの上向きの矢印は「別名で保存」です。", "Save. The up arrow next to it is Save As.")),
            GuideItem(icon: phone ? "rectangle.bottomthird.inset.filled" : "sidebar.right",
                      text: L("実行画面(文字やゲーム画面が出る場所)を出したり隠したりします。", "Show or hide the output area (text and game screen).")),
            GuideItem(icon: phone ? "ellipsis.circle" : "gearshape",
                      text: phone
                        ? L("新規ファイル・開く・作業フォルダ・別名で保存・設定は、この中にあります。", "New, Open, Work Folder, Save As and Settings are in this menu.")
                        : L("設定です。ヒントもここから見られます。", "Settings. Hints are here too."))
        ]
        let writing: [GuideItem] = [
            GuideItem(icon: "keyboard", text: L("上の広い場所に、Pythonのプログラムを書きます。書いている途中に出る候補は、押すと入力できます。", "Write Python in the large area. Tap a suggestion to insert it.")),
            GuideItem(icon: "play.fill", text: L("▶ を押すと実行します。print の文字は、実行画面にすぐ表示されます。", "Press the play button to run. Text from print appears right away in the output area.")),
            GuideItem(icon: "gamecontroller", text: L("pygame の画面も表示できます。大きい画面のときは、角の ■ で停止します。", "pygame screens work too. On a large screen, stop with the button in the corner.")),
            GuideItem(icon: "chart.xyaxis.line", text: L("matplotlib の plt.show() で、グラフを表示できます。", "plt.show() from matplotlib displays charts."))
        ]
        let files: [GuideItem] = [
            GuideItem(icon: "doc.badge.plus", text: L("「新規」で新しいファイルを作ります。タブの × で閉じます。", "New creates a file. Close a tab with its x button.")),
            GuideItem(icon: "folder", text: L("「開く」で、端末の中のファイルを開いて、そのまま書きかえられます。実行できるのは .py だけです。", "Open lets you edit files on your device directly. Only .py files can run.")),
            GuideItem(icon: "folder.badge.gearshape", text: L("画像・音・フォント・データなどを使うときは、「作業フォルダ」で、プログラムが入っているフォルダーを選びます。", "To use images, sounds, fonts or data, choose the folder with your program using Work Folder."))
        ]
        let more: [GuideItem] = [
            GuideItem(icon: "lightbulb", text: L("設定の「ヒント」に、Pythonや pygame の書き方、このアプリだけの motion・haptics の使い方があります。例はそのまま試せます。", "Hints in Settings explain Python, pygame, and this app's motion and haptics modules. You can try the examples.")),
            GuideItem(icon: "gearshape", text: L("色や文字の大きさ、言葉なども、設定で変えられます。", "Change colors, text size, language and more in Settings.")),
            GuideItem(icon: "book", text: L("この説明は、設定の「操作説明」からもう一度見られます。", "You can read this guide again from How to use in Settings."))
        ]
        return [
            GuidePage(id: 1, icon: "rectangle.topthird.inset.filled", title: L("ボタンの説明", "Buttons"), items: screen),
            GuidePage(id: 2, icon: "play.circle", title: L("書いて実行する", "Write and run"), items: writing),
            GuidePage(id: 3, icon: "folder", title: L("ファイル", "Files"), items: files),
            GuidePage(id: 4, icon: "lightbulb", title: L("困ったときは", "Need help?"), items: more)
        ]
    }

    var body: some View {
        let all = pages
        let last = all.count   // 0ページ目は言葉を選ぶページ
        VStack(spacing: 0) {
            TabView(selection: $page) {
                languagePage.tag(0)
                ForEach(all) { item in
                    pageView(item).tag(item.id)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))
            .id(model.langRevision)

            HStack {
                Button(L("戻る", "Back")) { withAnimation { page -= 1 } }
                    .opacity(page > 0 ? 1 : 0)
                    .disabled(page == 0)
                Spacer()
                Button {
                    if page < last {
                        withAnimation { page += 1 }
                    } else if let onDone {
                        onDone()
                    } else {
                        dismiss()
                    }
                } label: {
                    Text(page < last ? L("次へ", "Next") : (onDone != nil ? L("始める", "Start") : L("閉じる", "Close")))
                        .frame(minWidth: 90)
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
        }
        .navigationTitle(L("操作説明", "How to use"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                if let onDone {
                    Button(L("スキップ", "Skip")) { onDone() }
                }
            }
        }
    }

    private var languagePage: some View {
        ScrollView {
            VStack(spacing: 14) {
                Image(systemName: "globe").font(.system(size: 44))
                Text("言語を選んでください\nChoose your language")
                    .font(.title3.bold())
                    .multilineTextAlignment(.center)
                ForEach(["system", "ja", "en"], id: \.self) { choice in
                    Button {
                        model.settings.language = choice
                    } label: {
                        HStack {
                            Text(choice == "ja" ? "日本語" : choice == "en" ? "English" : "端末の設定に合わせる / System default")
                            Spacer()
                            if model.settings.language == choice {
                                Image(systemName: "checkmark")
                            }
                        }
                        .padding(14)
                        .frame(maxWidth: 420)
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.secondary.opacity(0.5)))
                        .contentShape(Rectangle())
                    }
                }
                Text(L("あとから設定で変えられます。", "You can change this later in Settings."))
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
            .padding(24)
            .padding(.bottom, 40)
            .frame(maxWidth: .infinity)
        }
    }

    private func pageView(_ item: GuidePage) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 10) {
                    Image(systemName: item.icon).font(.title)
                    Text(item.title).font(.title2.bold())
                }
                ForEach(item.items) { row in
                    HStack(alignment: .top, spacing: 14) {
                        Image(systemName: row.icon).font(.title3).frame(width: 34)
                        Text(row.text).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .frame(maxWidth: 560, alignment: .leading)
            .padding(24)
            .padding(.bottom, 40)
            .frame(maxWidth: .infinity)
        }
    }
}

// MARK: - ヒント

struct HintPart {
    let title: String
    let text: String
    let code: String?
    let canTry: Bool     // 新しいタブで、そのまま試せる例なら true
}

struct HintTopic: Identifiable {
    let id: String
    let title: String
    let icon: String
    let parts: [HintPart]
}

struct HintView: View {
    @ObservedObject var model: AppModel
    let close: () -> Void     // 設定の画面を閉じる

    var body: some View {
        List(HintTopic.all) { topic in
            NavigationLink {
                HintTopicView(model: model, runner: model.hintRunner, topicID: topic.id, close: close)
            } label: {
                Label(topic.title, systemImage: topic.icon)
            }
        }
        .id(model.langRevision)
        .navigationTitle(L("ヒント", "Hints"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct HintTopicView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var runner: Runner      // ヒント専用の実行部分(エディタの実行とは別)
    let topicID: String
    let close: () -> Void
    @State private var copied = -1
    @State private var ran = -1             // 今ここで実行した例の番号
    @State private var width: CGFloat = 360

    // 画面を出す場所の大きさ
    private var box: CGSize {
        let w = max(min(width - 32, 560), 200)
        return CGSize(width: w, height: w * 0.75)
    }

    var body: some View {
        let topic = HintTopic.all.first { $0.id == topicID }
        let parts = topic?.parts ?? []
        let busy = runner.running && runner.hasScreen
        GeometryReader { outer in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 24) {
                    ForEach(parts.indices, id: \.self) { i in
                        partView(parts[i], number: i)
                    }
                }
                .frame(maxWidth: 720, alignment: .leading)
                .padding(16)
                .frame(maxWidth: .infinity)
                .id(model.langRevision)
            }
            .scrollDisabled(busy)     // ゲーム画面をなぞる間は、ページが動かないようにする
            .onAppear { width = outer.size.width }
            .onChange(of: outer.size.width) { width = $0 }
        }
        .navigationTitle(topic?.title ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { if runner.running { runner.stop() } }
    }

    private func partView(_ part: HintPart, number: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(part.title).font(.headline)
            if !part.text.isEmpty {
                Text(part.text).fixedSize(horizontal: false, vertical: true)
            }
            if let code = part.code {
                ScrollView(.horizontal) {
                    Text(code)
                        .font(.system(size: 13, design: .monospaced))
                        .textSelection(.enabled)
                        .fixedSize(horizontal: true, vertical: true)
                        .padding(12)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.secondary.opacity(0.12))
                .cornerRadius(8)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        Button {
                            UIPasteboard.general.string = code
                            copied = number
                        } label: {
                            Label(copied == number ? L("コピーしました", "Copied") : L("コピー", "Copy"),
                                  systemImage: "doc.on.doc")
                        }
                        if part.canTry {
                            if ran == number && runner.running {
                                Button { runner.stop() } label: {
                                    Label(L("停止", "Stop"), systemImage: "stop.fill")
                                }
                            } else {
                                Button { runHere(code, number: number) } label: {
                                    Label(L("ここで実行", "Run here"), systemImage: "play.fill")
                                }
                                .disabled(!runner.ready || runner.running)
                            }
                            if !runner.ready {
                                Text(runner.failed ? L("読み込めませんでした", "Failed to load") : L("準備中…", "Preparing..."))
                                    .font(.footnote).foregroundColor(.secondary)
                            }
                            Button {
                                model.addExample(code)
                                close()
                            } label: {
                                Label(L("新しいタブに入れる", "Open in new tab"), systemImage: "plus.square.on.square")
                            }
                        }
                    }
                }
                .buttonStyle(.bordered)
                .font(.subheadline)
                if part.canTry && ran == number {
                    resultView
                }
            }
        }
    }

    private func runHere(_ code: String, number: Int) {
        ran = number
        runner.setLayout(panel: box, app: box)
        model.runExample(code)
    }

    // この例の結果(画面・文字・グラフ)。エディタの実行結果とは別で、実行のたびに消える
    private var resultView: some View {
        VStack(alignment: .leading, spacing: 8) {
            // 画面がないときは、高さ0にして隠す(中のWeb画面は同じ大きさのまま動かす)
            RunnerView(runner: runner, generation: runner.generation)
                .frame(width: box.width, height: box.height)
                .frame(height: runner.hasScreen ? box.height : 0, alignment: .top)
                .clipped()
                .cornerRadius(runner.hasScreen ? 8 : 0)
            if runner.running && runner.hasScreen {
                Text(L("実行中は、画面をなぞってもページは動きません。「停止」で止めると、動かせます。",
                       "While running, dragging on the screen does not scroll the page. Stop it to scroll."))
                    .font(.footnote).foregroundColor(.secondary)
            }
            Text(L("結果", "Output")).font(.caption).foregroundColor(.secondary)
            let text = String(runner.output.suffix(2500))
            Text(text.isEmpty ? L("(まだ何も出ていません)", "(nothing yet)") : text)
                .font(.system(size: 12, design: .monospaced))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                .background(Color.black.opacity(0.85))
                .foregroundColor(.white)
                .cornerRadius(8)
            ForEach(runner.plots) { plot in
                Image(uiImage: plot.image)
                    .resizable()
                    .scaledToFit()
                    .background(Color.white)
                    .frame(maxWidth: 560)
            }
        }
    }
}

// MARK: - グラフの表示

struct PlotsView: View {
    @ObservedObject var runner: Runner
    @Environment(\.dismiss) private var dismiss

    init(runner: Runner) {
        self.runner = runner
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    ForEach(runner.plots) { plot in
                        VStack(spacing: 6) {
                            Image(uiImage: plot.image)
                                .resizable()
                                .scaledToFit()
                                .background(Color.white)
                            ShareLink(item: Image(uiImage: plot.image),
                                      preview: SharePreview(L("グラフ", "Chart"), image: Image(uiImage: plot.image))) {
                                Label(L("共有・保存", "Share or save"), systemImage: "square.and.arrow.up")
                            }
                        }
                    }
                }
                .padding(12)
            }
            .navigationTitle(L("グラフ", "Charts"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L("閉じる", "Close")) { dismiss() }
                }
            }
        }
    }
}

// MARK: - ヒントの中身

extension HintTopic {
    static var all: [HintTopic] {
        [pythonTopic, wordsTopic, screenTopic, eventsTopic, gameTopic, shapesTopic, textTopic, inputTopic, mediaTopic, motionTopic, hapticsTopic, standardTopic, numpyTopic, matplotlibTopic, librariesTopic, troubleTopic]
    }

    private static var pythonTopic: HintTopic {
        let parts: [HintPart] = [
            HintPart(title: L("表示と変数", "Print and variables"),
                     text: L("print で画面の下に表示します。= で、値に名前を付けます。",
                       "print shows text below the editor. = gives a name to a value."),
                     code: L(HintCode.code0, HintCode.code1), canTry: true),
            HintPart(title: L("計算", "Math"),
                     text: L("// は割り算の整数の答え、% はあまり、** は累乗です。",
                       "// is whole-number division, % is the remainder, ** is power."),
                     code: HintCode.code2, canTry: true),
            HintPart(title: L("条件分け(if)", "Conditions (if)"),
                     text: L("行の終わりの : と、次の行の字下げ(空白)を忘れないようにします。同じかどうかは == で調べます。",
                       "Do not forget the : at the end of the line and the indent on the next line. Use == to compare."),
                     code: L(HintCode.code3, HintCode.code4), canTry: true),
            HintPart(title: L("くり返し(for と while)", "Loops (for and while)"),
                     text: L("range(5) は 0 から 4 までです。while は条件が正しい間くり返し、break で抜けます。",
                       "range(5) means 0 to 4. while repeats as long as the condition is true. break leaves the loop."),
                     code: HintCode.code5, canTry: true),
            HintPart(title: L("関数(def)", "Functions (def)"),
                     text: L("よく使う処理に名前を付けます。return で結果を返します。",
                       "Give a name to code you use often. return sends back a result."),
                     code: HintCode.code6, canTry: true),
            HintPart(title: L("リストと辞書", "Lists and dictionaries"),
                     text: L("リストは順番に並べた入れ物、辞書は名前と値の組の入れ物です。番号は 0 から始まります。",
                       "A list keeps items in order. A dictionary keeps pairs of keys and values. Numbering starts at 0."),
                     code: HintCode.code7, canTry: true),
            HintPart(title: L("クラス", "Classes"),
                     text: L("データと関数をまとめた「設計図」です。self は自分自身を表します。",
                       "A class is a blueprint that groups data and functions. self means the object itself."),
                     code: L(HintCode.code8, HintCode.code9), canTry: true),
            HintPart(title: L("エラーの対処と入力", "Errors and input"),
                     text: L("try の中でエラーが起きると except に進みます。input は入力の画面を出します。",
                       "If an error happens inside try, except runs. input shows a box to type in."),
                     code: L(HintCode.code10, HintCode.code11), canTry: true),
            HintPart(title: L("文字列の使い方", "Working with strings"),
                     text: L("文字は \"\" か '' で囲みます。文字列には、たくさんの便利な機能(メソッド)が付いています。[0] のように番号で1文字を取り出し、[1:4] のように範囲で取り出せます。",
                       "Text goes inside \"\" or ''. Strings come with many handy tools (methods). [0] takes one character and [1:4] takes a range."),
                     code: L(HintCode.code12, HintCode.code13), canTry: true),
            HintPart(title: L("リストの便利な書き方", "Handy list tricks"),
                     text: L("for 文を1行にした「内包表記」、並べかえの sorted、番号つきの enumerate、組にする zip です。",
                       "A one-line for loop (list comprehension), sorted, enumerate for numbering and zip for pairing."),
                     code: L(HintCode.code14, HintCode.code15), canTry: true),
            HintPart(title: L("タプルと取り出し", "Tuples and unpacking"),
                     text: L("(x, y) のように並べたものをタプルといいます。リストと違って、あとから変えられません。pygame の座標や色は、タプルで書きます。",
                       "Values written like (x, y) are a tuple. Unlike a list, it cannot be changed later. pygame uses tuples for positions and colors."),
                     code: L(HintCode.code16, HintCode.code17), canTry: true),
            HintPart(title: L("ファイルの読み書き", "Reading and writing files"),
                     text: L("with open(...) で、ファイルを開きます。作業フォルダーを選んで実行すると、そのフォルダーに保存され、プログラムが終わると iPad・iPhone 側にも反映されます。作業フォルダーを選んでいないときは、実行中だけの一時的な保存になります。",
                       "with open(...) opens a file. If you run with a work folder, the file is saved there and also appears on your device when the program ends. Without a work folder it only lasts during the run."),
                     code: HintCode.code18, canTry: true),
            HintPart(title: L("自分の部品を import する", "Importing your own file"),
                     text: L("作業フォルダーに utils.py を作り、その中に関数を書くと、別のプログラムから import utils で使えます。(作業フォルダーの選びかたは「操作説明」を見てください)",
                       "Create utils.py in your work folder, write functions inside, and use them from another program with import utils. (See the guide for choosing a work folder.)"),
                     code: HintCode.code19, canTry: false),
            HintPart(title: L("if __name__ == \"__main__\"", "if __name__ == \"__main__\""),
                     text: L("「このファイルを直接実行したときだけ動かす」という意味のおまじないです。別のファイルから import されたときは動きません。",
                       "It means \"run this only when this file is run directly\". It does not run when another file imports it."),
                     code: L(HintCode.code20, HintCode.code21), canTry: true),
        ]
        return HintTopic(id: "python", title: L("Pythonの基本の書き方", "Python basics"),
                         icon: "chevron.left.forwardslash.chevron.right", parts: parts)
    }

    private static var wordsTopic: HintTopic {
        let parts: [HintPart] = [
            HintPart(title: L("Pythonの言葉", "Python words"),
                     text: L("・変数: 値に付けた名前。箱のようなもの\n・関数: 名前を付けた一連の命令。print(...) のように ( ) で呼び出す\n・引数: 関数に渡す値。add(2, 3) の 2 と 3\n・戻り値: 関数が返す結果(return で返す)\n・メソッド: 値にくっついた関数。\"abc\".upper() の upper\n・クラス: 設計図。そこから作ったものがオブジェクト\n・字下げ(インデント): 行の頭の空白。同じ空白の行が「ひとかたまり」になる\n・コメント: # から行の終わりまで。プログラムには影響しない\n・リスト [ ]: 順番のある入れ物\n・辞書 { }: 名前と値の組の入れ物\n・タプル ( ): 変えられない並び\n・モジュール: import で使える、部品の集まり\n・例外(エラー): 実行中の失敗。try / except で受け止められる",
                       "- variable: a name given to a value, like a box\n- function: a named group of instructions, called with ( ) like print(...)\n- argument: a value passed to a function (2 and 3 in add(2, 3))\n- return value: the result a function gives back (with return)\n- method: a function attached to a value, like upper in \"abc\".upper()\n- class: a blueprint; things made from it are objects\n- indent: spaces at the start of a line; lines with the same spaces form one block\n- comment: from # to the end of the line; it does not affect the program\n- list [ ]: an ordered container\n- dictionary { }: a container of key and value pairs\n- tuple ( ): a sequence that cannot be changed\n- module: a set of parts you can use with import\n- exception (error): a failure while running; try / except can catch it"),
                     code: nil, canTry: false),
            HintPart(title: L("pygameの言葉", "pygame words"),
                     text: L("・Surface(サーフェス): 絵をかく「紙」。画面(screen)も Surface の1つ\n・blit(ブリット): ある Surface を、別の Surface に貼りつけること\n・Rect(レクト): 四角の場所と大きさ(x, y, width, height)\n・フレーム: 1コマ。くり返し1回で、1コマ進む\n・FPS: 1秒あたりのコマ数。60なら1秒に60コマ\n・イベント: キー・タッチ・閉じるなどの「出来事」\n・座標: 場所。左上が (0, 0)で、右へ x、下へ y が増える\n・RGB: 色を (赤, 緑, 青) の0〜255で表す方法。(255, 0, 0) は赤\n・アルファ: 透け具合。0で透明、255で不透明\n・ラジアン: 角度の単位。180度 = 3.14(π)",
                       "- Surface: a \"sheet of paper\" to draw on. The screen is also a Surface\n- blit: paste one Surface onto another\n- Rect: position and size of a rectangle (x, y, width, height)\n- frame: one picture. Each pass of the loop advances one frame\n- FPS: frames per second. 60 means 60 pictures a second\n- event: something that happens, like a key, a touch or closing\n- coordinates: (0, 0) is the top left; x grows right and y grows down\n- RGB: a color written as (red, green, blue), each 0 to 255. (255, 0, 0) is red\n- alpha: transparency. 0 is clear and 255 is solid\n- radian: a unit of angle. 180 degrees = 3.14 (pi)"),
                     code: nil, canTry: false),
        ]
        return HintTopic(id: "words", title: L("用語のやさしい説明", "Plain-language glossary"),
                         icon: "character.book.closed", parts: parts)
    }

    private static var screenTopic: HintTopic {
        let parts: [HintPart] = [
            HintPart(title: L("基本の形", "Basic structure"),
                     text: L("1. set_mode で画面を作る 2. くり返しの中で出来事を調べる 3. 画面を塗って、かく 4. flip で表示する 5. tick で速さを決める、の順です。",
                       "1. Create the screen with set_mode. 2. Check events in a loop. 3. Fill and draw. 4. Show with flip. 5. Control speed with tick."),
                     code: L(HintCode.code22, HintCode.code23), canTry: true),
            HintPart(title: L("画面の大きさと全画面", "Screen size and full screen"),
                     text: L("set_mode((0, 0)) は画面いっぱいになります。get_size で大きさが分かります。大きい画面では、角の ■ ボタンで停止します。色は (赤, 緑, 青) を 0〜255 で指定します。左上が (0, 0) で、右と下へ行くほど数が大きくなります。",
                       "set_mode((0, 0)) uses the whole screen. get_size returns the size. On a large screen, stop with the square button in the corner. A color is (red, green, blue), each 0 to 255. (0, 0) is the top left; numbers grow to the right and downward."),
                     code: HintCode.code24, canTry: true),
            HintPart(title: L("1行ずつの意味", "Line-by-line meaning"),
                     text: L("いちばん基本の形を、1行ずつ説明します。",
                       "The basic program, explained one line at a time."),
                     code: L(HintCode.code25, HintCode.code26), canTry: true),
            HintPart(title: L("画面まわりの命令の意味", "What the display commands mean"),
                     text: L("pygame.display.set_mode(size, flags)\n  画面を作ります。size は (幅, 高さ)。(0, 0) なら全画面。戻り値の Surface が「画面」です。\n\npygame.display.flip()\n  かいた絵をまとめて画面に出します。これを呼ぶまで、見た目は変わりません。\n\npygame.display.update(rect)\n  変わった四角い範囲だけを更新します。迷ったら flip でかまいません。\n\npygame.display.set_caption(\"題名\")\n  ウィンドウの題名です。このアプリでは見えません。\n\npygame.display.get_surface()\n  今の画面(Surface)を取り出します。\n\nscreen.get_size() / get_width() / get_height()\n  画面の大きさです。\n\npygame.time.Clock().tick(60)\n  1秒に60回までに速さをそろえます。戻り値は、前回からの時間(ミリ秒)です。\n\npygame.time.get_ticks()\n  アプリを始めてからの時間(ミリ秒)です。\n\npygame.quit()\n  pygame を終わらせます。",
                       "pygame.display.set_mode(size, flags)\n  Creates the screen. size is (width, height). (0, 0) means full screen. The returned Surface is \"the screen\".\n\npygame.display.flip()\n  Shows everything you drew. The picture does not change until you call it.\n\npygame.display.update(rect)\n  Updates only the changed rectangle. When unsure, flip is fine.\n\npygame.display.set_caption(\"title\")\n  The window title. It is not visible in this app.\n\npygame.display.get_surface()\n  Gets the current screen (Surface).\n\nscreen.get_size() / get_width() / get_height()\n  The size of the screen.\n\npygame.time.Clock().tick(60)\n  Limits speed to 60 times per second. Returns the time since last call (milliseconds).\n\npygame.time.get_ticks()\n  Milliseconds since the app started.\n\npygame.quit()\n  Shuts pygame down."),
                     code: nil, canTry: false),
            HintPart(title: L("時間を使って動かす(dt)", "Moving by time (dt)"),
                     text: L("clock.tick(60) が返す時間(ミリ秒)を使うと、遅い端末でも同じ速さで動きます。「1秒あたり何ピクセル進むか」で考えます。",
                       "The value from clock.tick(60) is the time in milliseconds. Using it keeps the speed the same on slower devices. Think in pixels per second."),
                     code: HintCode.code27, canTry: true),
            HintPart(title: L("Surface(絵をかく紙)", "Surface (a sheet to draw on)"),
                     text: L("Surface を作って別の紙にかき、blit で画面に貼れます。SRCALPHA を付けると、透明な部分のある紙になります。rotate・scale で、向きや大きさを変えられます。",
                       "Create a Surface, draw on it, then blit it onto the screen. SRCALPHA gives it transparent areas. rotate and scale change its angle and size."),
                     code: HintCode.code28, canTry: true),
        ]
        return HintTopic(id: "screen", title: L("pygame: 画面の表示", "pygame: Showing a screen"),
                         icon: "display", parts: parts)
    }

    private static var eventsTopic: HintTopic {
        let parts: [HintPart] = [
            HintPart(title: L("イベントとは", "What is an event?"),
                     text: L("キーを押した、画面にさわった、閉じるを押した…こうした「出来事」は、pygame.event.get() で、まとめて受け取れます。event.type で種類を調べ、種類ごとにある値(event.pos など)を使います。下の例は、さわったりキーを押したりすると、出来事の名前をそのまま表示します。(30個で終わります)",
                       "Pressing a key, touching the screen, closing... these are events. Take them all with pygame.event.get(). Check event.type for the kind, then use the values it has (such as event.pos). The example prints the name of each event when you touch or press keys. (It ends after 30.)"),
                     code: HintCode.code29, canTry: true),
            HintPart(title: L("種類の一覧(1) マウス・タッチ", "Event list (1): mouse and touch"),
                     text: L("MOUSEBUTTONDOWN … ボタンを押した(指でさわった)\n  event.pos = (x, y)\n  event.button = 1 左 / 2 中 / 3 右 / 4・5 ホイール\nMOUSEBUTTONUP … 離した(同じ値)\nMOUSEMOTION … 動かした(指でなぞった)\n  event.pos = 今の場所\n  event.rel = 前回からの動き (dx, dy)\n  event.buttons = (左, 中, 右) 押しているなら 1\nMOUSEWHEEL … ホイール\n  event.x, event.y = 動いた量\nFINGERDOWN / FINGERMOTION / FINGERUP … 指(複数OK)\n  event.x, event.y = 0〜1 の場所(画面の大きさをかける)\n  event.dx, event.dy = 動き\n  event.finger_id = どの指か\n\niPhone・iPadでは、指1本のなぞり操作は、マウスの操作としても届きます。",
                       "MOUSEBUTTONDOWN ... a button pressed (a finger touched)\n  event.pos = (x, y)\n  event.button = 1 left / 2 middle / 3 right / 4,5 wheel\nMOUSEBUTTONUP ... released (same values)\nMOUSEMOTION ... moved (a finger dragged)\n  event.pos = current position\n  event.rel = movement since last time (dx, dy)\n  event.buttons = (left, middle, right), 1 if pressed\nMOUSEWHEEL ... wheel\n  event.x, event.y = amount\nFINGERDOWN / FINGERMOTION / FINGERUP ... fingers (several allowed)\n  event.x, event.y = position from 0 to 1 (multiply by the screen size)\n  event.dx, event.dy = movement\n  event.finger_id = which finger\n\nOn iPhone and iPad, a one-finger drag also arrives as mouse events."),
                     code: nil, canTry: false),
            HintPart(title: L("種類の一覧(2) キーボードなど", "Event list (2): keyboard and others"),
                     text: L("QUIT … 閉じる(停止)\nKEYDOWN … キーを押した\n  event.key = どのキーか(pygame.K_a, K_SPACE, K_RETURN, K_ESCAPE, K_UP, K_DOWN, K_LEFT, K_RIGHT, K_0〜K_9 など)\n  event.unicode = 入力された文字\n  event.mod = ShiftやCtrlの状態(pygame.KMOD_SHIFT など)\nKEYUP … キーを離した\nTEXTINPUT … 入力された文字(event.text)\nWINDOWFOCUSLOST / WINDOWFOCUSGAINED … 画面から外れた・戻った\nUSEREVENT … 自分で作る出来事(pygame.time.set_timer と組み合わせる)\n\n押し続けているかどうかは、イベントではなく pygame.key.get_pressed()[pygame.K_LEFT] でも調べられます。",
                       "QUIT ... close (stop)\nKEYDOWN ... a key pressed\n  event.key = which key (pygame.K_a, K_SPACE, K_RETURN, K_ESCAPE, K_UP, K_DOWN, K_LEFT, K_RIGHT, K_0 to K_9 ...)\n  event.unicode = the typed character\n  event.mod = state of Shift, Ctrl (pygame.KMOD_SHIFT ...)\nKEYUP ... a key released\nTEXTINPUT ... typed text (event.text)\nWINDOWFOCUSLOST / WINDOWFOCUSGAINED ... left or returned to the screen\nUSEREVENT ... an event you make yourself (use with pygame.time.set_timer)\n\nTo check whether a key is held down, you can also use pygame.key.get_pressed()[pygame.K_LEFT]."),
                     code: nil, canTry: false),
            HintPart(title: L("例: ドラッグして動かす", "Example: drag to move"),
                     text: L("さわった場所が円の中なら「つかんだ」ことにして、なぞると一緒に動きます。マウスでも指でも動きます。",
                       "If you touch inside the circle, it is \"grabbed\" and follows your drag. Works with mouse and finger."),
                     code: HintCode.code30, canTry: true),
            HintPart(title: L("例: マウスの今の状態を直接調べる", "Example: reading the mouse state directly"),
                     text: L("pygame.mouse.get_pos() は今の場所、get_pressed() は押しているかどうかです。くり返しの中で毎回調べます。",
                       "pygame.mouse.get_pos() is the current position and get_pressed() tells whether it is pressed. Check them every loop."),
                     code: HintCode.code31, canTry: true),
            HintPart(title: L("例: 複数の指", "Example: several fingers"),
                     text: L("FINGER の出来事を使うと、指ごとに場所を覚えられます。指ごとに円が出ます。(複数の指が使える端末で試してください)",
                       "FINGER events let you track each finger. A circle appears for each finger. (Try on a device that supports several fingers.)"),
                     code: HintCode.code32, canTry: true),
            HintPart(title: L("例: タイマーのイベント", "Example: timer events"),
                     text: L("pygame.time.set_timer(イベント, ミリ秒) で、決まった間隔で出来事を送れます。",
                       "pygame.time.set_timer(event, milliseconds) sends an event at regular intervals."),
                     code: HintCode.code33, canTry: true),
        ]
        return HintTopic(id: "events", title: L("pygame: イベント(出来事)の種類", "pygame: Events and their types"),
                         icon: "bolt", parts: parts)
    }

    private static var gameTopic: HintTopic {
        let parts: [HintPart] = [
            HintPart(title: L("当たり判定", "Collision checks"),
                     text: L("四角どうしは colliderect、点が四角の中かは collidepoint、円どうしは「中心の距離 < 半径の合計」で調べます。",
                       "Use colliderect for rectangles, collidepoint for a point inside a rectangle, and \"distance between centers < sum of radii\" for circles. "),
                     code: HintCode.code34, canTry: true),
            HintPart(title: L("重力とジャンプ", "Gravity and jumping"),
                     text: L("速さ(vy)に、毎回少しずつ重力を足します。タップ(クリック)でジャンプします。",
                       "Add a little gravity to the speed (vy) every frame. Tap (click) to jump."),
                     code: HintCode.code35, canTry: true),
            HintPart(title: L("ランダムに出して、集める", "Random items to collect"),
                     text: L("random で場所をばらばらにします。さわるとスコアが増えます。",
                       "random scatters positions. Touching adds to your score."),
                     code: HintCode.code36, canTry: true),
        ]
        return HintTopic(id: "game", title: L("pygame: ゲームを作るヒント", "pygame: Game-making tips"),
                         icon: "gamecontroller", parts: parts)
    }

    private static var shapesTopic: HintTopic {
        let parts: [HintPart] = [
            HintPart(title: L("いろいろな図形", "Common shapes"),
                     text: L("どれも「かく場所, 色, 形」の順です。最後に width(線の太さ)を付けると、中を塗らずに線だけになります。",
                       "The order is: surface, color, shape. Add width (line thickness) at the end to draw only the outline."),
                     code: L(HintCode.code37, HintCode.code38), canTry: true),
            HintPart(title: L("動かす(Rect)", "Moving things (Rect)"),
                     text: L("Rect は四角の場所と大きさをまとめたものです。colliderect で重なりを調べられます。",
                       "A Rect holds the position and size of a rectangle. colliderect checks whether two overlap."),
                     code: HintCode.code39, canTry: true),
            HintPart(title: L("色の指定", "Specifying colors"),
                     text: L("色は (赤, 緑, 青) の3つの数(0〜255)です。名前でも指定でき、4つ目の数でアルファ(透け具合)を付けられます。",
                       "A color is three numbers (red, green, blue), 0 to 255. You can also use names, and a fourth number for alpha (transparency)."),
                     code: HintCode.code40, canTry: true),
            HintPart(title: L("Vector2(向きと長さ)", "Vector2 (direction and length)"),
                     text: L("場所や速さを (x, y) 1つの値として計算できます。足し算・かけ算がそのまま使えます。",
                       "Treat a position or speed as one (x, y) value. You can add and multiply directly."),
                     code: HintCode.code41, canTry: true),
        ]
        return HintTopic(id: "shapes", title: L("pygame: 図形のかき方", "pygame: Drawing shapes"),
                         icon: "square.on.circle", parts: parts)
    }

    private static var textTopic: HintTopic {
        let parts: [HintPart] = [
            HintPart(title: L("pygame.font を使う", "Using pygame.font"),
                     text: L("render で文字の画像を作り、blit で画面にはります。get_rect(center=...) で中央に置けます。",
                       "render makes an image of the text and blit places it on the screen. get_rect(center=...) centers it."),
                     code: HintCode.code42, canTry: true),
            HintPart(title: L("pygame.freetype を使う", "Using pygame.freetype"),
                     text: L("render_to で、画面に直接かけます。render は (画像, 大きさ) の2つを返します。このアプリでは、pygame.font を使って同じ書き方ができるようにしています。",
                       "render_to draws directly on the screen. render returns two things: (image, rect). In this app, freetype is rebuilt on top of pygame.font with the same way of writing."),
                     code: HintCode.code43, canTry: true),
            HintPart(title: L("日本語を出すには", "Japanese and other characters"),
                     text: L("最初から入っている文字の形(フォント)では、日本語は表示できません(□などになります)。日本語に対応した .ttf や .otf のフォントを作業フォルダーに入れて、pygame.font.Font(\"ファイル名\", 32) のように指定してください。print の文字は、そのまま日本語を表示できます。",
                       "The built-in font cannot show Japanese and some other characters (you may see boxes). Put a .ttf or .otf font that supports them in your work folder and use pygame.font.Font(\"filename\", 32). print can show them without this."),
                     code: nil, canTry: false),
            HintPart(title: L("文字の位置を決める", "Placing text"),
                     text: L("get_rect で、文字の画像の四角を取り出し、center(中央)・topleft(左上)・midright(右の真ん中)などで位置を決められます。",
                       "get_rect returns the text image's rectangle; set center, topleft, midright and so on to place it."),
                     code: HintCode.code44, canTry: true),
        ]
        return HintTopic(id: "text", title: L("pygame: 文字の出し方", "pygame: Showing text"),
                         icon: "textformat", parts: parts)
    }

    private static var inputTopic: HintTopic {
        let parts: [HintPart] = [
            HintPart(title: L("タッチ(マウス)", "Touch (mouse)"),
                     text: L("指1本の操作は、マウスの出来事として受け取れます。複数の指は FINGERDOWN などを使います。FINGER の x, y は 0〜1 なので、画面の大きさをかけます。",
                       "One finger works like a mouse. For several fingers use FINGERDOWN and related events. Their x and y are 0 to 1, so multiply by the screen size."),
                     code: HintCode.code45, canTry: true),
            HintPart(title: L("キーボード", "Keyboard"),
                     text: L("外付けキーボードがあるときに使えます。押し続けは key.get_pressed で調べます。",
                       "Works with a hardware keyboard. Use key.get_pressed for keys that are held down."),
                     code: HintCode.code46, canTry: true),
        ]
        return HintTopic(id: "input", title: L("pygame: タッチとキーボード", "pygame: Touch and keyboard"),
                         icon: "hand.tap", parts: parts)
    }

    private static var mediaTopic: HintTopic {
        let parts: [HintPart] = [
            HintPart(title: L("画像", "Images"),
                     text: L("画像のファイルは作業フォルダーに入れます。pygame.image.load(\"cat.png\").convert_alpha() で読み、blit で表示します。transform.scale で大きさ、transform.rotate で向きを変えられます。",
                       "Put image files in your work folder. Load with pygame.image.load(\"cat.png\").convert_alpha() and show with blit. Use transform.scale to resize and transform.rotate to turn."),
                     code: HintCode.code47, canTry: false),
            HintPart(title: L("音", "Sound"),
                     text: L("音のファイルは pygame.mixer.Sound(\"a.wav\").play() で鳴らせます。下の例は、音を計算で作ります。iPhoneやiPadでは、画面を一度タップするまで音が出ないことがあります。マナーモードも確かめてください。",
                       "Play a sound file with pygame.mixer.Sound(\"a.wav\").play(). The example below creates a sound by calculation. On iPhone and iPad you may need to tap the screen once before sound plays. Also check silent mode."),
                     code: L(HintCode.code48, HintCode.code49), canTry: true),
        ]
        return HintTopic(id: "media", title: L("pygame: 画像と音", "pygame: Images and sound"),
                         icon: "speaker.wave.2", parts: parts)
    }

    private static var motionTopic: HintTopic {
        let parts: [HintPart] = [
            HintPart(title: L("できること", "What it can do"),
                     text: L("このアプリだけの部品です。import motion で使います。\n\n・is_supported(): 傾きを調べられるなら True\n・start(lock_rotation=True): 調べ始める(画面の向きを固定)\n・stop(): やめる\n・is_ready(): 値が届いていれば True\n・gravity(): 重力の向き (x, y, z)。x は右、y は下、z は画面の奥がプラス。大きさは約1\n・force(): 重力にゆれを足した (x, y, z)\n・shake(): ゆれの強さ(止まっていると約0)\n・tilt(): 傾きの角度(度) (左右, 上下)\n・rotation(): 回る速さ(度/秒) (x, y, z)",
                       "A module made for this app. Use it with import motion.\n\n- is_supported(): True if motion sensors work\n- start(lock_rotation=True): start reading (locks screen rotation)\n- stop(): stop reading\n- is_ready(): True once values have arrived\n- gravity(): direction of gravity (x, y, z). x is right, y is down, z is into the screen. Length is about 1\n- force(): gravity plus shaking (x, y, z)\n- shake(): strength of shaking (about 0 when still)\n- tilt(): angles in degrees (left-right, up-down)\n- rotation(): turning speed in degrees per second (x, y, z)"),
                     code: nil, canTry: false),
            HintPart(title: L("例: 傾けてボールを転がす", "Example: roll a ball by tilting"),
                     text: "",
                     code: HintCode.code50, canTry: true),
        ]
        return HintTopic(id: "motion", title: L("独自モジュール motion(傾き)", "Built-in module: motion"),
                         icon: "iphone.gen3.radiowaves.left.and.right", parts: parts)
    }

    private static var hapticsTopic: HintTopic {
        let parts: [HintPart] = [
            HintPart(title: L("できること", "What it can do"),
                     text: L("このアプリだけの部品です。import haptics で使います。振動できるのは、対応している端末(主にiPhone)だけです。\n\n・is_supported(): 振動できるなら True\n・tap(strength=1.0, sharpness=0.5): 「トン」と1回\n・vibrate(seconds=0.4, strength=1.0, sharpness=0.5): 長く振動\n・pattern([(始める時刻, 長さ, 強さ, するどさ), ...]): 並べて振動。長さ0は「トン」\n・stop(): 止める\n\nstrength(強さ)と sharpness(するどさ)は 0〜1 です。",
                       "A module made for this app. Use it with import haptics. Vibration works only on supported devices (mainly iPhone).\n\n- is_supported(): True if the device can vibrate\n- tap(strength=1.0, sharpness=0.5): one short tap\n- vibrate(seconds=0.4, strength=1.0, sharpness=0.5): a longer vibration\n- pattern([(start, seconds, strength, sharpness), ...]): several in a row. seconds 0 means a tap\n- stop(): stop\n\nstrength and sharpness are 0 to 1."),
                     code: nil, canTry: false),
            HintPart(title: L("例", "Example"),
                     text: "",
                     code: HintCode.code51, canTry: true),
        ]
        return HintTopic(id: "haptics", title: L("独自モジュール haptics(振動)", "Built-in module: haptics"),
                         icon: "iphone.radiowaves.left.and.right", parts: parts)
    }

    private static var standardTopic: HintTopic {
        let parts: [HintPart] = [
            HintPart(title: L("time(時間)", "time"),
                     text: L("sleep で少し待ち、perf_counter でかかった時間を測ります。",
                       "sleep waits a moment. perf_counter measures how long something takes."),
                     code: L(HintCode.code52, HintCode.code53), canTry: true),
            HintPart(title: L("random と math", "random and math"),
                     text: "",
                     code: HintCode.code54, canTry: true),
            HintPart(title: L("datetime・json・collections", "datetime, json, collections"),
                     text: "",
                     code: HintCode.code55, canTry: true),
        ]
        return HintTopic(id: "standard", title: L("よく使うモジュール", "Handy standard modules"),
                         icon: "shippingbox", parts: parts)
    }

    private static var numpyTopic: HintTopic {
        let parts: [HintPart] = [
            HintPart(title: L("基本", "Basics"),
                     text: L("たくさんの数をまとめて、すばやく計算できます。初めて使うときは、読み込みに少し時間がかかります。",
                       "Calculate with many numbers at once, quickly. Loading takes a moment the first time."),
                     code: HintCode.code56, canTry: true),
        ]
        return HintTopic(id: "numpy", title: L("NumPy(数の計算)", "NumPy (number crunching)"),
                         icon: "tablecells", parts: parts)
    }

    private static var matplotlibTopic: HintTopic {
        let parts: [HintPart] = [
            HintPart(title: L("グラフを表示する", "Show a chart"),
                     text: L("plt.show() をすると、グラフの画像が出ます。画像は共有ボタンで保存できます。拡大などの操作や、動くアニメーション(FuncAnimation)には対応していません。グラフの中の日本語は表示できないので、英語で書いてください。",
                       "plt.show() displays the chart as a picture. You can save it with the share button. Zooming and animations (FuncAnimation) are not supported. Japanese text inside charts cannot be displayed."),
                     code: HintCode.code57, canTry: true),
            HintPart(title: L("棒グラフ", "Bar chart"),
                     text: "",
                     code: HintCode.code58, canTry: true),
        ]
        return HintTopic(id: "matplotlib", title: L("matplotlib(グラフ)", "matplotlib (charts)"),
                         icon: "chart.xyaxis.line", parts: parts)
    }

    private static var librariesTopic: HintTopic {
        let parts: [HintPart] = [
            HintPart(title: L("入っているもの", "Included"),
                     text: L("・NumPy: 数の計算\n・matplotlib: グラフ\n・pandas: 表のデータ\n・SciPy: 科学の計算\n・SymPy: 文字式の計算\n・Pillow(PIL): 画像の加工\n・NetworkX: つながり(グラフ理論)\n・Beautiful Soup(bs4): HTMLを読む\n・PyYAML(yaml): 設定ファイル\n・pygame-ce と、Pythonに最初から付いている多くのモジュール\n\nimport と書くだけで使えます。",
                       "- NumPy: number crunching\n- matplotlib: charts\n- pandas: table data\n- SciPy: scientific computing\n- SymPy: symbolic math\n- Pillow (PIL): image editing\n- NetworkX: networks and graph theory\n- Beautiful Soup (bs4): reading HTML\n- PyYAML (yaml): settings files\n- pygame-ce and many modules that come with Python\n\nJust write import to use them."),
                     code: nil, canTry: false),
            HintPart(title: L("pandas と SymPy の例", "pandas and SymPy example"),
                     text: "",
                     code: HintCode.code59, canTry: true),
            HintPart(title: L("使えないもの", "Not available"),
                     text: L("・panda3d: このアプリの仕組みで動く版がないため、使えません\n・pip install などで、あとから追加することはできません\n・tkinter や turtle は使えません\n・インターネットを使う処理は、使えないものと考えてください",
                       "- panda3d: there is no version that works inside this app\n- You cannot add more with pip install\n- tkinter and turtle are not available\n- Treat anything that needs the internet as unavailable"),
                     code: nil, canTry: false),
        ]
        return HintTopic(id: "libraries", title: L("そのほかのライブラリ", "Other libraries"),
                         icon: "books.vertical", parts: parts)
    }

    private static var troubleTopic: HintTopic {
        let parts: [HintPart] = [
            HintPart(title: L("エラーが出た", "When you see an error"),
                     text: L("エラーのいちばん下の行に原因が書いてあります。File \"main.py\", line 3 は、3行目を表します。\n・NameError: 名前のつづりの間違いか、作る前に使っている\n・SyntaxError: : やかっこ、引用符の書き忘れ\n・IndentationError: 字下げがそろっていない\n・FileNotFoundError: 作業フォルダーを選んでいないか、ファイル名が違う\n・ModuleNotFoundError: そのモジュールは入っていない",
                       "The last line of an error shows the cause. File \"main.py\", line 3 means line 3.\n- NameError: a spelling mistake, or the name is used before it is made\n- SyntaxError: a missing : bracket or quote\n- IndentationError: indents do not line up\n- FileNotFoundError: no work folder chosen, or a wrong file name\n- ModuleNotFoundError: that module is not included"),
                     code: nil, canTry: false),
            HintPart(title: L("止まらない・画面が変わらない", "Stuck or screen not updating"),
                     text: L("■ で停止します。重い計算の途中などで ■ を押しても止まらないときは、設定した秒数がたつと強制的に停止します。くり返しの中で画面をかくときは、pygame.display.flip() と clock.tick(60) を忘れないでください。クラスの中の関数に書いた画面の更新は、反映されないことがあります。その場合は、くり返しを、クラスの外に書いてください。",
                       "Stop with the square button. If it does not stop, for example during heavy calculation, the app forces a stop after the number of seconds set in Settings. When drawing in a loop, remember pygame.display.flip() and clock.tick(60). Screen updates written inside class methods may not appear; in that case write the loop outside the class."),
                     code: nil, canTry: false),
            HintPart(title: L("このアプリならではの注意", "Notes specific to this app"),
                     text: L("・pygame.display.set_mode((0, 0)) で全画面になり、角の ■ ボタンで止めます\n・音は、画面を1回さわってから鳴ることがあります\n・input() は、小さな入力ダイアログで受け取ります\n・実行が終わると、ゲーム画面は消えます(設定で残せます)\n・作業フォルダーのファイルを書きかえると、プログラムが終わったあとに元のフォルダーへ戻されます",
                       "- pygame.display.set_mode((0, 0)) makes the screen full size; stop it with the corner button\n- Sound may start only after you touch the screen once\n- input() is received through a small dialog\n- The game screen disappears when the run ends (you can keep it in Settings)\n- Changes to files in the work folder are written back to the original folder when the program ends"),
                     code: nil, canTry: false),
        ]
        return HintTopic(id: "trouble", title: L("困ったとき", "Troubleshooting"),
                         icon: "questionmark.circle", parts: parts)
    }
}

// ヒントに出す、コードの例
private enum HintCode {
    static let code0: String = #"""
        name = "Python"
        age = 10
        print("こんにちは", name)
        print(f"{name}は{age}才です")  # f"..." の中の {名前} は、値に置きかわる
        """#
    static let code1: String = #"""
        name = "Python"
        age = 10
        print("Hello", name)
        print(f"{name} is {age} years old")  # {name} inside f"..." is replaced by the value
        """#
    static let code2: String = #"""
        print(7 + 3, 7 - 3, 7 * 3)
        print(7 / 3)
        print(7 // 3, 7 % 3, 2 ** 10)
        """#
    static let code3: String = #"""
        score = 72
        if score >= 80:
            print("すごい")
        elif score >= 60:
            print("合格")
        else:
            print("もう少し")
        """#
    static let code4: String = #"""
        score = 72
        if score >= 80:
            print("Great")
        elif score >= 60:
            print("Passed")
        else:
            print("Almost")
        """#
    static let code5: String = #"""
        for i in range(5):
            print(i)

        count = 3
        while count > 0:
            print(count)
            count -= 1
        """#
    static let code6: String = #"""
        def add(a, b=1):
            return a + b

        print(add(2, 3))
        print(add(10))
        """#
    static let code7: String = #"""
        fruits = ["apple", "banana"]
        fruits.append("orange")
        print(fruits[0], len(fruits))
        for fruit in fruits:
            print(fruit)

        price = {"apple": 100, "banana": 80}
        price["orange"] = 120
        for key, value in price.items():
            print(key, value)
        """#
    static let code8: String = #"""
        class Dog:
            def __init__(self, name):
                self.name = name

            def bark(self):
                print(self.name, "ワン")

        dog = Dog("ポチ")
        dog.bark()
        """#
    static let code9: String = #"""
        class Dog:
            def __init__(self, name):
                self.name = name

            def bark(self):
                print(self.name, "says woof")

        dog = Dog("Pochi")
        dog.bark()
        """#
    static let code10: String = #"""
        text = input("数を入れてください")
        try:
            number = int(text)
            print(number * 2)
        except ValueError:
            print("数ではありません")
        """#
    static let code11: String = #"""
        text = input("Enter a number")
        try:
            number = int(text)
            print(number * 2)
        except ValueError:
            print("That is not a number")
        """#
    static let code12: String = #"""
        word = "Hello, World"
        print(len(word))              # 文字の数
        print(word.upper(), word.lower())
        print(word[0], word[-1], word[7:])   # 番号と範囲(0から数える。-1は最後)
        print(word.replace("World", "Python"))
        print("a,b,c".split(","))      # 区切って、リストにする
        print("-".join(["x", "y", "z"]))   # リストをつなげて、1つの文字にする
        print(word.startswith("Hello"), "World" in word)
        """#
    static let code13: String = #"""
        word = "Hello, World"
        print(len(word))              # length
        print(word.upper(), word.lower())
        print(word[0], word[-1], word[7:])   # index and range (start at 0; -1 is the last)
        print(word.replace("World", "Python"))
        print("a,b,c".split(","))      # split into a list
        print("-".join(["x", "y", "z"]))   # join a list into one string
        print(word.startswith("Hello"), "World" in word)
        """#
    static let code14: String = #"""
        squares = [n * n for n in range(1, 6)]
        print(squares)
        evens = [n for n in range(10) if n % 2 == 0]
        print(evens)

        names = ["Ann", "Bob", "Cat"]
        for number, name in enumerate(names, start=1):
            print(number, name)
        for name, point in zip(names, [30, 10, 20]):
            print(name, point)

        print(sorted([3, 1, 2], reverse=True))
        print(sorted(names, key=lambda n: n[-1]))   # lambda は、名前のない小さな関数
        """#
    static let code15: String = #"""
        squares = [n * n for n in range(1, 6)]
        print(squares)
        evens = [n for n in range(10) if n % 2 == 0]
        print(evens)

        names = ["Ann", "Bob", "Cat"]
        for number, name in enumerate(names, start=1):
            print(number, name)
        for name, point in zip(names, [30, 10, 20]):
            print(name, point)

        print(sorted([3, 1, 2], reverse=True))
        print(sorted(names, key=lambda n: n[-1]))   # lambda is a small function without a name
        """#
    static let code16: String = #"""
        position = (120, 80)
        x, y = position        # 2つの変数に分けて受け取る
        print(x, y)

        def min_max(values):
            return min(values), max(values)    # 2つの値をまとめて返せる

        low, high = min_max([5, 2, 9])
        print(low, high)

        a, b = 1, 2
        a, b = b, a            # 入れかえ
        print(a, b)
        """#
    static let code17: String = #"""
        position = (120, 80)
        x, y = position        # unpack into two variables
        print(x, y)

        def min_max(values):
            return min(values), max(values)    # return two values at once

        low, high = min_max([5, 2, 9])
        print(low, high)

        a, b = 1, 2
        a, b = b, a            # swap
        print(a, b)
        """#
    static let code18: String = #"""
        with open("memo.txt", "w", encoding="utf-8") as f:
            f.write("line 1\n")
            f.write("line 2\n")

        with open("memo.txt", encoding="utf-8") as f:
            for line in f:
                print(line.strip())
        """#
    static let code19: String = #"""
        # utils.py
        def double(n):
            return n * 2

        # main.py (同じフォルダー / same folder)
        import utils
        print(utils.double(21))
        """#
    static let code20: String = #"""
        def main():
            print("実行されました")

        if __name__ == "__main__":
            main()
        """#
    static let code21: String = #"""
        def main():
            print("running")

        if __name__ == "__main__":
            main()
        """#
    static let code22: String = #"""
        import pygame

        pygame.init()
        screen = pygame.display.set_mode((400, 300))
        clock = pygame.time.Clock()

        running = True
        while running:
            for event in pygame.event.get():
                if event.type == pygame.QUIT:
                    running = False

            screen.fill((30, 30, 60))      # 背景を塗る
            pygame.draw.circle(screen, (255, 200, 0), (200, 150), 40)
            pygame.display.flip()          # 画面に表示する
            clock.tick(60)                 # 1秒に60回まで
        """#
    static let code23: String = #"""
        import pygame

        pygame.init()
        screen = pygame.display.set_mode((400, 300))
        clock = pygame.time.Clock()

        running = True
        while running:
            for event in pygame.event.get():
                if event.type == pygame.QUIT:
                    running = False

            screen.fill((30, 30, 60))      # fill the background
            pygame.draw.circle(screen, (255, 200, 0), (200, 150), 40)
            pygame.display.flip()          # show on screen
            clock.tick(60)                 # up to 60 times per second
        """#
    static let code24: String = #"""
        import pygame

        pygame.init()
        screen = pygame.display.set_mode((0, 0))
        width, height = screen.get_size()
        print(width, height)
        clock = pygame.time.Clock()

        running = True
        while running:
            for event in pygame.event.get():
                if event.type == pygame.QUIT:
                    running = False

            screen.fill((255, 255, 255))
            pygame.draw.rect(screen, (220, 60, 60), (width // 2 - 50, height // 2 - 50, 100, 100))
            pygame.display.flip()
            clock.tick(60)
        """#
    static let code25: String = #"""
        import pygame

        pygame.init()                                  # pygameを使えるようにする
        screen = pygame.display.set_mode((400, 300))  # 幅400・高さ300の画面を作る
        clock = pygame.time.Clock()                  # 速さを決める時計

        running = True
        while running:                                     # 終わるまで、同じ処理をくり返す(1回が1コマ)
            for event in pygame.event.get():               # たまった出来事(キー・タッチなど)を全部受け取る
                if event.type == pygame.QUIT:              # 「閉じる」の出来事が来たら、くり返しをやめる
                    running = False

            screen.fill((30, 30, 60))                      # 画面全体を、1色でぬりつぶす
            pygame.draw.circle(screen, (255, 200, 0), (200, 150), 40)   # 円をかく(場所、色、中心、半径の順)
            pygame.display.flip()                          # かいた絵を、実際の画面に出す
            clock.tick(60)                                 # 1秒に60コマまでにして、速さをそろえる

        pygame.quit()                                      # おしまい
        """#
    static let code26: String = #"""
        import pygame

        pygame.init()                                  # get pygame ready
        screen = pygame.display.set_mode((400, 300))  # create a 400 x 300 screen
        clock = pygame.time.Clock()                  # a clock to control speed

        running = True
        while running:                                     # repeat until finished (each pass is one frame)
            for event in pygame.event.get():               # take all waiting events (keys, touches, ...)
                if event.type == pygame.QUIT:              # when a "close" event comes, stop the loop
                    running = False

            screen.fill((30, 30, 60))                      # fill the whole screen with one color
            pygame.draw.circle(screen, (255, 200, 0), (200, 150), 40)   # draw a circle (surface, color, center, radius)
            pygame.display.flip()                          # show what was drawn on the real screen
            clock.tick(60)                                 # limit to 60 frames per second to keep the speed steady

        pygame.quit()                                      # finish
        """#
    static let code27: String = #"""
        import pygame

        pygame.init()
        screen = pygame.display.set_mode((400, 300))
        clock = pygame.time.Clock()
        x = 20.0
        speed = 120        # 1 second: 120 px

        running = True
        while running:
            for event in pygame.event.get():
                if event.type == pygame.QUIT:
                    running = False

            dt = clock.tick(60) / 1000    # seconds
            x += speed * dt
            if x > 380 or x < 20:
                speed = -speed

            screen.fill((20, 20, 30))
            pygame.draw.circle(screen, (90, 200, 255), (int(x), 150), 20)
            pygame.display.flip()
        """#
    static let code28: String = #"""
        import pygame

        pygame.init()
        screen = pygame.display.set_mode((400, 300))
        clock = pygame.time.Clock()
        card = pygame.Surface((100, 60), pygame.SRCALPHA)
        pygame.draw.rect(card, (255, 120, 80), (0, 0, 100, 60), border_radius=10)
        pygame.draw.circle(card, (255, 255, 255), (50, 30), 14)
        angle = 0

        running = True
        while running:
            for event in pygame.event.get():
                if event.type == pygame.QUIT:
                    running = False

            angle += 2
            turned = pygame.transform.rotate(card, angle)
            screen.fill((30, 30, 50))
            screen.blit(turned, turned.get_rect(center=(200, 150)))   # center
            pygame.display.flip()
            clock.tick(60)
        """#
    static let code29: String = #"""
        import pygame

        pygame.init()
        screen = pygame.display.set_mode((400, 300))
        clock = pygame.time.Clock()
        count = 0
        while count < 30:
            for event in pygame.event.get():
                name = pygame.event.event_name(event.type)
                if name not in ("Unknown", "AudioDeviceAdded"):
                    print(name, event.dict)
                    count += 1
            screen.fill((20, 20, 30))
            pygame.display.flip()
            clock.tick(60)
        """#
    static let code30: String = #"""
        import pygame

        pygame.init()
        screen = pygame.display.set_mode((400, 300))
        clock = pygame.time.Clock()
        x, y, radius = 200, 150, 35
        grabbed = False

        running = True
        while running:
            for event in pygame.event.get():
                if event.type == pygame.QUIT:
                    running = False
                elif event.type == pygame.MOUSEBUTTONDOWN:
                    if (event.pos[0] - x) ** 2 + (event.pos[1] - y) ** 2 <= radius ** 2:
                        grabbed = True
                elif event.type == pygame.MOUSEMOTION and grabbed:
                    x += event.rel[0]
                    y += event.rel[1]
                elif event.type == pygame.MOUSEBUTTONUP:
                    grabbed = False

            screen.fill((20, 20, 30))
            pygame.draw.circle(screen, (255, 120, 90) if grabbed else (90, 200, 255), (x, y), radius)
            pygame.display.flip()
            clock.tick(60)
        """#
    static let code31: String = #"""
        import pygame

        pygame.init()
        screen = pygame.display.set_mode((400, 300))
        clock = pygame.time.Clock()

        running = True
        while running:
            for event in pygame.event.get():
                if event.type == pygame.QUIT:
                    running = False

            position = pygame.mouse.get_pos()
            left, middle, right = pygame.mouse.get_pressed()
            screen.fill((20, 20, 30))
            pygame.draw.circle(screen, (255, 80, 80) if left else (80, 160, 255), position, 25)
            pygame.display.flip()
            clock.tick(60)
        """#
    static let code32: String = #"""
        import pygame

        pygame.init()
        screen = pygame.display.set_mode((400, 300))
        clock = pygame.time.Clock()
        fingers = {}

        running = True
        while running:
            for event in pygame.event.get():
                if event.type == pygame.QUIT:
                    running = False
                elif event.type in (pygame.FINGERDOWN, pygame.FINGERMOTION):
                    fx, fy = screen.get_size()
                    fingers[event.finger_id] = (event.x * fx, event.y * fy)
                elif event.type == pygame.FINGERUP:
                    fingers.pop(event.finger_id, None)

            screen.fill((20, 20, 30))
            for position in fingers.values():
                pygame.draw.circle(screen, (255, 200, 60), position, 30)
            pygame.display.flip()
            clock.tick(60)
        """#
    static let code33: String = #"""
        import pygame

        pygame.init()
        screen = pygame.display.set_mode((400, 300))
        clock = pygame.time.Clock()
        TICK = pygame.USEREVENT + 1
        pygame.time.set_timer(TICK, 1000)    # 1 second
        seconds = 0
        font = pygame.font.Font(None, 80)

        running = True
        while running:
            for event in pygame.event.get():
                if event.type == pygame.QUIT:
                    running = False
                elif event.type == TICK:
                    seconds += 1
                    print(seconds)

            screen.fill((20, 20, 30))
            text = font.render(str(seconds), True, (255, 255, 255))
            screen.blit(text, text.get_rect(center=(200, 150)))
            pygame.display.flip()
            clock.tick(60)
        """#
    static let code34: String = #"""
        import pygame

        pygame.init()
        screen = pygame.display.set_mode((400, 300))
        clock = pygame.time.Clock()
        import math

        player = pygame.Rect(0, 0, 50, 50)
        goal = pygame.Rect(280, 100, 80, 80)
        score = 0
        font = pygame.font.Font(None, 36)

        running = True
        while running:
            for event in pygame.event.get():
                if event.type == pygame.QUIT:
                    running = False

            player.center = pygame.mouse.get_pos()      # follow the finger / mouse
            hit = player.colliderect(goal)
            if hit:
                score += 1
            screen.fill((20, 20, 30))
            pygame.draw.rect(screen, (90, 220, 120) if hit else (200, 200, 200), goal)
            pygame.draw.rect(screen, (255, 160, 60), player)
            screen.blit(font.render(f"hit frames: {score}", True, (255, 255, 255)), (10, 10))
            pygame.display.flip()
            clock.tick(60)
        """#
    static let code35: String = #"""
        import pygame

        pygame.init()
        screen = pygame.display.set_mode((400, 300))
        clock = pygame.time.Clock()
        y, vy = 250.0, 0.0
        GRAVITY, FLOOR = 0.6, 250

        running = True
        while running:
            for event in pygame.event.get():
                if event.type == pygame.QUIT:
                    running = False
                elif event.type == pygame.MOUSEBUTTONDOWN and y >= FLOOR:
                    vy = -12            # jump

            vy += GRAVITY
            y += vy
            if y > FLOOR:
                y, vy = FLOOR, 0

            screen.fill((135, 206, 235))
            pygame.draw.rect(screen, (90, 160, 70), (0, FLOOR + 25, 400, 50))
            pygame.draw.rect(screen, (230, 90, 60), (180, y - 25, 40, 50))
            pygame.display.flip()
            clock.tick(60)
        """#
    static let code36: String = #"""
        import pygame

        pygame.init()
        screen = pygame.display.set_mode((400, 300))
        clock = pygame.time.Clock()
        import random

        font = pygame.font.Font(None, 40)
        score = 0
        coin = pygame.Vector2(random.randint(30, 370), random.randint(30, 270))

        running = True
        while running:
            for event in pygame.event.get():
                if event.type == pygame.QUIT:
                    running = False
                elif event.type == pygame.MOUSEBUTTONDOWN:
                    if coin.distance_to(event.pos) < 30:
                        score += 1
                        coin = pygame.Vector2(random.randint(30, 370), random.randint(30, 270))

            screen.fill((20, 20, 30))
            pygame.draw.circle(screen, (255, 210, 50), coin, 25)
            screen.blit(font.render(f"Score {score}", True, (255, 255, 255)), (10, 10))
            pygame.display.flip()
            clock.tick(60)
        """#
    static let code37: String = #"""
        import pygame

        pygame.init()
        screen = pygame.display.set_mode((400, 300))
        clock = pygame.time.Clock()
        white, red, green, blue = (255, 255, 255), (230, 70, 70), (70, 200, 110), (70, 140, 240)

        running = True
        while running:
            for event in pygame.event.get():
                if event.type == pygame.QUIT:
                    running = False

            screen.fill((30, 30, 40))
            # 四角: (x, y, はば, 高さ)
            pygame.draw.rect(screen, red, (20, 20, 100, 70))
            pygame.draw.rect(screen, white, (140, 20, 100, 70), width=3, border_radius=12)
            # 円: 中心, 半径
            pygame.draw.circle(screen, green, (320, 55), 38)
            # だ円
            pygame.draw.ellipse(screen, blue, (20, 120, 140, 70))
            # 直線: 始まり, 終わり, 太さ
            pygame.draw.line(screen, white, (190, 120), (370, 190), 5)
            # 多角形: 角の場所を並べる
            pygame.draw.polygon(screen, (250, 200, 60), [(80, 210), (140, 285), (20, 285)])
            # 折れ線
            pygame.draw.lines(screen, white, False, [(180, 270), (220, 220), (260, 270), (300, 220)], 3)
            # 弧(角度はラジアン)
            pygame.draw.arc(screen, red, (310, 220, 70, 70), 0, 3.14, 4)
            pygame.display.flip()
            clock.tick(60)
        """#
    static let code38: String = #"""
        import pygame

        pygame.init()
        screen = pygame.display.set_mode((400, 300))
        clock = pygame.time.Clock()
        white, red, green, blue = (255, 255, 255), (230, 70, 70), (70, 200, 110), (70, 140, 240)

        running = True
        while running:
            for event in pygame.event.get():
                if event.type == pygame.QUIT:
                    running = False

            screen.fill((30, 30, 40))
            # Rectangle: (x, y, width, height)
            pygame.draw.rect(screen, red, (20, 20, 100, 70))
            pygame.draw.rect(screen, white, (140, 20, 100, 70), width=3, border_radius=12)
            # Circle: center, radius
            pygame.draw.circle(screen, green, (320, 55), 38)
            # Ellipse
            pygame.draw.ellipse(screen, blue, (20, 120, 140, 70))
            # Line: start, end, thickness
            pygame.draw.line(screen, white, (190, 120), (370, 190), 5)
            # Polygon: list of corner points
            pygame.draw.polygon(screen, (250, 200, 60), [(80, 210), (140, 285), (20, 285)])
            # Connected lines
            pygame.draw.lines(screen, white, False, [(180, 270), (220, 220), (260, 270), (300, 220)], 3)
            # Arc (angles in radians)
            pygame.draw.arc(screen, red, (310, 220, 70, 70), 0, 3.14, 4)
            pygame.display.flip()
            clock.tick(60)
        """#
    static let code39: String = #"""
        import pygame

        pygame.init()
        screen = pygame.display.set_mode((400, 300))
        clock = pygame.time.Clock()
        box = pygame.Rect(20, 120, 50, 50)
        wall = pygame.Rect(300, 80, 30, 140)
        speed = 3

        running = True
        while running:
            for event in pygame.event.get():
                if event.type == pygame.QUIT:
                    running = False

            box.x += speed
            if box.colliderect(wall) or box.left < 0:
                speed = -speed

            screen.fill((20, 20, 30))
            pygame.draw.rect(screen, (80, 180, 255), box)
            pygame.draw.rect(screen, (200, 200, 200), wall)
            pygame.display.flip()
            clock.tick(60)
        """#
    static let code40: String = #"""
        import pygame

        pygame.init()
        screen = pygame.display.set_mode((400, 300))
        clock = pygame.time.Clock()
        colors = [(255, 0, 0), pygame.Color("orange"), pygame.Color("#33cc99"), pygame.Color(40, 80, 255)]

        running = True
        while running:
            for event in pygame.event.get():
                if event.type == pygame.QUIT:
                    running = False

            screen.fill((255, 255, 255))
            for i, color in enumerate(colors):
                pygame.draw.rect(screen, color, (20 + i * 90, 40, 80, 80))
            # alpha: Surface
            glass = pygame.Surface((200, 100), pygame.SRCALPHA)
            glass.fill((0, 0, 0, 90))
            screen.blit(glass, (100, 160))
            pygame.display.flip()
            clock.tick(60)
        """#
    static let code41: String = #"""
        import pygame

        pygame.init()
        screen = pygame.display.set_mode((400, 300))
        clock = pygame.time.Clock()
        position = pygame.Vector2(50, 50)
        velocity = pygame.Vector2(3, 2)

        running = True
        while running:
            for event in pygame.event.get():
                if event.type == pygame.QUIT:
                    running = False

            position += velocity
            if not 10 < position.x < 390:
                velocity.x = -velocity.x
            if not 10 < position.y < 290:
                velocity.y = -velocity.y
            screen.fill((20, 20, 30))
            pygame.draw.circle(screen, (255, 200, 60), position, 10)
            pygame.display.flip()
            clock.tick(60)
        """#
    static let code42: String = #"""
        import pygame

        pygame.init()
        screen = pygame.display.set_mode((400, 300))
        clock = pygame.time.Clock()
        font = pygame.font.Font(None, 48)
        score = 0

        running = True
        while running:
            for event in pygame.event.get():
                if event.type == pygame.QUIT:
                    running = False

            score += 1
            screen.fill((20, 20, 30))
            title = font.render("Hello pygame!", True, (255, 255, 255))
            screen.blit(title, title.get_rect(center=(200, 100)))
            screen.blit(font.render(f"Score: {score}", True, (255, 220, 0)), (20, 220))
            pygame.display.flip()
            clock.tick(60)
        """#
    static let code43: String = #"""
        import pygame
        import pygame.freetype

        pygame.init()
        screen = pygame.display.set_mode((400, 300))
        clock = pygame.time.Clock()
        font = pygame.freetype.Font(None, 36)

        running = True
        while running:
            for event in pygame.event.get():
                if event.type == pygame.QUIT:
                    running = False

            screen.fill((20, 20, 30))
            font.render_to(screen, (30, 40), "render_to", (255, 255, 255))
            font.render_to(screen, (30, 100), "small text", (120, 220, 255), size=22)
            image, rect = font.render("render", (255, 200, 0))
            screen.blit(image, (30, 160))
            pygame.display.flip()
            clock.tick(60)
        """#
    static let code44: String = #"""
        import pygame

        pygame.init()
        screen = pygame.display.set_mode((400, 300))
        clock = pygame.time.Clock()
        font = pygame.font.Font(None, 40)

        running = True
        while running:
            for event in pygame.event.get():
                if event.type == pygame.QUIT:
                    running = False

            screen.fill((20, 20, 30))
            for name, color in [("topleft", (255, 120, 120)), ("center", (120, 255, 160)), ("bottomright", (120, 180, 255))]:
                image = font.render(name, True, color)
                rect = image.get_rect()
                setattr(rect, name, {"topleft": (10, 10), "center": (200, 150), "bottomright": (390, 290)}[name])
                screen.blit(image, rect)
            pygame.display.flip()
            clock.tick(60)
        """#
    static let code45: String = #"""
        import pygame

        pygame.init()
        screen = pygame.display.set_mode((400, 300))
        clock = pygame.time.Clock()
        pos = (200, 150)

        running = True
        while running:
            for event in pygame.event.get():
                if event.type == pygame.QUIT:
                    running = False
                elif event.type == pygame.MOUSEBUTTONDOWN:
                    pos = event.pos
                elif event.type == pygame.MOUSEMOTION and event.buttons[0]:
                    pos = event.pos
                elif event.type == pygame.FINGERDOWN:
                    print("finger", event.finger_id, event.x * 400, event.y * 300)

            screen.fill((20, 20, 30))
            pygame.draw.circle(screen, (255, 200, 0), pos, 25)
            pygame.display.flip()
            clock.tick(60)
        """#
    static let code46: String = #"""
        import pygame

        pygame.init()
        screen = pygame.display.set_mode((400, 300))
        clock = pygame.time.Clock()
        x = 200

        running = True
        while running:
            for event in pygame.event.get():
                if event.type == pygame.QUIT:
                    running = False
                elif event.type == pygame.KEYDOWN and event.key == pygame.K_SPACE:
                    x = 200

            keys = pygame.key.get_pressed()
            x += (keys[pygame.K_RIGHT] - keys[pygame.K_LEFT]) * 5

            screen.fill((20, 20, 30))
            pygame.draw.rect(screen, (90, 200, 120), (x - 20, 130, 40, 40))
            pygame.display.flip()
            clock.tick(60)
        """#
    static let code47: String = #"""
        import pygame

        image = pygame.image.load("cat.png").convert_alpha()
        image = pygame.transform.scale(image, (120, 120))
        # screen.blit(image, (x, y))
        """#
    static let code48: String = #"""
        import array
        import math
        import pygame

        pygame.mixer.pre_init(44100, -16, 1)
        pygame.init()
        screen = pygame.display.set_mode((300, 200))
        clock = pygame.time.Clock()
        rate, _, channels = pygame.mixer.get_init()

        samples = array.array("h")
        for n in range(int(rate * 0.3)):
            value = int(12000 * math.sin(math.tau * 660 * n / rate) * math.exp(-n / rate * 12))
            samples.extend([value] * channels)
        beep = pygame.mixer.Sound(buffer=samples.tobytes())

        running = True
        while running:
            for event in pygame.event.get():
                if event.type == pygame.QUIT:
                    running = False
                if event.type == pygame.MOUSEBUTTONDOWN:
                    beep.play()          # タップすると鳴る
            screen.fill((40, 40, 60))
            pygame.display.flip()
            clock.tick(60)
        """#
    static let code49: String = #"""
        import array
        import math
        import pygame

        pygame.mixer.pre_init(44100, -16, 1)
        pygame.init()
        screen = pygame.display.set_mode((300, 200))
        clock = pygame.time.Clock()
        rate, _, channels = pygame.mixer.get_init()

        samples = array.array("h")
        for n in range(int(rate * 0.3)):
            value = int(12000 * math.sin(math.tau * 660 * n / rate) * math.exp(-n / rate * 12))
            samples.extend([value] * channels)
        beep = pygame.mixer.Sound(buffer=samples.tobytes())

        running = True
        while running:
            for event in pygame.event.get():
                if event.type == pygame.QUIT:
                    running = False
                if event.type == pygame.MOUSEBUTTONDOWN:
                    beep.play()          # plays when tapped
            screen.fill((40, 40, 60))
            pygame.display.flip()
            clock.tick(60)
        """#
    static let code50: String = #"""
        import pygame
        import motion

        pygame.init()
        screen = pygame.display.set_mode((0, 0))
        width, height = screen.get_size()
        clock = pygame.time.Clock()
        x, y = width / 2, height / 2
        vx = vy = 0.0
        motion.start()

        running = True
        while running:
            for event in pygame.event.get():
                if event.type == pygame.QUIT:
                    running = False

            gx, gy, gz = motion.gravity()
            vx = (vx + gx) * 0.98
            vy = (vy + gy) * 0.98
            x = max(30, min(width - 30, x + vx))
            y = max(30, min(height - 30, y + vy))

            screen.fill((255, 255, 255))
            pygame.draw.circle(screen, (230, 80, 60), (x, y), 30)
            pygame.display.flip()
            clock.tick(60)

        motion.stop()
        """#
    static let code51: String = #"""
        import time
        import haptics

        print(haptics.is_supported())
        haptics.tap()
        time.sleep(0.5)
        haptics.vibrate(0.5, strength=0.8)
        time.sleep(0.8)
        haptics.pattern([(0, 0, 1.0, 0.8), (0.15, 0, 0.6, 0.8), (0.3, 0.3, 0.4, 0.2)])
        time.sleep(0.8)
        """#
    static let code52: String = #"""
        import time

        start = time.perf_counter()
        for i in range(3, 0, -1):
            print(i)
            time.sleep(1)
        print("かかった時間", round(time.perf_counter() - start, 1), "秒")
        print(time.strftime("%Y-%m-%d %H:%M:%S"))
        """#
    static let code53: String = #"""
        import time

        start = time.perf_counter()
        for i in range(3, 0, -1):
            print(i)
            time.sleep(1)
        print("Took", round(time.perf_counter() - start, 1), "seconds")
        print(time.strftime("%Y-%m-%d %H:%M:%S"))
        """#
    static let code54: String = #"""
        import math
        import random

        print(random.randint(1, 6))
        print(random.choice(["a", "b", "c"]))
        numbers = list(range(10))
        random.shuffle(numbers)
        print(numbers)
        print(math.sqrt(2), math.pi, math.sin(math.radians(30)))
        """#
    static let code55: String = #"""
        import json
        from collections import Counter
        from datetime import date

        print(date.today())
        text = json.dumps({"score": 10})
        print(json.loads(text)["score"])
        print(Counter("banana").most_common(2))
        """#
    static let code56: String = #"""
        import numpy as np

        a = np.array([1, 2, 3, 4, 5])
        print(a * 2)
        print(a.sum(), a.mean(), a.max())

        grid = np.arange(12).reshape(3, 4)
        print(grid)
        print(grid[1, :], grid.T.shape)
        print(np.linspace(0, 1, 5))
        """#
    static let code57: String = #"""
        import matplotlib.pyplot as plt
        import numpy as np

        x = np.linspace(0, 10, 100)
        plt.plot(x, np.sin(x), label="sin")
        plt.plot(x, np.cos(x), label="cos")
        plt.title("Waves")
        plt.xlabel("x")
        plt.legend()
        plt.show()
        """#
    static let code58: String = #"""
        import matplotlib.pyplot as plt

        plt.bar(["A", "B", "C"], [5, 8, 3])
        plt.title("Score")
        plt.show()
        """#
    static let code59: String = #"""
        import pandas as pd
        import sympy

        table = pd.DataFrame({"name": ["A", "B"], "score": [80, 92]})
        print(table)
        print(table["score"].mean())

        x = sympy.symbols("x")
        print(sympy.solve(x**2 - 5*x + 6, x))
        """#
}
