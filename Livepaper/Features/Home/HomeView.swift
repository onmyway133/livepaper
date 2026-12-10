import SFSafeSymbols
import SwiftUI
import UniformTypeIdentifiers

/// The gallery window: a full-bleed live backdrop with the focused wallpaper's details, and
/// shelves of wallpapers below, like a TV home screen.
struct HomeView: View {
    @Bindable private var state = AppState.shared
    private var library: WallpaperLibrary { .shared }
    private var engine: DesktopEngine { .shared }

    @State private var scrollOffset: CGFloat = 0
    @State private var webAddress = ""
    @State private var webTitle = ""

    var body: some View {
        GeometryReader { proxy in
            let heroHeight = max(470, proxy.size.height * 0.7)
            ZStack(alignment: .top) {
                HeroBackdrop(wallpaper: focused, isLive: !CommandLineJob.isSnapshot, isPaused: scrollOffset > heroHeight * 0.8)
                    .frame(width: proxy.size.width, height: heroHeight + 140)
                    .opacity(backdropOpacity(heroHeight: heroHeight))
                    .scaleEffect(1 + min(scrollOffset, 400) / 4000, anchor: .top)

                ScrollViewReader { reader in
                    ScrollView(.vertical) {
                        VStack(alignment: .leading, spacing: 0) {
                            Color.clear.frame(height: 0).id(ScrollAnchor.top)
                            hero(height: heroHeight)
                            content { wallpaper in
                                state.focus(wallpaper, immediately: true)
                                withAnimation(.smooth(duration: 0.5)) {
                                    reader.scrollTo(ScrollAnchor.top, anchor: .top)
                                }
                            }
                            .padding(.bottom, 48)
                        }
                    }
                    .scrollIndicators(.hidden)
                    .onScrollGeometryChange(for: CGFloat.self) { geometry in
                        geometry.contentOffset.y + geometry.contentInsets.top
                    } action: { _, offset in
                        scrollOffset = offset
                    }
                }

                TopBar()
                    .padding(.top, 14)
                    .padding(.horizontal, 90)
            }
        }
        .background(.black)
        .ignoresSafeArea()
        .preferredColorScheme(.dark)
        .onAppear(perform: focusInitial)
        .onChange(of: library.wallpapers) { focusInitial() }
        .dropDestination(for: URL.self) { urls, _ in
            state.importItems(urls)
            return true
        }
        .fileImporter(isPresented: $state.isImporting, allowedContentTypes: importTypes, allowsMultipleSelection: true) { result in
            if case .success(let urls) = result {
                state.importItems(urls)
            }
        }
        .sheet(item: $state.customizing) { wallpaper in
            CustomizeView(wallpaper: wallpaper)
        }
        .alert("Add a Web Page", isPresented: $state.isAddingWebAddress) {
            TextField("https://example.com", text: $webAddress)
            TextField("Name (optional)", text: $webTitle)
            Button("Add") {
                state.addWebAddress(webAddress, title: webTitle)
                webAddress = ""
                webTitle = ""
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The page plays as your wallpaper and loads from the internet each time.")
        }
        .alert("Something Went Wrong", isPresented: hasError) {
            Button("OK") { state.errorMessage = nil }
        } message: {
            Text(state.errorMessage ?? "")
        }
    }

    // MARK: Hero

    @ViewBuilder
    private func hero(height: CGFloat) -> some View {
        ZStack(alignment: .bottomLeading) {
            Color.clear
            if let focused {
                HeroInfo(wallpaper: focused)
            } else if library.wallpapers.isEmpty {
                EmptyStateView(symbol: .sparkles, title: "No Wallpapers Yet", message: "Drop a video, GIF, picture, web page, or Lively wallpaper here to add it.") {
                    Button("Import Files…") { state.isImporting = true }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(height: height)
        .padding(.horizontal, Layout.margin)
        .padding(.bottom, 8)
    }

    // MARK: Content

    @ViewBuilder
    private func content(onSelect: @escaping (Wallpaper) -> Void) -> some View {
        let query = state.searchText.trimmingCharacters(in: .whitespaces)
        if !query.isEmpty {
            let results = visibleWallpapers.filter { matches($0, query) }
            if results.isEmpty {
                EmptyStateView(symbol: .magnifyingglass, title: "No Results", message: "No wallpaper matches “\(query)”.")
            } else {
                ResultsGrid(wallpapers: results, onSelect: onSelect)
            }
        } else if shelves.isEmpty {
            emptyTab
        } else {
            LazyVStack(alignment: .leading, spacing: 8) {
                ForEach(shelves, id: \.category) { shelf in
                    ShelfView(title: shelf.category.title, wallpapers: shelf.wallpapers, onSelect: onSelect)
                }
                SubmitBanner()
                    .padding(.horizontal, Layout.margin)
                    .padding(.top, 12)
            }
        }
    }

    @ViewBuilder
    private var emptyTab: some View {
        switch state.tab {
        case .online:
            if library.isRefreshingCatalog {
                ProgressView().frame(maxWidth: .infinity).padding(60)
            } else {
                EmptyStateView(
                    symbol: .icloud,
                    title: library.catalogError == nil ? "You Have Them All" : "Online Gallery Unavailable",
                    message: library.catalogError ?? "Every wallpaper in the online gallery is already on this Mac."
                ) {
                    Button("Try Again") { Task { await library.refreshCatalog() } }
                    Button("Submit a Wallpaper") { NSWorkspace.shared.open(CatalogService.submitURL) }
                }
            }
        case .gallery, .onThisMac:
            EmptyStateView(symbol: .sparkles, title: "No Wallpapers", message: "Import a video, GIF, picture, web page, or Lively wallpaper, or get some from the online gallery.") {
                Button("Import Files…") { state.isImporting = true }
                Button("Browse Online") { state.tab = .online }
            }
        }
    }

    private var visibleWallpapers: [Wallpaper] {
        switch state.tab {
        case .gallery: library.wallpapers
        case .onThisMac: library.wallpapers.filter(\.isLocal)
        case .online: library.wallpapers.filter { !$0.isLocal }
        }
    }

    private var shelves: [(category: Wallpaper.Category, wallpapers: [Wallpaper])] {
        let visible = visibleWallpapers
        return Wallpaper.Category.allCases.compactMap { category in
            let items = visible.filter { $0.category == category }
            return items.isEmpty ? nil : (category, items)
        }
    }

    private func matches(_ wallpaper: Wallpaper, _ query: String) -> Bool {
        let fields = [wallpaper.title, wallpaper.info.author, wallpaper.info.description, wallpaper.category.title] + wallpaper.info.tags
        return fields.contains { $0.localizedCaseInsensitiveContains(query) }
    }

    // MARK: Focus

    private var focused: Wallpaper? {
        state.focusedID.flatMap(library.wallpaper(id:))
    }

    private func focusInitial() {
        guard focused == nil else { return }
        let active = NSScreen.main.flatMap(engine.wallpaperID(for:))
        state.focusedID = active ?? shelves.first?.wallpapers.first?.id ?? library.wallpapers.first?.id
    }

    private func backdropOpacity(heroHeight: CGFloat) -> Double {
        let progress = min(max(scrollOffset / (heroHeight * 0.75), 0), 1)
        return 1 - progress * 0.7
    }

    private var hasError: Binding<Bool> {
        Binding(get: { state.errorMessage != nil }, set: { if !$0 { state.errorMessage = nil } })
    }

    private var importTypes: [UTType] {
        [.folder, .zip, .movie, .mpeg4Movie, .quickTimeMovie, .gif, .image, .html]
    }

    private enum ScrollAnchor {
        static let top = "top"
    }
}

/// The invitation at the end of the gallery to make and share a wallpaper.
struct SubmitBanner: View {
    var body: some View {
        HStack(spacing: 18) {
            Image(systemSymbol: .paintbrushPointed)
                .font(.title)
                .foregroundStyle(.secondary)
                .frame(width: 56, height: 56)
                .glassEffect(.regular, in: .circle)
            VStack(alignment: .leading, spacing: 4) {
                Text("Made something beautiful?")
                    .font(.title3.weight(.semibold))
                Text("Wallpapers are web pages or videos. Open a pull request on GitHub and everyone gets it in their gallery.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 20)
            Button("Submit a Wallpaper") {
                NSWorkspace.shared.open(CatalogService.submitURL)
            }
            .buttonStyle(.glass)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
        }
        .padding(22)
        .background {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(.white.opacity(0.06))
        }
    }
}
