import SwiftUI
import WebKit

@MainActor
final class HeartPaperShaderModel: ObservableObject {
    @Published private(set) var payload = HeartShaderPayload.baseline

    func sync(from experience: HeartExperienceState) {
        payload = HeartShaderPayload(
            colors: experience.pathology == .stenosis
                ? ["#040611", "#481054", "#e22d3f", "#ff7b26", "#281147"]
                : ["#030712", "#142a70", "#6f28a8", "#d92043", "#ff5261"],
            speed: experience.isPlaying ? Double(experience.metrics.heartRate) / 72 * 0.72 : 0.16,
            distortion: experience.pathology == .stenosis ? 0.92 : 0.52,
            swirl: experience.pathology == .stenosis ? 0.88 : 0.62,
            grain: 0.10,
            flow: Double(experience.metrics.coronaryFlow) / 100,
            stenosis: Double(experience.metrics.stenosis) / 100,
            stage: experience.stage.shortTitle.uppercased(),
            focus: experience.focus.rawValue.uppercased()
        )
    }
}

struct HeartShaderPayload: Equatable, Encodable {
    let colors: [String]
    let speed: Double
    let distortion: Double
    let swirl: Double
    let grain: Double
    let flow: Double
    let stenosis: Double
    let stage: String
    let focus: String

    static let baseline = HeartShaderPayload(
        colors: ["#030712", "#142a70", "#6f28a8", "#d92043", "#ff5261"],
        speed: 0.72,
        distortion: 0.52,
        swirl: 0.62,
        grain: 0.10,
        flow: 1,
        stenosis: 0,
        stage: "ORIENT",
        focus: "WHOLE HEART"
    )
}

struct HeartPaperShaderView: UIViewRepresentable {
    let payload: HeartShaderPayload

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        configuration.setURLSchemeHandler(HeartShaderSchemeHandler(), forURLScheme: "heartshader")

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.load(URLRequest(url: URL(string: "heartshader://bundle/index.html")!))
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        guard let data = try? JSONEncoder().encode(payload),
              let json = String(data: data, encoding: .utf8) else { return }
        webView.evaluateJavaScript("window.heartFieldUpdate && window.heartFieldUpdate(\(json));")
    }
}

final class HeartShaderSchemeHandler: NSObject, WKURLSchemeHandler {
    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let requestURL = task.request.url,
              let root = Bundle.main.resourceURL?.appendingPathComponent("PaperShader", isDirectory: true) else {
            task.didFailWithError(URLError(.fileDoesNotExist))
            return
        }

        let relative = requestURL.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let safe = relative.isEmpty ? "index.html" : relative
        let file = root.appendingPathComponent(safe).standardizedFileURL
        guard file.path.hasPrefix(root.standardizedFileURL.path),
              let data = try? Data(contentsOf: file) else {
            task.didFailWithError(URLError(.fileDoesNotExist))
            return
        }

        task.didReceive(URLResponse(
            url: requestURL,
            mimeType: mimeType(file.pathExtension),
            expectedContentLength: data.count,
            textEncodingName: "utf-8"
        ))
        task.didReceive(data)
        task.didFinish()
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}

    private func mimeType(_ ext: String) -> String {
        switch ext.lowercased() {
        case "html": "text/html"
        case "css": "text/css"
        case "js": "application/javascript"
        case "json", "map": "application/json"
        default: "application/octet-stream"
        }
    }
}
