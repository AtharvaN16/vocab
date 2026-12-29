import SwiftUI

enum Backdrop {
    static let fog: Double = 0.7
    static let blur: CGFloat = 8

    enum Depth: Comparable {
        case standard, dim, deep
        var fog: Double {
            switch self {
            case .standard: Backdrop.fog
            case .dim: 0.85
            case .deep: 1
            }
        }
        var blur: CGFloat { self == .deep ? 0 : Backdrop.blur }

        func radius(_ p: CGFloat, held: Bool = false) -> CGFloat { blur * (held && p > 0 ? 1 : p) }
    }
}

struct Fogged: ViewModifier {
    var p: CGFloat
    var depth: Backdrop.Depth = .standard
    var obscured: Bool? = nil
    var holdBlur = false
    @Environment(\.pageOpening) private var opening
    @Environment(\.accessibilityReduceTransparency) private var noSystemBlur

    func body(content: Content) -> some View {
        let radius = depth.radius(p, held: holdBlur)
        let system = PageBlur.wanted && !noSystemBlur
        ZStack {
            content
                .pageObscured(obscured ?? (p > 0))
                .blur(radius: system ? 0 : radius)
            PageBlur(radius: system ? radius : 0)
            Theme.page.opacity(depth.fog * p)
                .ignoresSafeArea()
                .allowsHitTesting(false)
        }
        .background { Theme.page.ignoresSafeArea().modifier(OpeningLanded(opening: opening)) }
    }
}

struct StandInFog: View {
    @Environment(\.pageCover) private var pageCover

    var body: some View {
        pageCover == nil ? Theme.page.opacity(Backdrop.fog) : Color.clear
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
        var amount = 1.0
    }

    private(set) var items: [Item] = []

    var covering: Backdrop.Depth? { items.compactMap(\.covering).max() }

    var coverAmount: Double { items.filter { $0.covering != nil }.map(\.amount).max() ?? 1 }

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

    func fade(_ id: UUID, _ amount: Double) {
        guard let i = items.firstIndex(where: { $0.id == id }), items[i].amount != amount else { return }
        items[i].amount = amount
    }
}

extension EnvironmentValues {
    @Entry var pageCover: (@MainActor (Backdrop.Depth?) -> Void)? = nil

    @Entry var pageCoverAmount: (@MainActor (Double) -> Void)? = nil

    @Entry var pageObscured: PageObscurity? = nil

    @Entry var cardLightShown: Double = 1

    @Entry var pageOpening: PageOpening? = nil
}

@Observable @MainActor
final class PageObscurity {
    @ObservationIgnored var parent: PageObscurity?
    var own: Bool

    init(own: Bool) {
        self.own = own
    }

    var isOn: Bool { own || (parent?.isOn ?? false) }
}

private struct PageObscured: ViewModifier {
    let on: Bool
    @Environment(\.pageObscured) private var outer
    @State private var node: PageObscurity

    init(on: Bool) {
        self.on = on
        _node = State(initialValue: PageObscurity(own: on))
    }

    func body(content: Content) -> some View {
        node.parent = outer
        return content
            .environment(\.pageObscured, node)
            .onChange(of: on) { _, now in node.own = now }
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

    func body(content: Content) -> some View {
        let covering = overlays.covering
        let shown = covering ?? depth
        ZStack {
            content
                .ignoresSafeArea(.keyboard, edges: covering == nil ? [] : .all)
                .modifier(Fogged(p: covering == nil ? 0 : overlays.coverAmount, depth: shown))
            ForEach(overlays.items) { item in
                item.view
                    .environment(\.pageCover) { [overlays] d in overlays.cover(item.id, d) }
                    .environment(\.pageCoverAmount) { [overlays] a in overlays.fade(item.id, a) }
                    .transition(.opacity)
            }
        }
        .onChange(of: covering) { _, d in
            if let d { depth = d }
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
