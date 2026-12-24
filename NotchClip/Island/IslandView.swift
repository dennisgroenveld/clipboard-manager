import SwiftUI

struct IslandView: View {
    let model: IslandModel
    let store: ClipStore
    let preferences: Preferences
    let actions: IslandActions

    private var notch: CGSize { model.geometry.notch.size }

    var body: some View {
        let size = model.geometry.size(for: model.presentation)
        let shape = UnevenRoundedRectangle(
            bottomLeadingRadius: model.presentation == .open ? 24 : 12,
            bottomTrailingRadius: model.presentation == .open ? 24 : 12,
            style: .continuous
        )

        ZStack(alignment: .top) {
            shape.fill(.black)
            content
        }
        .frame(width: size.width, height: size.height, alignment: .top)
        .clipShape(shape)
        .contentShape(Rectangle())
        .onTapGesture {
            if model.presentation != .open { actions.open() }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .environment(\.colorScheme, .dark)
    }

    @ViewBuilder
    private var content: some View {
        switch model.presentation {
        case .closed:
            Color.clear
                .accessibilityElement()
                .accessibilityLabel("Clipboard history")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { actions.open() }
        case .confirmation(let kind):
            CopyConfirmation(kind: kind, notchWidth: notch.width)
                .frame(height: notch.height)
                .transition(.opacity)
        case .open:
            VStack(spacing: 0) {
                IslandHeader(store: store, preferences: preferences, actions: actions, notchWidth: notch.width)
                    .frame(height: notch.height)
                history
            }
            .transition(.opacity)
        }
    }

    @ViewBuilder
    private var history: some View {
        if store.items.isEmpty {
            ContentUnavailableView(
                "Nothing copied yet",
                systemImage: "clipboard",
                description: Text("Things you copy will appear here.")
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 10) {
                    ForEach(store.items) { item in
                        ClipCard(item: item, store: store, actions: actions)
                    }
                }
                .padding(.horizontal, 16)
                .frame(maxHeight: .infinity)
            }
        }
    }
}

/// The two wings that appear either side of the notch after a copy.
private struct CopyConfirmation: View {
    let kind: ClipItem.Kind
    let notchWidth: CGFloat

    var body: some View {
        HStack(spacing: notchWidth) {
            Image(systemName: kind.symbolName)
                .foregroundStyle(.white)
                .frame(width: IslandMetrics.wingWidth)
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.green)
                .frame(width: IslandMetrics.wingWidth)
        }
        .font(.system(size: 14, weight: .semibold))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Copied")
    }
}

/// Controls either side of the notch. The gap in the middle is the notch itself.
private struct IslandHeader: View {
    let store: ClipStore
    let preferences: Preferences
    let actions: IslandActions
    let notchWidth: CGFloat

    @State private var isConfirmingClear = false

    var body: some View {
        HStack(spacing: 0) {
            Text(status)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(preferences.isPaused ? Color.orange : Color.secondary)
                .padding(.leading, 18)
                .frame(maxWidth: .infinity, alignment: .leading)

            Color.clear
                .frame(width: notchWidth)
                .contentShape(Rectangle())
                .onTapGesture { actions.close() }

            HStack(spacing: 14) {
                if isConfirmingClear {
                    Button("Cancel") { isConfirmingClear = false }
                        .foregroundStyle(.secondary)
                    Button("Clear all") {
                        isConfirmingClear = false
                        actions.clear()
                    }
                    .foregroundStyle(.red)
                } else {
                    iconButton(
                        preferences.isPaused ? "play.fill" : "pause.fill",
                        label: preferences.isPaused ? "Resume capture" : "Pause capture"
                    ) { preferences.isPaused.toggle() }
                    iconButton("trash", label: "Clear history") { isConfirmingClear = true }
                        .disabled(store.items.isEmpty)
                    iconButton("gearshape", label: "Settings", action: actions.showSettings)
                }
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .medium))
            .padding(.trailing, 18)
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    private var status: String {
        if preferences.isPaused { return "Paused" }
        return store.items.count == 1 ? "1 clip" : "\(store.items.count) clips"
    }

    private func iconButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .frame(width: 22, height: 22)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(label)
        .help(label)
    }
}

extension ClipItem.Kind {
    var symbolName: String {
        switch self {
        case .text: "text.alignleft"
        case .link: "link"
        case .richText: "textformat"
        case .image: "photo"
        case .files: "doc"
        }
    }

    var label: String {
        switch self {
        case .text: "Text"
        case .link: "Link"
        case .richText: "Rich text"
        case .image: "Image"
        case .files: "File"
        }
    }
}
