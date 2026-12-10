import SFSafeSymbols
import SwiftUI

/// A white glyph on a colored rounded square, for settings sidebars and rows.
struct BorderedIcon: View {
    let symbol: SFSymbol
    let color: Color
    var size: CGFloat = 20

    var body: some View {
        Image(systemSymbol: symbol)
            .font(.system(size: size * 0.55, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(color, in: .rect(cornerRadius: size * 0.26, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// The app's empty state: an icon badge, a title, a message, and optional actions.
struct EmptyStateView<Actions: View>: View {
    let symbol: SFSymbol
    let title: String
    let message: String
    @ViewBuilder var actions: Actions

    var body: some View {
        VStack(spacing: 16) {
            Image(systemSymbol: symbol)
                .font(.system(size: 30, weight: .medium))
                .foregroundStyle(.secondary)
                .frame(width: 72, height: 72)
                .glassEffect(.regular, in: .circle)
            VStack(spacing: 6) {
                Text(title)
                    .font(.title3.weight(.semibold))
                Text(message)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 380)
            }
            GlassEffectContainer {
                HStack(spacing: 10) {
                    actions
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.capsule)
            }
        }
        .padding(40)
        .frame(maxWidth: .infinity)
    }
}

extension EmptyStateView where Actions == EmptyView {
    init(symbol: SFSymbol, title: String, message: String) {
        self.init(symbol: symbol, title: title, message: message) { EmptyView() }
    }
}

/// An option in an `OptionPopoverButton`.
struct PopoverOption<Value: Hashable>: Identifiable {
    let value: Value
    let title: String
    var subtitle: String?
    var symbol: SFSymbol?

    var id: Value { value }
}

/// A glass button that shows the current value and opens a popover of designed option rows.
struct OptionPopoverButton<Value: Hashable>: View {
    let options: [PopoverOption<Value>]
    @Binding var selection: Value
    var label: String?
    @State private var isPresented = false

    var body: some View {
        Button {
            isPresented.toggle()
        } label: {
            HStack(spacing: 6) {
                if let symbol = current?.symbol {
                    Image(systemSymbol: symbol)
                }
                Text(label ?? current?.title ?? "")
                    .lineLimit(1)
                Image(systemSymbol: .chevronUpChevronDown)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .buttonStyle(.glass)
        .buttonBorderShape(.capsule)
        .popover(isPresented: $isPresented, arrowEdge: .bottom) {
            VStack(spacing: 2) {
                ForEach(options) { option in
                    OptionRow(option: option, isSelected: option.value == selection) {
                        selection = option.value
                        isPresented = false
                    }
                }
            }
            .padding(6)
            .frame(minWidth: 220)
        }
    }

    private var current: PopoverOption<Value>? {
        options.first { $0.value == selection }
    }

    private struct OptionRow: View {
        let option: PopoverOption<Value>
        let isSelected: Bool
        let action: () -> Void
        @State private var isHovered = false

        var body: some View {
            Button(action: action) {
                HStack(spacing: 10) {
                    if let symbol = option.symbol {
                        Image(systemSymbol: symbol)
                            .frame(width: 18)
                            .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(option.title)
                        if let subtitle = option.subtitle {
                            Text(subtitle)
                                .font(.caption)
                                .foregroundStyle(isSelected ? AnyShapeStyle(.white.opacity(0.8)) : AnyShapeStyle(.secondary))
                        }
                    }
                    Spacer(minLength: 12)
                    if isSelected {
                        Image(systemSymbol: .checkmark)
                            .font(.caption.weight(.bold))
                    }
                }
                .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(background, in: .rect(cornerRadius: 8))
                .contentShape(.rect(cornerRadius: 8))
            }
            .buttonStyle(.plain)
            .onHover { isHovered = $0 }
        }

        private var background: AnyShapeStyle {
            if isSelected { return AnyShapeStyle(Color.accentColor) }
            if isHovered { return AnyShapeStyle(.quaternary) }
            return AnyShapeStyle(.clear)
        }
    }
}
