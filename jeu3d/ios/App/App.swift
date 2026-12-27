import SwiftUI
import WebKit

@main
struct VilleChaude3DApp: App {
    var body: some Scene {
        WindowGroup { GameView().ignoresSafeArea().statusBarHidden() }
    }
}

struct GameView: UIViewRepresentable {
    func makeUIView(context: Context) -> WKWebView {
        let web = WKWebView()
        web.scrollView.isScrollEnabled = false
        web.scrollView.contentInsetAdjustmentBehavior = .never
        if let url = Bundle.main.url(forResource: "index", withExtension: "html") {
            web.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        }
        return web
    }
    func updateUIView(_ view: WKWebView, context: Context) {}
}
