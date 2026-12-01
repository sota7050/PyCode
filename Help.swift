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
                HintTopicView(model: model, topicID: topic.id, close: close)
            } label: {
                Label(topic.title, systemImage: topic.icon)
            }
        }
        .navigationTitle(L("ヒント", "Hints"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct HintTopicView: View {
    @ObservedObject var model: AppModel
    let topicID: String
    let close: () -> Void
    @State private var copied = -1

    var body: some View {
        let topic = HintTopic.all.first { $0.id == topicID }
        let parts = topic?.parts ?? []
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 24) {
                ForEach(parts.indices, id: \.self) { i in
                    partView(parts[i], number: i)
                }
            }
            .frame(maxWidth: 720, alignment: .leading)
            .padding(16)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle(topic?.title ?? "")
        .navigationBarTitleDisplayMode(.inline)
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
                HStack(spacing: 12) {
                    Button {
                        UIPasteboard.general.string = code
                        copied = number
                    } label: {
                        Label(copied == number ? L("コピーしました", "Copied") : L("コピー", "Copy"),
                              systemImage: "doc.on.doc")
                    }
                    if part.canTry {
                        Button {
                            model.addExample(code)
                            close()
                        } label: {
                            Label(L("新しいタブで試す", "Try in new tab"), systemImage: "play.rectangle")
                        }
                    }
                }
                .buttonStyle(.bordered)
                .font(.subheadline)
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
        [pythonTopic, screenTopic, shapesTopic, textTopic, inputTopic, mediaTopic, motionTopic, hapticsTopic, standardTopic, numpyTopic, matplotlibTopic, librariesTopic, troubleTopic]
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
        ]
        return HintTopic(id: "python", title: L("Pythonの基本の書き方", "Python basics"),
                         icon: "chevron.left.forwardslash.chevron.right", parts: parts)
    }

    private static var screenTopic: HintTopic {
        let parts: [HintPart] = [
            HintPart(title: L("基本の形", "Basic structure"),
                     text: L("1. set_mode で画面を作る 2. くり返しの中で出来事を調べる 3. 画面を塗って、かく 4. flip で表示する 5. tick で速さを決める、の順です。",
                       "1. Create the screen with set_mode. 2. Check events in a loop. 3. Fill and draw. 4. Show with flip. 5. Control speed with tick."),
                     code: L(HintCode.code12, HintCode.code13), canTry: true),
            HintPart(title: L("画面の大きさと全画面", "Screen size and full screen"),
                     text: L("set_mode((0, 0)) は画面いっぱいになります。get_size で大きさが分かります。大きい画面では、角の ■ ボタンで停止します。色は (赤, 緑, 青) を 0〜255 で指定します。左上が (0, 0) で、右と下へ行くほど数が大きくなります。",
                       "set_mode((0, 0)) uses the whole screen. get_size returns the size. On a large screen, stop with the square button in the corner. A color is (red, green, blue), each 0 to 255. (0, 0) is the top left; numbers grow to the right and downward."),
                     code: HintCode.code14, canTry: true),
        ]
        return HintTopic(id: "screen", title: L("pygame: 画面の表示", "pygame: Showing a screen"),
                         icon: "display", parts: parts)
    }

    private static var shapesTopic: HintTopic {
        let parts: [HintPart] = [
            HintPart(title: L("いろいろな図形", "Common shapes"),
                     text: L("どれも「かく場所, 色, 形」の順です。最後に width(線の太さ)を付けると、中を塗らずに線だけになります。",
                       "The order is: surface, color, shape. Add width (line thickness) at the end to draw only the outline."),
                     code: L(HintCode.code15, HintCode.code16), canTry: true),
            HintPart(title: L("動かす(Rect)", "Moving things (Rect)"),
                     text: L("Rect は四角の場所と大きさをまとめたものです。colliderect で重なりを調べられます。",
                       "A Rect holds the position and size of a rectangle. colliderect checks whether two overlap."),
                     code: HintCode.code17, canTry: true),
        ]
        return HintTopic(id: "shapes", title: L("pygame: 図形のかき方", "pygame: Drawing shapes"),
                         icon: "square.on.circle", parts: parts)
    }

    private static var textTopic: HintTopic {
        let parts: [HintPart] = [
            HintPart(title: L("pygame.font を使う", "Using pygame.font"),
                     text: L("render で文字の画像を作り、blit で画面にはります。get_rect(center=...) で中央に置けます。",
                       "render makes an image of the text and blit places it on the screen. get_rect(center=...) centers it."),
                     code: HintCode.code18, canTry: true),
            HintPart(title: L("pygame.freetype を使う", "Using pygame.freetype"),
                     text: L("render_to で、画面に直接かけます。render は (画像, 大きさ) の2つを返します。このアプリでは、pygame.font を使って同じ書き方ができるようにしています。",
                       "render_to draws directly on the screen. render returns two things: (image, rect). In this app, freetype is rebuilt on top of pygame.font with the same way of writing."),
                     code: HintCode.code19, canTry: true),
            HintPart(title: L("日本語を出すには", "Japanese and other characters"),
                     text: L("最初から入っている文字の形(フォント)では、日本語は表示できません(□などになります)。日本語に対応した .ttf や .otf のフォントを作業フォルダーに入れて、pygame.font.Font(\"ファイル名\", 32) のように指定してください。print の文字は、そのまま日本語を表示できます。",
                       "The built-in font cannot show Japanese and some other characters (you may see boxes). Put a .ttf or .otf font that supports them in your work folder and use pygame.font.Font(\"filename\", 32). print can show them without this."),
                     code: nil, canTry: false),
        ]
        return HintTopic(id: "text", title: L("pygame: 文字の出し方", "pygame: Showing text"),
                         icon: "textformat", parts: parts)
    }

    private static var inputTopic: HintTopic {
        let parts: [HintPart] = [
            HintPart(title: L("タッチ(マウス)", "Touch (mouse)"),
                     text: L("指1本の操作は、マウスの出来事として受け取れます。複数の指は FINGERDOWN などを使います。FINGER の x, y は 0〜1 なので、画面の大きさをかけます。",
                       "One finger works like a mouse. For several fingers use FINGERDOWN and related events. Their x and y are 0 to 1, so multiply by the screen size."),
                     code: HintCode.code20, canTry: true),
            HintPart(title: L("キーボード", "Keyboard"),
                     text: L("外付けキーボードがあるときに使えます。押し続けは key.get_pressed で調べます。",
                       "Works with a hardware keyboard. Use key.get_pressed for keys that are held down."),
                     code: HintCode.code21, canTry: true),
        ]
        return HintTopic(id: "input", title: L("pygame: タッチとキーボード", "pygame: Touch and keyboard"),
                         icon: "hand.tap", parts: parts)
    }

    private static var mediaTopic: HintTopic {
        let parts: [HintPart] = [
            HintPart(title: L("画像", "Images"),
                     text: L("画像のファイルは作業フォルダーに入れます。pygame.image.load(\"cat.png\").convert_alpha() で読み、blit で表示します。transform.scale で大きさ、transform.rotate で向きを変えられます。",
                       "Put image files in your work folder. Load with pygame.image.load(\"cat.png\").convert_alpha() and show with blit. Use transform.scale to resize and transform.rotate to turn."),
                     code: HintCode.code22, canTry: false),
            HintPart(title: L("音", "Sound"),
                     text: L("音のファイルは pygame.mixer.Sound(\"a.wav\").play() で鳴らせます。下の例は、音を計算で作ります。iPhoneやiPadでは、画面を一度タップするまで音が出ないことがあります。マナーモードも確かめてください。",
                       "Play a sound file with pygame.mixer.Sound(\"a.wav\").play(). The example below creates a sound by calculation. On iPhone and iPad you may need to tap the screen once before sound plays. Also check silent mode."),
                     code: L(HintCode.code23, HintCode.code24), canTry: true),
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
                     code: HintCode.code25, canTry: true),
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
                     code: HintCode.code26, canTry: true),
        ]
        return HintTopic(id: "haptics", title: L("独自モジュール haptics(振動)", "Built-in module: haptics"),
                         icon: "iphone.radiowaves.left.and.right", parts: parts)
    }

    private static var standardTopic: HintTopic {
        let parts: [HintPart] = [
            HintPart(title: L("time(時間)", "time"),
                     text: L("sleep で少し待ち、perf_counter でかかった時間を測ります。",
                       "sleep waits a moment. perf_counter measures how long something takes."),
                     code: L(HintCode.code27, HintCode.code28), canTry: true),
            HintPart(title: L("random と math", "random and math"),
                     text: "",
                     code: HintCode.code29, canTry: true),
            HintPart(title: L("datetime・json・collections", "datetime, json, collections"),
                     text: "",
                     code: HintCode.code30, canTry: true),
        ]
        return HintTopic(id: "standard", title: L("よく使うモジュール", "Handy standard modules"),
                         icon: "shippingbox", parts: parts)
    }

    private static var numpyTopic: HintTopic {
        let parts: [HintPart] = [
            HintPart(title: L("基本", "Basics"),
                     text: L("たくさんの数をまとめて、すばやく計算できます。初めて使うときは、読み込みに少し時間がかかります。",
                       "Calculate with many numbers at once, quickly. Loading takes a moment the first time."),
                     code: HintCode.code31, canTry: true),
        ]
        return HintTopic(id: "numpy", title: L("NumPy(数の計算)", "NumPy (number crunching)"),
                         icon: "tablecells", parts: parts)
    }

    private static var matplotlibTopic: HintTopic {
        let parts: [HintPart] = [
            HintPart(title: L("グラフを表示する", "Show a chart"),
                     text: L("plt.show() をすると、グラフの画像が出ます。画像は共有ボタンで保存できます。拡大などの操作や、動くアニメーション(FuncAnimation)には対応していません。グラフの中の日本語は表示できないので、英語で書いてください。",
                       "plt.show() displays the chart as a picture. You can save it with the share button. Zooming and animations (FuncAnimation) are not supported. Japanese text inside charts cannot be displayed."),
                     code: HintCode.code32, canTry: true),
            HintPart(title: L("棒グラフ", "Bar chart"),
                     text: "",
                     code: HintCode.code33, canTry: true),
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
                     code: HintCode.code34, canTry: true),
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
    static let code13: String = #"""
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
    static let code14: String = #"""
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
    static let code15: String = #"""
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
    static let code16: String = #"""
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
    static let code17: String = #"""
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
    static let code18: String = #"""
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
    static let code19: String = #"""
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
    static let code20: String = #"""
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
    static let code21: String = #"""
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
    static let code22: String = #"""
        import pygame

        image = pygame.image.load("cat.png").convert_alpha()
        image = pygame.transform.scale(image, (120, 120))
        # screen.blit(image, (x, y))
        """#
    static let code23: String = #"""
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
    static let code24: String = #"""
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
    static let code25: String = #"""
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
    static let code26: String = #"""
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
    static let code27: String = #"""
        import time

        start = time.perf_counter()
        for i in range(3, 0, -1):
            print(i)
            time.sleep(1)
        print("かかった時間", round(time.perf_counter() - start, 1), "秒")
        print(time.strftime("%Y-%m-%d %H:%M:%S"))
        """#
    static let code28: String = #"""
        import time

        start = time.perf_counter()
        for i in range(3, 0, -1):
            print(i)
            time.sleep(1)
        print("Took", round(time.perf_counter() - start, 1), "seconds")
        print(time.strftime("%Y-%m-%d %H:%M:%S"))
        """#
    static let code29: String = #"""
        import math
        import random

        print(random.randint(1, 6))
        print(random.choice(["a", "b", "c"]))
        numbers = list(range(10))
        random.shuffle(numbers)
        print(numbers)
        print(math.sqrt(2), math.pi, math.sin(math.radians(30)))
        """#
    static let code30: String = #"""
        import json
        from collections import Counter
        from datetime import date

        print(date.today())
        text = json.dumps({"score": 10})
        print(json.loads(text)["score"])
        print(Counter("banana").most_common(2))
        """#
    static let code31: String = #"""
        import numpy as np

        a = np.array([1, 2, 3, 4, 5])
        print(a * 2)
        print(a.sum(), a.mean(), a.max())

        grid = np.arange(12).reshape(3, 4)
        print(grid)
        print(grid[1, :], grid.T.shape)
        print(np.linspace(0, 1, 5))
        """#
    static let code32: String = #"""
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
    static let code33: String = #"""
        import matplotlib.pyplot as plt

        plt.bar(["A", "B", "C"], [5, 8, 3])
        plt.title("Score")
        plt.show()
        """#
    static let code34: String = #"""
        import pandas as pd
        import sympy

        table = pd.DataFrame({"name": ["A", "B"], "score": [80, 92]})
        print(table)
        print(table["score"].mean())

        x = sympy.symbols("x")
        print(sympy.solve(x**2 - 5*x + 6, x))
        """#
}
