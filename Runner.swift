import SwiftUI
import WebKit

struct Plot: Identifiable {
    let id = UUID()
    let image: UIImage
}

// Pythonの実行とゲーム画面。ここだけはWeb表示の部品(WKWebView)を使う
@MainActor
final class Runner: NSObject, ObservableObject, WKScriptMessageHandler, WKUIDelegate, WKNavigationDelegate {
    @Published var ready = false
    @Published var failed = false
    @Published var running = false
    @Published var fullScreen = false
    @Published var showPanel = false
    @Published var hasScreen = false    // pygameの画面を出しているか
    @Published var output = ""
    @Published var plots: [Plot] = []      // plt.show() で作ったグラフ
    @Published var showPlots = false
    private var pendingOutput = ""         // 届いて、まだ画面に出していない文字
    private var outputTask: Task<Void, Never>?

    // 作り直した回数。変わると、画面の部品も入れかわる
    @Published var generation = 0

    private(set) var webView: WKWebView
    var settings = AppSettings()
    private var runNumber = 0
    private var stopRequested = false
    private let haptics = Haptics()
    private let motion = Motion()
    private var motionLoop: Task<Void, Never>?
    private var motionSending = false
    private var panelSize = CGSize(width: 400, height: 400)
    private var appSize = CGSize(width: 1180, height: 776)

    override init() {
        webView = Runner.makeWebView()
        super.init()
        setUpWebView()
    }

    private static func makeWebView() -> WKWebView {
        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(LocalFiles(), forURLScheme: "app")
        return WKWebView(frame: CGRect(x: 0, y: 0, width: 400, height: 400), configuration: config)
    }

    private func setUpWebView() {
        webView.configuration.userContentController.add(self, name: "runner")
        webView.uiDelegate = self
        webView.navigationDelegate = self
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.backgroundColor = .clear
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        load()
    }

    // 使い終わったとき(ヒント専用の実行部分など)に、Web画面を片づける
    func shutdown() {
        haptics.stop()
        stopMotion()
        outputTask?.cancel()
        webView.configuration.userContentController.removeScriptMessageHandler(forName: "runner")
        webView.uiDelegate = nil
        webView.navigationDelegate = nil
        webView.stopLoading()
        webView.removeFromSuperview()
    }

    // 読み込みに失敗したときに、もう一度やり直す
    func reload() {
        failed = false
        ready = false
        load()
    }

    private func load() {
        webView.load(URLRequest(url: URL(string: "app://local/runner.html")!))
    }

    private func script(_ body: String, _ arguments: [String: Any] = [:]) {
        webView.callAsyncJavaScript(body, arguments: arguments, in: nil, in: .page, completionHandler: nil)
    }

    func setLayout(panel: CGSize, app: CGSize) {
        panelSize = panel
        appSize = app
        sendLayout()
    }

    private func sendLayout() {
        script("if (window.setLayout) window.setLayout(pw, ph, aw, ah);",
               ["pw": Double(panelSize.width), "ph": Double(panelSize.height),
                "aw": Double(appSize.width), "ah": Double(appSize.height)])
    }

    // プログラムがファイルを変えたときに呼ぶ
    var onFiles: (([[String]]) -> Void)?

    // 届いた文字は、少しだけまとめて画面に出す(1回ずつ描き直すと重いため)。
    // この待ち時間はアプリ側のものなので、Pythonが計算中でも進む
    private func receive(_ text: String) {
        pendingOutput += text
        if pendingOutput.utf8.count > 100_000 { pendingOutput = String(pendingOutput.suffix(20000)) }
        if outputTask != nil { return }
        outputTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 40_000_000)
            if !Task.isCancelled { self?.flushOutput() }
        }
    }

    private func flushOutput() {
        outputTask?.cancel()
        outputTask = nil
        if pendingOutput.isEmpty { return }
        output = String((output + pendingOutput).suffix(20000))
        pendingOutput = ""
    }

    func note(_ text: String) {
        flushOutput()
        output = String((output + text + "\n").suffix(20000))
        showPanel = true
    }

    // 開始・終了のお知らせに使う設定
    private func messageOptions(name: String) -> [String: Any] {
        ["lang": Lang.code, "name": name, "start": settings.startMessage, "versions": settings.startVersions,
         "showName": settings.startName, "time": settings.startTime, "endTime": settings.endTime]
    }

    func run(_ source: String, name: String, project: [String: Any]? = nil) {
        flushOutput()
        plots = []
        showPlots = false
        if settings.clearOnRun {
            output = ""
        } else if !output.isEmpty {
            output += "\n"
        }
        hasScreen = false
        showPanel = true
        running = true
        runNumber += 1
        stopRequested = false
        haptics.stop()
        stopMotion()
        sendLayout()
        webView.becomeFirstResponder()
        // 終わるのを待たずに始める(終わると "done" が届く)
        var folder: Any = NSNull()
        if let project { folder = project }
        script("window.runCode(source, project, options); return null;",
               ["source": source, "project": folder, "options": messageOptions(name: name)])
    }

    func stop() {
        stopRequested = true
        haptics.stop()
        script("window.stopCode(); return null;")
        // 重い計算の途中などで返事がないときは、少し待ってから強制的に止める
        let number = runNumber
        let delay = UInt64(max(settings.stopDelay, 1)) * 1_000_000_000
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: delay)
            guard let self, self.running, self.runNumber == number else { return }
            self.forceStop()
        }
    }

    // 傾きの情報を、1秒に約60回、実行する部分へ送る
    private func startMotion(lockRotation: Bool) {
        motion.start(lockRotation: lockRotation && settings.lockRotation,
                     keepAwake: settings.keepAwake)
        if motionLoop != nil { return }
        motionSending = false
        motionLoop = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                self?.sendMotion()
                try? await Task.sleep(nanoseconds: 16_000_000)
            }
        }
    }

    private func sendMotion() {
        // 前の分が届くまでは送らない(重い計算中にたまらないように)
        guard !motionSending, let values = motion.values() else { return }
        motionSending = true
        webView.callAsyncJavaScript("window.motionData = values; return null;",
                                    arguments: ["values": values], in: nil, in: .page) { [weak self] _ in
            self?.motionSending = false
        }
    }

    private func stopMotion() {
        motionLoop?.cancel()
        motionLoop = nil
        motion.stop()
    }

    // 実行する部分(Web画面)を捨てて、新しく作り直す
    private func forceStop() {
        flushOutput()
        haptics.stop()
        stopMotion()
        let old = webView
        old.configuration.userContentController.removeScriptMessageHandler(forName: "runner")
        old.uiDelegate = nil
        old.navigationDelegate = nil
        old.stopLoading()
        old.removeFromSuperview()
        ready = false
        failed = false
        running = false
        fullScreen = false
        hasScreen = false
        webView = Runner.makeWebView()
        setUpWebView()
        generation += 1
        note(L("--- 返事がないので、強制的に停止しました。次の実行の準備をしています ---",
               "--- No response, so the program was forced to stop. Getting ready for the next run ---"))
    }

    func complete(source: String, base: String, prefix: String,
                  done: @escaping ([Completion]) -> Void) {
        guard ready else { return }
        webView.callAsyncJavaScript(
            "return window.completeCode(source, base, prefix);",
            arguments: ["source": source, "base": base, "prefix": prefix],
            in: nil, in: .page
        ) { result in
            guard case .success(let value) = result,
                  let json = value as? String,
                  let list = try? JSONDecoder().decode([[String]].self, from: Data(json.utf8))
            else { return }
            done(list.compactMap { $0.count == 2 ? Completion(name: $0[0], kind: $0[1]) : nil })
        }
    }

    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage) {
        guard let body = message.body as? [String: Any],
              let type = body["type"] as? String else { return }
        let value = body["value"] as? String ?? ""
        switch type {
        case "loaded":
            sendLayout()
            script("window.hapticsSupported = haptics; window.motionSupported = motion;",
                   ["haptics": Haptics.supported, "motion": motion.supported])
        case "motion":
            if value == "stop" {
                stopMotion()
            } else if !stopRequested && running {
                startMotion(lockRotation: value == "lock")
            }
        case "ready":
            ready = true
        case "failed":
            failed = true
            showPanel = true
        case "out":
            receive(value)
        case "plot":
            if let data = Data(base64Encoded: value), let image = UIImage(data: data) {
                plots.append(Plot(image: image))
                if plots.count > 20 { plots.removeFirst() }   // 多すぎるときは古いものから消す
                showPlots = true
            }
        case "screen":
            showPanel = true
            hasScreen = true
            fullScreen = value == "full"
        case "files":
            if let list = try? JSONDecoder().decode([[String]].self, from: Data(value.utf8)) {
                onFiles?(list)
            }
        case "haptic":
            guard let steps = try? JSONDecoder().decode([[Double]].self, from: Data(value.utf8)) else { break }
            if steps.isEmpty {
                haptics.stop()
            } else if !stopRequested && settings.vibration {
                // 設定の「振動の強さ」をかける
                let power = Double(settings.vibrationPower) / 100
                let adjusted = steps.map { step in
                    step.count == 4 ? [step[0], step[1], min(step[2] * power, 1), step[3]] : step
                }
                do {
                    try haptics.play(adjusted)
                } catch {
                    note(L("振動できませんでした: ", "Could not vibrate: ") + error.localizedDescription)
                }
            }
        case "done":
            flushOutput()
            // 停止ボタンで止めたときは、振動も止める
            if stopRequested { haptics.stop() }
            stopMotion()
            running = false
            fullScreen = false
            if !settings.keepScreen { hasScreen = false }
        default:
            break
        }
    }

    // 重すぎてWeb部分が止まったときは、読み込み直す
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        haptics.stop()
        stopMotion()
        ready = false
        running = false
        fullScreen = false
        hasScreen = false
        flushOutput()
        output += L("実行する部分が止まったため、読み込み直します。\n",
                    "The Python engine stopped, so it is loading again.\n")
        load()
    }

    // お知らせの画面
    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping () -> Void) {
        guard let top = Dialog.topController() else { completionHandler(); return }
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
        top.present(alert, animated: true)
    }

    // 入力の画面(Pythonの input() 用)
    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String,
                 defaultText: String?, initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (String?) -> Void) {
        guard let top = Dialog.topController() else { completionHandler(nil); return }
        let alert = UIAlertController(title: nil, message: prompt, preferredStyle: .alert)
        alert.addTextField { $0.text = defaultText }
        alert.addAction(UIAlertAction(title: L("キャンセル", "Cancel"), style: .cancel) { _ in completionHandler(nil) })
        alert.addAction(UIAlertAction(title: "OK", style: .default) { [weak alert] _ in
            completionHandler(alert?.textFields?.first?.text)
        })
        top.present(alert, animated: true)
    }
}

// ゲーム画面を入れる箱。指でさわっている間は、まわりのスクロールを止めて、
// ゲームの操作(なぞる・ドラッグ)がスクロールに取られないようにする
final class RunnerBox: UIView, UIGestureRecognizerDelegate {
    private weak var frozenScroll: UIScrollView?

    override init(frame: CGRect) {
        super.init(frame: frame)
        let touch = UILongPressGestureRecognizer(target: self, action: #selector(touched(_:)))
        touch.minimumPressDuration = 0
        touch.allowableMovement = .greatestFiniteMagnitude
        touch.cancelsTouchesInView = false
        touch.delaysTouchesBegan = false
        touch.delaysTouchesEnded = false
        touch.delegate = self
        addGestureRecognizer(touch)
    }

    required init?(coder: NSCoder) { fatalError("使いません") }

    @objc private func touched(_ gesture: UILongPressGestureRecognizer) {
        switch gesture.state {
        case .began:
            var view = superview
            while let current = view, !(current is UIScrollView) { view = current.superview }
            if let scroll = view as? UIScrollView, scroll.isScrollEnabled {
                scroll.isScrollEnabled = false
                frozenScroll = scroll
            }
        case .ended, .cancelled, .failed:
            release()
        default:
            break
        }
    }

    private func release() {
        frozenScroll?.isScrollEnabled = true
        frozenScroll = nil
    }

    override func removeFromSuperview() {
        release()
        super.removeFromSuperview()
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
}

struct RunnerView: UIViewRepresentable {
    let runner: Runner
    let generation: Int

    func makeUIView(context: Context) -> UIView {
        let box = RunnerBox()
        place(in: box)
        return box
    }

    static func dismantleUIView(_ box: UIView, coordinator: ()) {
        (box as? RunnerBox)?.removeFromSuperview()
    }

    func updateUIView(_ box: UIView, context: Context) {
        place(in: box)
    }

    @MainActor private func place(in box: UIView) {
        let web = runner.webView
        if web.superview === box { return }
        box.subviews.forEach { $0.removeFromSuperview() }
        web.frame = box.bounds
        web.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        box.addSubview(web)
    }
}

// アプリ内のファイルを app://local/... としてWeb画面に渡す
final class LocalFiles: NSObject, WKURLSchemeHandler {
    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url, let root = Bundle.main.resourceURL else { return }
        let file = root.appendingPathComponent("www" + url.path)
        guard let data = try? Data(contentsOf: file) else {
            task.didFailWithError(URLError(.fileDoesNotExist))
            return
        }
        let types = ["html": "text/html; charset=utf-8", "js": "text/javascript",
                     "mjs": "text/javascript", "wasm": "application/wasm",
                     "json": "application/json"]
        let headers = ["Content-Type": types[file.pathExtension] ?? "application/octet-stream",
                       "Content-Length": String(data.count),
                       "Access-Control-Allow-Origin": "*"]
        let response = HTTPURLResponse(url: url, statusCode: 200,
                                       httpVersion: "HTTP/1.1", headerFields: headers)!
        task.didReceive(response)
        task.didReceive(data)
        task.didFinish()
    }
    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}
}

