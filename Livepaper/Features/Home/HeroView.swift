import SFSafeSymbols
import SwiftUI

/// The full-bleed backdrop behind the gallery: the focused wallpaper, playing.
struct HeroBackdrop: View {
    let wallpaper: Wallpaper?
    var isLive = true
    var isPaused = false

    @State private var showsLive = false

    var body: some View {
        ZStack {
            Color.black
            if let wallpaper {
                ZStack {
                    ThumbnailImage(wallpaper: wallpaper)
                    if isLive, wallpaper.isLocal, showsLive {
                        WallpaperPreview(wallpaper: wallpaper, paused: isPaused)
                            .transition(.opacity.animation(.easeIn(duration: 0.6)))
                    }
                }
                .id(wallpaper.id)
                .transition(.opacity.animation(.easeInOut(duration: 0.45)))
            }
        }
        // Black scrims keep the title readable over any wallpaper.
        .overlay(alignment: .leading) {
            LinearGradient(colors: [.black.opacity(0.7), .black.opacity(0)], startPoint: .leading, endPoint: .trailing)
                .frame(maxWidth: .infinity)
                .padding(.trailing, 280)
                .allowsHitTesting(false)
        }
        .overlay(alignment: .bottom) {
            LinearGradient(colors: [.black.opacity(0), .black.opacity(0.75), .black], startPoint: .top, endPoint: .bottom)
                .frame(height: 380)
                .allowsHitTesting(false)
        }
        .task(id: wallpaper?.id) {
            // Show the thumbnail first and start the live page once the pointer settles,
            // so sweeping across a shelf doesn't start a web page per card.
            showsLive = false
            try? await Task.sleep(for: .milliseconds(450))
            guard !Task.isCancelled else { return }
            showsLive = true
        }
    }
}

/// The title, details, and actions for the focused wallpaper, over the backdrop.
struct HeroInfo: View {
    let wallpaper: Wallpaper

    private var engine: DesktopEngine { .shared }
    private var library: WallpaperLibrary { .shared }
    private var isActive: Bool { engine.activeIDs.contains(wallpaper.id) }
    private var hasSettings: Bool { !WallpaperPropertyStore.properties(for: wallpaper).isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            eyebrow
            Text(wallpaper.title)
                .font(.system(size: 54, weight: .bold))
                .lineLimit(2)
                .minimumScaleFactor(0.6)
                .shadow(color: .black.opacity(0.4), radius: 12, y: 2)
            details
            if !wallpaper.info.description.isEmpty {
                Text(wallpaper.info.description)
                    .font(.title3)
                    .foregroundStyle(.white.opacity(0.82))
                    .lineLimit(3)
                    .frame(maxWidth: 560, alignment: .leading)
            }
            actions
                .padding(.top, 8)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, alignment: .leading)
        .id(wallpaper.id)
        .transition(.asymmetric(insertion: .opacity.combined(with: .offset(y: 12)), removal: .opacity))
    }

    private var eyebrow: some View {
        HStack(spacing: 6) {
            Image(systemSymbol: wallpaper.category.symbol)
            Text(wallpaper.category.title.uppercased())
                .tracking(1.6)
        }
        .font(.caption.weight(.bold))
        .foregroundStyle(.white.opacity(0.7))
    }

    private var details: some View {
        HStack(spacing: 14) {
            if !wallpaper.info.author.isEmpty {
                Label(wallpaper.info.author, systemSymbol: .person)
            }
            if !wallpaper.info.license.isEmpty {
                Label(wallpaper.info.license, systemSymbol: .checkmarkSeal)
            }
            if wallpaper.isInteractive {
                Label("Follows the mouse", systemSymbol: .pointerArrowRays)
            }
            if hasSettings {
                Label("Customizable", systemSymbol: .sliderHorizontal3)
            }
        }
        .font(.callout.weight(.medium))
        .foregroundStyle(.white.opacity(0.75))
        .labelStyle(.titleAndIcon)
    }

    private var actions: some View {
        GlassEffectContainer(spacing: 10) {
            HStack(spacing: 10) {
                if isActive {
                    // A status, not a toggle: stopping has its own button next to it.
                    Label("On Your Desktop", systemSymbol: .checkmarkCircleFill)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 20)
                        .frame(minWidth: 210, minHeight: 44)
                        .background(Color.accentColor, in: .capsule)
                        .glassEffect(.regular, in: .capsule)
                        .accessibilityElement(children: .combine)

                    Button {
                        engine.stop(wallpaperID: wallpaper.id)
                    } label: {
                        Label("Stop", systemSymbol: .stopFill)
                    }
                    .buttonStyle(.glass)
                    .help("Take this wallpaper off your desktop and bring back your desktop picture")
                } else {
                    Button {
                        AppState.shared.apply(wallpaper)
                    } label: {
                        Label(wallpaper.isLocal ? "Set as Wallpaper" : "Download and Set", systemSymbol: wallpaper.isLocal ? .play : .icloudAndArrowDown)
                            .frame(minWidth: 170)
                    }
                    .buttonStyle(.glassProminent)
                    .disabled(library.downloading.contains(wallpaper.id))
                    .keyboardShortcut(.defaultAction)
                }

                if hasSettings {
                    Button {
                        AppState.shared.customizing = wallpaper
                    } label: {
                        Label("Customize", systemSymbol: .sliderHorizontal3)
                    }
                    .buttonStyle(.glass)
                }

                Menu {
                    WallpaperMenuItems(wallpaper: wallpaper)
                } label: {
                    Image(systemSymbol: .ellipsis)
                        .frame(width: 18, height: 18)
                }
                .menuIndicator(.hidden)
                .buttonStyle(.glass)
                .buttonBorderShape(.circle)
                .fixedSize()
                .accessibilityLabel("More")
            }
            .controlSize(.extraLarge)
            .buttonBorderShape(.capsule)
        }
    }
}
