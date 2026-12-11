import SFSafeSymbols
import SwiftUI

/// The floating glass bar at the top of the gallery: sections, search, and quick actions.
struct TopBar: View {
    @Bindable private var state = AppState.shared
    private var engine: DesktopEngine { .shared }

    var body: some View {
        // Spacing below the gaps between controls, so each one stays its own capsule instead of merging.
        GlassEffectContainer(spacing: 2) {
            HStack(spacing: 12) {
                tabs
                search
                actions
            }
        }
    }

    private var tabs: some View {
        HStack(spacing: 8) {
            ForEach(AppState.Tab.allCases) { tab in
                if tab == state.tab {
                    Button(tab.title) { select(tab) }
                        .buttonStyle(.glassProminent)
                } else {
                    Button(tab.title) { select(tab) }
                        .buttonStyle(.glass)
                }
            }
        }
        .buttonBorderShape(.capsule)
        .controlSize(.large)
    }

    private var search: some View {
        HStack(spacing: 6) {
            Image(systemSymbol: .magnifyingglass)
                .foregroundStyle(.secondary)
            TextField("Search", text: $state.searchText)
                .textFieldStyle(.plain)
                .frame(width: 160)
            if !state.searchText.isEmpty {
                Button {
                    state.searchText = ""
                } label: {
                    Image(systemSymbol: .xmarkCircleFill)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .glassEffect(.regular.interactive(), in: .capsule)
    }

    private var actions: some View {
        HStack(spacing: 8) {
            if engine.isRunning {
                Button {
                    engine.togglePause()
                } label: {
                    Image(systemSymbol: engine.isPausedByUser ? .playFill : .pauseFill)
                        .frame(width: 16, height: 16)
                }
                .help(engine.isPausedByUser ? "Resume wallpapers" : "Pause wallpapers")
                .accessibilityLabel(engine.isPausedByUser ? "Resume wallpapers" : "Pause wallpapers")
            }

            Menu {
                Button("Import Files…") { state.isImporting = true }
                Button("Add Web Page…") { state.isAddingWebAddress = true }
                Divider()
                Button("Submit a Wallpaper…") { NSWorkspace.shared.open(CatalogService.submitURL) }
            } label: {
                Image(systemSymbol: .plus)
                    .frame(width: 16, height: 16)
            }
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Add a wallpaper")
            .accessibilityLabel("Add a wallpaper")

            SettingsLink {
                Image(systemSymbol: .gearshape)
                    .frame(width: 16, height: 16)
            }
            .help("Settings")
            .accessibilityLabel("Settings")
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.circle)
        .controlSize(.large)
    }

    private func select(_ tab: AppState.Tab) {
        withAnimation(.snappy) {
            state.tab = tab
        }
    }
}
