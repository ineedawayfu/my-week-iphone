// My week for iPhone: shows the calendar page and does what a page can't, which is saving files and talking to WebUntis.
import UIKit
import WebKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ app: UIApplication, configurationForConnecting session: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let c = UISceneConfiguration(name: nil, sessionRole: session.role)
        c.delegateClass = SceneDelegate.self
        return c
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?
    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let s = scene as? UIWindowScene else { return }
        let w = UIWindow(windowScene: s)
        w.rootViewController = Main()
        w.makeKeyAndVisible()
        window = w
    }
    func sceneDidBecomeActive(_ scene: UIScene) { (window?.rootViewController as? Main)?.resume() }
}

/// The three saved texts: the events, the WebUntis app key and the last timetable.
enum Store {
    static let names = ["events", "key", "school"]
    static let folder: URL = {
        let f = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("week")
        try? FileManager.default.createDirectory(at: f, withIntermediateDirectories: true)
        return f
    }()
    static func file(_ n: String) -> URL { folder.appendingPathComponent(n + ".json") }
    static func load() -> [String: String] {
        var d: [String: String] = [:]
        for n in names { if let t = try? String(contentsOf: file(n), encoding: .utf8) { d[n] = t } }
        return d
    }
    static func save(_ n: String, _ text: String) {
        guard names.contains(n) else { return }
        var f = file(n)
        if text == "null" { try? FileManager.default.removeItem(at: f); return }
        try? Data(text.utf8).write(to: f, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        if n != "events" {                       // the sign-in key and timetable stay out of iCloud backups
            var v = URLResourceValues(); v.isExcludedFromBackup = true
            try? f.setResourceValues(v)
        }
    }
}

final class Main: UIViewController, WKScriptMessageHandler, WKNavigationDelegate, URLSessionTaskDelegate {
    private var web: WKWebView!
    private var ready = false
    private lazy var net: URLSession = {
        let c = URLSessionConfiguration.ephemeral   // no cookies or cache on disk
        c.timeoutIntervalForRequest = 25
        c.httpShouldSetCookies = false
        return URLSession(configuration: c, delegate: self, delegateQueue: nil)
    }()

    override func viewDidLoad() {
        super.viewDidLoad()
        let c = WKWebViewConfiguration()
        c.userContentController.add(self, name: "app")
        addSaved(c.userContentController)
        web = WKWebView(frame: view.bounds, configuration: c)
        web.navigationDelegate = self
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.scrollView.isScrollEnabled = false     // the page scrolls its own parts
        web.scrollView.bounces = false
        web.isOpaque = false
        web.backgroundColor = .systemBackground
        view.backgroundColor = .systemBackground
        web.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(web)
        NSLayoutConstraint.activate([
            web.topAnchor.constraint(equalTo: view.topAnchor),
            web.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            web.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            web.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        open()
    }

    private func addSaved(_ u: WKUserContentController) {
        u.removeAllUserScripts()
        guard let d = try? JSONSerialization.data(withJSONObject: Store.load()), let j = String(data: d, encoding: .utf8) else { return }
        u.addUserScript(WKUserScript(source: "window.SAVED=" + j, injectionTime: .atDocumentStart, forMainFrameOnly: true))
    }

    private func open() {
        let page = Bundle.main.url(forResource: "index", withExtension: "html")!
        web.loadFileURL(page, allowingReadAccessTo: page.deletingLastPathComponent())
    }

    func resume() { if ready { web.evaluateJavaScript("appResume()") } }

    // MARK: what the page asks for

    func userContentController(_ u: WKUserContentController, didReceive m: WKScriptMessage) {
        guard let b = m.body as? [String: Any], let what = b["do"] as? String else { return }
        if what == "save", let n = b["name"] as? String, let t = b["text"] as? String { Store.save(n, t) }
        if what == "http", let id = b["id"] as? Int, let url = b["url"] as? String, let body = b["body"] as? String { post(id, url, body) }
    }

    /// Answers with appHttp(id, status, text); status 0 means no connection.
    private func post(_ id: Int, _ address: String, _ body: String) {
        guard let url = URL(string: address), url.scheme == "https" else { return answer(id, 0, "") }
        var r = URLRequest(url: url)
        r.httpMethod = "POST"
        r.httpBody = Data(body.utf8)
        r.setValue("application/json; charset=UTF-8", forHTTPHeaderField: "Content-Type")
        r.setValue("application/json", forHTTPHeaderField: "Accept")
        net.dataTask(with: r) { [weak self] data, response, _ in
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            let text = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
            DispatchQueue.main.async { [weak self] in self?.answer(id, status, text) }
        }.resume()
    }

    private func answer(_ id: Int, _ status: Int, _ text: String) {
        web.callAsyncJavaScript("appHttp(id,status,text)", arguments: ["id": id, "status": status, "text": text], in: nil, in: .page, completionHandler: nil)
    }

    /// Never carries a sign-in to another address.
    nonisolated func urlSession(_ s: URLSession, task: URLSessionTask, willPerformHTTPRedirection r: HTTPURLResponse, newRequest: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }

    // MARK: the page itself

    func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void) {
        decisionHandler(a.request.url?.isFileURL == true ? .allow : .cancel)
    }
    func webView(_ w: WKWebView, didFinish n: WKNavigation!) {
        ready = true
        #if targetEnvironment(simulator)           // lets the build's test press things; not in the real app
        if let js = ProcessInfo.processInfo.environment["TEST_JS"] { w.evaluateJavaScript(js) }
        #endif
    }
    func webViewWebContentProcessDidTerminate(_ w: WKWebView) {   // iOS cleared the page from memory: start it again
        ready = false
        addSaved(w.configuration.userContentController)
        open()
    }
}
