import SwiftUI

/// A live, playing wallpaper inside a SwiftUI view: the gallery backdrop and the customize sheet.
struct WallpaperPreview: NSViewRepresentable {
    let wallpaper: Wallpaper
    var paused = false

    func makeNSView(context: Context) -> PreviewContainer {
        let container = PreviewContainer()
        container.show(wallpaper)
        return container
    }

    func updateNSView(_ container: PreviewContainer, context: Context) {
        if container.renderer?.wallpaper != wallpaper {
            container.show(wallpaper)
        }
        container.renderer?.setPaused(paused)
    }

    static func dismantleNSView(_ container: PreviewContainer, coordinator: ()) {
        container.tearDown()
    }

    final class PreviewContainer: NSView {
        private(set) var renderer: (any WallpaperRenderer)?
        private var observer: NSObjectProtocol?
        private var trackingArea: NSTrackingArea?

        func show(_ wallpaper: Wallpaper) {
            renderer?.removeFromSuperview()
            let renderer = WallpaperRendererFactory.make(wallpaper, values: WallpaperPropertyStore.shared.values(for: wallpaper), muted: true)
            renderer.frame = bounds
            renderer.autoresizingMask = [.width, .height]
            addSubview(renderer)
            self.renderer = renderer

            observer.map(NotificationCenter.default.removeObserver)
            observer = NotificationCenter.default.addObserver(forName: .wallpaperPropertyChanged, object: nil, queue: .main) { [weak self] note in
                let id = note.userInfo?["wallpaper"] as? String
                let name = note.userInfo?["property"] as? String
                let value = note.userInfo?["value"] as? PropertyValue
                MainActor.assumeIsolated {
                    guard let self, let id, let name, let value, id == self.renderer?.wallpaper.id else { return }
                    self.renderer?.send(property: name, value: value)
                }
            }
        }

        func tearDown() {
            observer.map(NotificationCenter.default.removeObserver)
            observer = nil
            renderer?.removeFromSuperview()
            renderer = nil
        }

        // The preview gets real mouse events, so interactive wallpapers react to the pointer here too.
        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            trackingArea.map(removeTrackingArea)
            let area = NSTrackingArea(rect: bounds, options: [.mouseMoved, .activeInKeyWindow, .inVisibleRect], owner: self)
            addTrackingArea(area)
            trackingArea = area
        }

        override func mouseMoved(with event: NSEvent) {
            let point = convert(event.locationInWindow, from: nil)
            renderer?.sendMouse(CGPoint(x: point.x, y: bounds.height - point.y), type: "mousemove")
        }
    }
}
