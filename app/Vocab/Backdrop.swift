import SwiftUI

enum Backdrop {
    static let fog: Double = 0.7
    static let blur: CGFloat = 2

    enum Depth: Comparable {
        case standard, hazy, deep
        var fog: Double { self == .deep ? 1 : Backdrop.fog }
        var blur: CGFloat {
            switch self {
            case .standard: Backdrop.blur
            case .hazy: 8
            case .deep: 0
            }
        }
    }
}

extension Animation {
    static var drawerOpen: Animation { .timingCurve(0.32, 0.72, 0, 1, duration: 0.5) }
    static var drawerClose: Animation { .timingCurve(0.32, 0.72, 0, 1, duration: 0.4) }
}

struct Fogged: ViewModifier {
    var p: CGFloat
    var depth: Backdrop.Depth = .standard
    var obscured: Bool? = nil
    var steppedBlur: Bool? = nil

    func body(content: Content) -> some View {
        ZStack {
            page(content.pageObscured(obscured ?? (p > 0)))
            Theme.page.opacity(depth.fog * p)
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
        .background { Theme.page.ignoresSafeArea() }
    }

    private func page(_ v: some View) -> some View {
        let stepped = steppedBlur != nil
        let radius = steppedBlur.map { $0 ? depth.blur : 0 } ?? depth.blur * p
        return v.transaction({ if stepped { $0.animation = nil } }) { $0.blur(radius: radius) }
    }
}

extension View {
    func backdropFaded(_ p: Double) -> some View {
        opacity(1 - Backdrop.fog * p)
            .blur(radius: Backdrop.blur * p)
    }
}

@Observable @MainActor
final class PageOverlays {
    struct Item: Identifiable {
        let id: UUID
        var view: AnyView
        var covering: Backdrop.Depth?
    }

    private(set) var items: [Item] = []

    var covering: Backdrop.Depth? { items.compactMap(\.covering).max() }

    func show(_ id: UUID, _ view: AnyView) {
        if let i = items.firstIndex(where: { $0.id == id }) { items[i].view = view }
        else { items.append(Item(id: id, view: view)) }
    }

    func remove(_ id: UUID) {
        items.removeAll { $0.id == id }
    }

    func cover(_ id: UUID, _ depth: Backdrop.Depth?) {
        guard let i = items.firstIndex(where: { $0.id == id }), items[i].covering != depth else { return }
        items[i].covering = depth
    }
}

extension EnvironmentValues {
    @Entry var pageCover: (@MainActor (Backdrop.Depth?) -> Void)? = nil

    @Entry var pageObscured = false
}

private struct PageObscured: ViewModifier {
    let on: Bool
    @Environment(\.pageObscured) private var outer

    func body(content: Content) -> some View {
        content.environment(\.pageObscured, outer || on)
    }
}

extension View {
    func pageObscured(_ on: Bool) -> some View {
        modifier(PageObscured(on: on))
    }
}

private struct PageOverlayHost: ViewModifier {
    @State private var overlays = PageOverlays()
    @State private var depth = Backdrop.Depth.standard
    @State private var blurOn = false

    func body(content: Content) -> some View {
        let covering = overlays.covering
        let shown = covering ?? depth
        ZStack {
            content
                .modifier(Fogged(p: covering == nil ? 0 : 1, depth: shown,
                                 steppedBlur: shown == .hazy ? nil : blurOn))
            ForEach(overlays.items) { item in
                item.view
                    .environment(\.pageCover) { [overlays] d in overlays.cover(item.id, d) }
                    .transition(.opacity)
            }
        }
        .onChange(of: covering) { _, d in
            if let d { depth = d }
            if d != nil { blurOn = true; return }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(450))
                if overlays.covering == nil { blurOn = false }
            }
        }
        .environment(overlays)
    }
}

private struct PageOverlayPresenter<Item: Identifiable & Equatable, Overlay: View>: ViewModifier {
    let item: Item?
    let overlay: (Item) -> Overlay
    @Environment(PageOverlays.self) private var host: PageOverlays?
    @State private var key = UUID()

    func body(content: Content) -> some View {
        content
            .overlay {
                if host == nil, let item { overlay(item).id(item.id) }
            }
            .onChange(of: item, initial: true) { sync() }
            .onDisappear { host?.remove(key) }
    }

    private func sync() {
        guard let host else { return }
        if let item { host.show(key, AnyView(overlay(item).id(item.id))) }
        else { host.remove(key) }
    }
}

extension View {
    func pageOverlayHost() -> some View {
        modifier(PageOverlayHost())
    }

    func pageOverlay<Item: Identifiable & Equatable, Overlay: View>(
        item: Item?, @ViewBuilder content: @escaping (Item) -> Overlay) -> some View {
        modifier(PageOverlayPresenter(item: item, overlay: content))
    }
}
