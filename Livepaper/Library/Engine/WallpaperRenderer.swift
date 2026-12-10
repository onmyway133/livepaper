import AppKit
import AVFoundation
import WebKit

/// A view that plays one wallpaper. Used on the desktop and for previews in the gallery.
protocol WallpaperRenderer: NSView {
    var wallpaper: Wallpaper { get }
    func setPaused(_ paused: Bool)
    func send(property: String, value: PropertyValue)
    /// `point` is in the view's coordinates with the origin at the top left.
    func sendMouse(_ point: CGPoint, type: String)
    func snapshot() async -> NSImage?
}

enum WallpaperRendererFactory {
    static func make(_ wallpaper: Wallpaper, values: [String: PropertyValue], muted: Bool = true) -> any WallpaperRenderer {
        switch wallpaper.info.kind {
        case .video:
            return VideoWallpaperView(wallpaper: wallpaper, muted: muted)
        default:
            return WebWallpaperView(wallpaper: wallpaper, values: values)
        }
    }
}

// MARK: - Web

/// Plays web, GIF, and picture wallpapers in a WKWebView.
final class WebWallpaperView: NSView, WallpaperRenderer, WKNavigationDelegate {
    let wallpaper: Wallpaper
    private let webView: WKWebView
    private var values: [String: PropertyValue]
    private var isLoaded = false
    private var isPaused = false

    init(wallpaper: Wallpaper, values: [String: PropertyValue]) {
        self.wallpaper = wallpaper
        self.values = values

        let configuration = WKWebViewConfiguration()
        configuration.mediaTypesRequiringUserActionForPlayback = []
        configuration.suppressesIncrementalRendering = true
        configuration.userContentController.addUserScript(
            WKUserScript(source: LivelyBridge.script, injectionTime: .atDocumentStart, forMainFrameOnly: true)
        )

        let entry = wallpaper.entryURL
        var request: URLRequest?
        if entry.isFileURL {
            let isImage = wallpaper.info.kind == .gif || wallpaper.info.kind == .picture
            let root = entry.deletingLastPathComponent()
            let handler = WallpaperSchemeHandler(root: root, imageFile: isImage ? entry.lastPathComponent : nil)
            configuration.setURLSchemeHandler(handler, forURLScheme: WallpaperSchemeHandler.scheme)
            let path = isImage ? WallpaperSchemeHandler.imagePagePath : entry.lastPathComponent
            request = URLRequest(url: WallpaperSchemeHandler.url(for: path))
        } else {
            request = URLRequest(url: entry)
        }

        webView = WKWebView(frame: .zero, configuration: configuration)
        webView.underPageBackgroundColor = .black
        webView.allowsMagnification = false
        webView.allowsBackForwardNavigationGestures = false
        // WebKit stops animation frames in windows it thinks are hidden. A window below the
        // desktop icons, or one rendering a thumbnail off screen, looks hidden to it, so turn
        // that off: DesktopEngine pauses the page itself when nobody can see it.
        let setter = NSSelectorFromString("_setWindowOcclusionDetectionEnabled:")
        if webView.responds(to: setter), let method = webView.method(for: setter) {
            typealias SetBool = @convention(c) (AnyObject, Selector, Bool) -> Void
            unsafeBitCast(method, to: SetBool.self)(webView, setter, false)
        }
        #if DEBUG
        webView.isInspectable = true
        #endif

        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor

        webView.navigationDelegate = self
        webView.translatesAutoresizingMaskIntoConstraints = false
        addSubview(webView)
        NSLayoutConstraint.activate([
            webView.leadingAnchor.constraint(equalTo: leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: trailingAnchor),
            webView.topAnchor.constraint(equalTo: topAnchor),
            webView.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])

        if let request {
            webView.load(request)
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setPaused(_ paused: Bool) {
        isPaused = paused
        guard isLoaded else { return }
        webView.evaluateJavaScript("window.__livepaper && window.__livepaper.setPaused(\(paused))")
    }

    func send(property: String, value: PropertyValue) {
        values[property] = value
        guard isLoaded else { return }
        let name = PropertyValue.string(property).javaScript
        webView.evaluateJavaScript("window.__livepaper && window.__livepaper.property(\(name), \(value.javaScript))")
    }

    func sendMouse(_ point: CGPoint, type: String) {
        guard isLoaded, !isPaused else { return }
        let x = Int(point.x.rounded())
        let y = Int(point.y.rounded())
        webView.evaluateJavaScript("window.__livepaper && window.__livepaper.mouse(\(x), \(y), '\(type)')")
    }

    func snapshot() async -> NSImage? {
        let configuration = WKSnapshotConfiguration()
        configuration.afterScreenUpdates = true
        return try? await webView.takeSnapshot(configuration: configuration)
    }

    // MARK: WKNavigationDelegate

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        isLoaded = true
        // Lively sends every saved value once the page has loaded; wallpapers rely on it.
        let properties = WallpaperPropertyStore.properties(for: wallpaper)
        for property in properties where property.sendsValue {
            send(property: property.id, value: values[property.id] ?? property.defaultValue)
        }
        if isPaused {
            setPaused(true)
        }
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
        // A link the user can't click shouldn't take the wallpaper elsewhere; open new windows in the browser.
        if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
            NSWorkspace.shared.open(url)
            return .cancel
        }
        return .allow
    }
}

// MARK: - Video

/// Plays a video wallpaper on a loop, filling the screen.
final class VideoWallpaperView: NSView, WallpaperRenderer {
    let wallpaper: Wallpaper
    private let player = AVQueuePlayer()
    private var looper: AVPlayerLooper?
    private let playerLayer = AVPlayerLayer()
    private var isPaused = false

    init(wallpaper: Wallpaper, muted: Bool) {
        self.wallpaper = wallpaper
        super.init(frame: .zero)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor

        playerLayer.player = player
        playerLayer.videoGravity = .resizeAspectFill
        playerLayer.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
        layer?.addSublayer(playerLayer)

        let item = AVPlayerItem(url: wallpaper.entryURL)
        looper = AVPlayerLooper(player: player, templateItem: item)
        player.isMuted = muted
        player.preventsDisplaySleepDuringVideoPlayback = false
        player.play()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        playerLayer.frame = bounds
    }

    func setPaused(_ paused: Bool) {
        isPaused = paused
        if paused { player.pause() } else { player.play() }
    }

    func send(property: String, value: PropertyValue) {}

    func sendMouse(_ point: CGPoint, type: String) {}

    func snapshot() async -> NSImage? {
        guard let asset = player.currentItem?.asset else { return nil }
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        let time = player.currentTime()
        guard let (image, _) = try? await generator.image(at: time) else { return nil }
        return NSImage(cgImage: image, size: NSSize(width: image.width, height: image.height))
    }
}
