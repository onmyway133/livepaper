import Foundation
import UniformTypeIdentifiers
import WebKit

/// Serves one wallpaper folder to its web view at `livepaper://wallpaper/<path>`.
///
/// A custom scheme gives the page one origin, so `fetch`, XHR, and WebGL textures that load the
/// wallpaper's own files work as they do on a web server. `file://` pages block those. Requests
/// that leave the folder are refused.
final class WallpaperSchemeHandler: NSObject, WKURLSchemeHandler {
    static let scheme = "livepaper"
    static let host = "wallpaper"
    /// A page made on the fly that shows a picture or GIF filling the screen.
    static let imagePagePath = "__livepaper__/image.html"

    private let root: URL
    /// The picture the image page shows, relative to `root`.
    private let imageFile: String?

    /// Open-ended range requests get at most this many bytes, so a large video isn't read
    /// into memory at once. The response says how much was sent, and WebKit asks for the rest.
    private let maxChunk = 4 * 1024 * 1024

    init(root: URL, imageFile: String? = nil) {
        self.root = root.standardizedFileURL
        self.imageFile = imageFile
    }

    static func url(for relativePath: String) -> URL {
        var components = URLComponents()
        components.scheme = scheme
        components.host = host
        components.path = "/" + relativePath
        return components.url ?? URL(string: "\(scheme)://\(host)/")!
    }

    func webView(_ webView: WKWebView, start task: any WKURLSchemeTask) {
        guard let url = task.request.url else {
            task.didFailWithError(URLError(.badURL))
            return
        }
        let path = url.path(percentEncoded: false).trimmingCharacters(in: CharacterSet(charactersIn: "/"))

        if path == Self.imagePagePath, let imageFile {
            respond(task, url: url, data: Data(imagePage(imageFile).utf8), mimeType: "text/html", status: 200, headers: [:])
            return
        }

        let file = root.appending(path: path).standardizedFileURL
        guard file.path.hasPrefix(root.path + "/") || file.path == root.path else {
            task.didFailWithError(URLError(.noPermissionsToReadFile))
            return
        }

        do {
            let attributes = try FileManager.default.attributesOfItem(atPath: file.path)
            let size = (attributes[.size] as? NSNumber)?.intValue ?? 0
            let mimeType = Self.mimeType(for: file)

            if let range = task.request.value(forHTTPHeaderField: "Range"), let (start, end) = parseRange(range, size: size) {
                let handle = try FileHandle(forReadingFrom: file)
                defer { try? handle.close() }
                try handle.seek(toOffset: UInt64(start))
                let data = try handle.read(upToCount: end - start + 1) ?? Data()
                let headers = [
                    "Content-Range": "bytes \(start)-\(start + data.count - 1)/\(size)",
                    "Accept-Ranges": "bytes",
                ]
                respond(task, url: url, data: data, mimeType: mimeType, status: 206, headers: headers)
            } else {
                let data = try Data(contentsOf: file, options: .mappedIfSafe)
                respond(task, url: url, data: data, mimeType: mimeType, status: 200, headers: ["Accept-Ranges": "bytes"])
            }
        } catch {
            respond(task, url: url, data: Data(), mimeType: "text/plain", status: 404, headers: [:])
        }
    }

    func webView(_ webView: WKWebView, stop task: any WKURLSchemeTask) {}

    private func respond(_ task: any WKURLSchemeTask, url: URL, data: Data, mimeType: String, status: Int, headers: [String: String]) {
        var fields = headers
        fields["Content-Type"] = mimeType.hasPrefix("text/") ? "\(mimeType); charset=utf-8" : mimeType
        fields["Content-Length"] = String(data.count)
        fields["Cache-Control"] = "no-cache"
        guard let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: fields) else {
            task.didFailWithError(URLError(.badServerResponse))
            return
        }
        task.didReceive(response)
        task.didReceive(data)
        task.didFinish()
    }

    /// Reads a `bytes=start-end` header. Returns nil for anything else, which gets the whole file.
    private func parseRange(_ header: String, size: Int) -> (Int, Int)? {
        guard size > 0, header.hasPrefix("bytes=") else { return nil }
        let parts = header.dropFirst(6).split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 2 else { return nil }
        if parts[0].isEmpty, let suffix = Int(parts[1]) {
            return (max(0, size - suffix), size - 1)
        }
        guard let start = Int(parts[0]), start < size else { return nil }
        let end = Int(parts[1]).map { min($0, size - 1) } ?? min(size - 1, start + maxChunk - 1)
        return end >= start ? (start, end) : nil
    }

    private func imagePage(_ file: String) -> String {
        let source = file.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? file
        return """
        <!DOCTYPE html>
        <html><head><meta charset="utf-8">
        <style>html,body{margin:0;height:100%;background:#000;overflow:hidden}
        img{width:100vw;height:100vh;object-fit:cover;display:block}</style>
        </head><body><img src="/\(source)" alt=""></body></html>
        """
    }

    static func mimeType(for url: URL) -> String {
        switch url.pathExtension.lowercased() {
        case "html", "htm": return "text/html"
        case "js", "mjs": return "text/javascript"
        case "css": return "text/css"
        case "json": return "application/json"
        case "wasm": return "application/wasm"
        case "glsl", "frag", "vert", "txt": return "text/plain"
        default:
            return UTType(filenameExtension: url.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
        }
    }
}
