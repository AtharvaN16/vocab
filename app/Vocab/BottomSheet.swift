import SwiftUI

enum SheetSize {
    case large
    case tall
    case medium
    case small
}

extension EnvironmentValues {
    @Entry var sheetDismiss: @MainActor () -> Void = {}
    @Entry var sheetParkProgress: CGFloat = 0
    @Entry var sheetBottomPadding: CGFloat = 0
}

struct SheetPanDisabledKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

struct SheetLockedKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

struct SheetPark {
    var revealed: Bool
    var pull: (CGFloat) -> Void
    var release: (_ translation: CGFloat, _ velocity: CGFloat) -> Void
    var close: () -> Void
    var onThinking: ((Bool) -> Void)? = nil
    var onSettled: ((Bool) -> Void)? = nil
}

extension View {
    func bottomSheet<Sheet: View>(isPresented: Binding<Bool>, size: SheetSize = .large,
                                  @ViewBuilder content: @escaping () -> Sheet) -> some View {
        modifier(BottomSheet(isPresented: isPresented, size: size, parked: .constant(false),
                             parkable: false, sheet: content, under: { _ in EmptyView() }))
    }

    func bottomSheet<Sheet: View, Under: View>(isPresented: Binding<Bool>, size: SheetSize = .large,
                                               parked: Binding<Bool>,
                                               @ViewBuilder content: @escaping () -> Sheet,
                                               @ViewBuilder under: @escaping (SheetPark) -> Under) -> some View {
        modifier(BottomSheet(isPresented: isPresented, size: size, parked: parked,
                             parkable: true, sheet: content, under: under))
    }

    func bottomSheet<Item, Sheet: View>(item: Binding<Item?>, size: SheetSize = .large,
                                        @ViewBuilder content: @escaping (Item) -> Sheet) -> some View {
        modifier(ItemBottomSheet(item: item, size: size, sheet: content))
    }
}

private struct ItemBottomSheet<Item, Sheet: View>: ViewModifier {
    @Binding var item: Item?
    let size: SheetSize
    let sheet: (Item) -> Sheet
    @State private var shown: Item?

    func body(content: Content) -> some View {
        content
            .bottomSheet(isPresented: Binding(get: { shown != nil && item != nil },
                                              set: { if !$0 { item = nil } }),
                         size: size) {
                if let shown { sheet(shown) }
            }
            .onChange(of: item != nil, initial: true) { _, has in
                if has { shown = item }
            }
    }
}

enum SheetLeading {
    case close, back
}

struct SheetLeadingButton: View {
    var kind: SheetLeading = .close
    var action: (() -> Void)?
    @Environment(\.sheetDismiss) private var dismiss

    var body: some View {
        Button { (action ?? dismiss)() } label: {
            Image(systemName: kind == .close ? "xmark" : "chevron.left")
                .font(.system(size: 13, weight: Theme.glyphWeight))
                .contentTransition(.symbolEffect(.replace))
                .sheetCircle()
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(kind == .close ? "Close" : "Back")
    }
}

struct SheetTrailingButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 14)
                .frame(height: 32)
                .background(Theme.control, in: Capsule())
                .frame(height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
    }
}

struct SheetIconButton: View {
    let systemImage: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 13, weight: Theme.glyphWeight))
                .contentTransition(.symbolEffect(.replace))
                .sheetCircle()
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(label)
    }
}

extension View {
    func sheetCircle() -> some View {
        frame(width: 32, height: 32)
            .background(Theme.control, in: Circle())
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
    }
}

struct SheetHeader<Trailing: View>: View {
    var leading: SheetLeading = .close
    var title: String?
    var subtitle: String?
    var onLeading: (() -> Void)?
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        ZStack {
            if let title {
                VStack(spacing: 2) {
                    Text(title)
                        .font(.title3.weight(.semibold))
                    if let subtitle {
                        Text(subtitle)
                            .font(.subheadline)
                            .foregroundStyle(.ink3)
                            .contentTransition(.numericText())
                            .animation(.smooth(duration: 0.2), value: subtitle)
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, 64)
            }
            HStack {
                SheetLeadingButton(kind: leading, action: onLeading)
                Spacer()
                trailing()
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, -8)
        .padding(.bottom, 8)
    }
}

extension SheetHeader where Trailing == EmptyView {
    init(leading: SheetLeading = .close, title: String? = nil, subtitle: String? = nil,
         onLeading: (() -> Void)? = nil) {
        self.init(leading: leading, title: title, subtitle: subtitle, onLeading: onLeading) { EmptyView() }
    }
}

extension View {
    func sheetConfirm(isPresented: Binding<Bool>, title: String, message: String? = nil,
                      confirm: String, action: @escaping () -> Void) -> some View {
        modifier(SheetConfirm(isPresented: isPresented, title: title, message: message,
                              confirm: confirm, action: action))
    }
}

private struct SheetConfirm: ViewModifier {
    @Binding var isPresented: Bool
    let title: String
    let message: String?
    let confirm: String
    let action: () -> Void
    @State private var hosted: ConfirmContent?
    @State private var removal: Task<Void, Never>?
    @State private var key = UUID()

    func body(content: Content) -> some View {
        content
            .pageOverlay(item: hosted) { item in
                ConfirmOverlay(item: item,
                               cancel: { isPresented = false },
                               confirm: { action(); isPresented = false })
            }
            .onChange(of: isPresented, initial: true) { _, shown in
                removal?.cancel()
                if shown {
                    hosted = ConfirmContent(id: key, title: title, message: message, confirm: confirm)
                } else if hosted != nil {
                    hosted?.shown = false
                    removal = Task {
                        try? await Task.sleep(for: .seconds(0.45))
                        if !Task.isCancelled { hosted = nil }
                    }
                }
            }
            .onChange(of: title) { _, t in if isPresented { hosted?.title = t } }
    }
}

private struct ConfirmContent: Identifiable, Equatable {
    let id: UUID
    var title: String
    var message: String?
    var confirm: String
    var shown = true
}

private struct ConfirmOverlay: View {
    let item: ConfirmContent
    let cancel: () -> Void
    let confirm: () -> Void
    @State private var appeared = false
    @Environment(\.pageCover) private var pageCover
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var visible: Bool { appeared && item.shown }
    private static let inset: CGFloat = 8
    private static let shape = RoundedRectangle(cornerRadius: 32, style: .continuous)

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .bottom) {
                if visible {
                    StandInFog()
                        .contentShape(Rectangle())
                        .onTapGesture(perform: cancel)
                        .accessibilityHidden(true)
                        .transition(.opacity)
                    card(bottom: max(8, geo.safeAreaInsets.bottom - Self.inset))
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .ignoresSafeArea(.container, edges: .bottom)
        }
        .animation(visible ? .drawerOpen : .drawerClose, value: visible)
        .onAppear { appeared = true }
        .onChange(of: visible, initial: true) { _, v in
            withAnimation(v ? .drawerOpen : .drawerClose) { pageCover?(v ? .standard : nil) }
        }
    }

    private func card(bottom: CGFloat) -> some View {
        VStack(spacing: 18) {
            VStack(spacing: 6) {
                Text(item.title).font(.headline).foregroundStyle(.ink)
                    .lineLimit(3)
                    .truncationMode(.middle)
                if let message = item.message {
                    Text(message).font(.subheadline).foregroundStyle(.ink3)
                }
            }
            .multilineTextAlignment(.center)
            .padding(.top, 10)
            .padding(.horizontal, 8)
            HStack(spacing: 10) {
                Button(action: cancel) {
                    Text("Cancel")
                        .font(.headline)
                        .foregroundStyle(.ink)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(Theme.control, in: Self.buttonShape)
                        .contentShape(Self.buttonShape)
                }
                .buttonStyle(PressStyle())
                Button(action: confirm) {
                    Text(item.confirm)
                        .font(.headline)
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(Color.red.opacity(0.14), in: Self.buttonShape)
                        .contentShape(Self.buttonShape)
                }
                .buttonStyle(PressStyle())
            }
        }
        .padding([.top, .horizontal], 8)
        .padding(.bottom, bottom)
        .background {
            Self.shape.fill(Theme.sheet)
                .shadow(color: .black.opacity(0.18), radius: 24, y: 8)
        }
        .padding(Self.inset)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private static let buttonShape = Capsule()
}

extension View {
    func sheetEdgeFade<Header: View>(@ViewBuilder header: () -> Header) -> some View {
        modifier(SheetEdgeFade(header: header()))
    }

    func sheetEdgeFade() -> some View {
        modifier(SheetEdgeFade(header: Optional<EmptyView>.none))
    }
}

private struct SheetEdgeFade<Header: View>: ViewModifier {
    let header: Header?
    private let length: CGFloat = 24
    private static var veil: Double { 0.82 }

    private static var edgeSoftening: CGFloat { 20 }
    @State private var scrolled: CGFloat = 0
    @State private var below = false
    @State private var headerHeight: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .onScrollGeometryChange(for: [CGFloat].self) { g in
                let y = g.contentOffset.y + g.contentInsets.top
                let hidden = g.contentSize.height + g.contentInsets.top + g.contentInsets.bottom
                    - g.containerSize.height - y
                return [min(length, max(0, y)).rounded(), hidden > 1 ? 1 : 0]
            } action: { _, v in
                scrolled = v[0]
                withAnimation(.smooth(duration: 0.2)) { below = v[1] > 0 }
            }
            .mask {
                VStack(spacing: 0) {
                    if header != nil {
                        LinearGradient(stops: EasedFade.fadeIn, startPoint: .top, endPoint: .bottom)
                            .frame(height: Self.edgeSoftening)
                    }
                    Color.black
                    LinearGradient(stops: EasedFade.stops { 1 - (below ? EasedFade.veil(1 - $0) : 0) },
                                   startPoint: .top, endPoint: .bottom)
                        .frame(height: length)
                }
                .ignoresSafeArea()
            }
            .overlay(alignment: .top) { veil.ignoresSafeArea(edges: .top) }
            .safeAreaInset(edge: .top, spacing: 0) {
                if let header {
                    header.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { headerHeight = $0 }
                }
            }
    }

    private var veil: some View {
        let height = (header == nil ? 0 : headerHeight) + (header == nil ? length : 48)
        let peak = header == nil ? 1 : Self.veil
        let t = scrolled / length
        let amount = t * t * (3 - 2 * t)
        return Theme.sheet
            .mask(LinearGradient(stops: EasedFade.stops { EasedFade.veil($0) * peak }, startPoint: .top, endPoint: .bottom))
            .frame(height: height)
            .opacity(amount)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

private struct BottomSheet<Sheet: View, Under: View>: ViewModifier {
    @Binding var isPresented: Bool
    let size: SheetSize
    @Binding var parked: Bool
    let parkable: Bool
    let sheet: () -> Sheet
    let under: (SheetPark) -> Under

    @State private var y: CGFloat = 2000
    @State private var sheetHeight: CGFloat = 0
    @State private var screen: CGSize = .zero
    @State private var insets = EdgeInsets()
    @State private var mounted = false
    @State private var releaseVelocity: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var keyboard: CGFloat = 0
    @State private var keyboardFree = false
    @State private var panDisabled = false
    @State private var locked = false
    @State private var closing: (travel: CGFloat, keyboard: CGFloat)?
    @State private var held = false
    private let peek: CGFloat = 44
    private let gap: CGFloat = 12

    private let inset: CGFloat = 8
    private let radius: CGFloat = 32

    private static var open: Animation { .drawerOpen }
    private static var close: Animation { .drawerClose }

    private var travel: CGFloat { max(1, sheetHeight > 0 ? sheetHeight + inset : screen.height) }
    private var progress: CGFloat { mounted ? min(1, max(0, 1 - y / (closing?.travel ?? travel))) : 0 }

    private var parkDistance: CGFloat { max(1, screen.height - inset - insets.top - peek) }
    private var parkProgress: CGFloat { parkable ? min(1, max(0, -y / parkDistance)) : 0 }

    func body(content: Content) -> some View {
        content
            .modifier(Fogged(p: progress, obscured: mounted, holdBlur: held))
        .overlay {
            Color.clear
                .allowsHitTesting(false)
                .onGeometryChange(for: CGSize.self) { $0.size } action: { _ in
                    let window = Self.window
                    insets = window.insets
                    screen = window.size
                }
        }
        .overlay {
            if mounted { sheetLayer }
        }
        .onChange(of: isPresented) { _, show in show ? present() : dismiss() }
        .onChange(of: parked) { _, park in
            guard isPresented, mounted else { return }
            park ? self.park() : unpark()
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { n in
            guard let end = n.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
            keyboard = max(0, Self.window.size.height - end.minY)
        }
    }

    private var sheetLayer: some View {
        let pp = parkProgress
        return ZStack(alignment: .bottom) {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { isPresented = false }
                .allowsHitTesting(!locked)
                .accessibilityHidden(true)

            if parkable {
                Theme.page
                    .opacity(pp)
                    .allowsHitTesting(false)
                panelLayer(pp)
            }

            sheetBody
                .offset(y: reduceMotion ? 0 : y)
                .opacity(reduceMotion ? Double(progress) : 1)
                .ignoresSafeArea(keyboardFree ? .keyboard : [])
        }
        .ignoresSafeArea(.container)
        .allowsHitTesting(closing == nil)
    }

    private func panelLayer(_ pp: CGFloat) -> some View {
        under(SheetPark(revealed: parked, pull: pullPark, release: releasePark,
                        close: { parked = false }))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.top, insets.top + peek + gap)
            .padding(.bottom, keyboard > 0 ? 0 : insets.bottom)
            .offset(y: max(0, parkDistance + y))
            .opacity(min(1, max(0, (pp - 0.1) / 0.6)))
            .allowsHitTesting(parked)
            .accessibilityHidden(!parked)
    }

    private var sheetBody: some View {
        sheet()
            .environment(\.sheetDismiss) { isPresented = false }
            .environment(\.sheetParkProgress, parkProgress)
            .environment(\.sheetBottomPadding, bottomPadding)
            .allowsHitTesting(!parked)
            .overlay {
                if parked {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { parked = false }
                        .accessibilityLabel("Back to search")
                        .accessibilityAddTraits(.isButton)
                }
            }
            .gesture(SheetPan(enabled: parkable && !panDisabled, onChanged: drag, onEnded: release))
            .onPreferenceChange(SheetPanDisabledKey.self) { panDisabled = $0 }
            .onPreferenceChange(SheetLockedKey.self) { locked = $0 }
            .frame(maxWidth: .infinity, maxHeight: contentMaxHeight, alignment: .top)
            .fixedSize(horizontal: false, vertical: size == .small)
            .padding(.top, 24)
            .padding(.bottom, bottomPadding)
            .frame(maxHeight: size == .large ? .infinity : nil, alignment: .top)
            .background {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(Theme.sheet)
                    .shadow(color: .black.opacity(0.18), radius: 24, y: 8)
                    .ignoresSafeArea(.keyboard)
            }
            .overlay(alignment: .top) { grabber }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { sheetHeight = $0 }
            .padding(.top, size == .large ? insets.top + 10 : 0)
            .padding(.horizontal, inset)
            .padding(.bottom, inset)
    }

    private var bottomPadding: CGFloat { max(12, insets.bottom - inset) }

    private var contentMaxHeight: CGFloat? {
        let share: CGFloat
        switch size {
        case .large: return nil
        case .tall: share = 0.66
        case .medium, .small: share = 0.5
        }
        var height = screen.height * share
        let keyboard = closing?.keyboard ?? keyboard
        if keyboard > 0 && !keyboardFree {
            height = min(height, screen.height - keyboard - insets.top - inset * 2)
        }
        return max(200, height - 24 - bottomPadding)
    }

    private var grabber: some View {
        Capsule()
            .fill(.tertiary)
            .frame(width: 36, height: 5)
            .frame(maxWidth: .infinity)
            .frame(height: 24)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 2, coordinateSpace: .global)
                    .onChanged { drag($0.translation.height) }
                    .onEnded { release($0.translation.height, $0.velocity.height) }
            )
            .accessibilityAction(named: "Close") { isPresented = false }
            .allowsHitTesting(!locked)
    }

    private func drag(_ t: CGFloat) {
        if parked { pullPark(t); return }
        var tx = Transaction()
        tx.disablesAnimations = true
        withTransaction(tx) {
            if !held { held = true }
            if t >= 0 {
                y = t
            } else if parkable {
                y = -t <= parkDistance ? t : -parkDistance - rubberBand(-t - parkDistance)
            } else {
                y = -rubberBand(-t)
            }
        }
    }

    private func release(_ t: CGFloat, _ v: CGFloat) {
        if parked { releasePark(t, v); return }
        if t > travel * 0.25 || (v > 600 && t > 0) {
            releaseVelocity = v
            isPresented = false
        } else if parkable, t < 0, -t > 110 || v < -600 {
            releaseVelocity = v
            parked = true
        } else {
            withAnimation(.interpolatingSpring(duration: 0.4, bounce: 0,
                                               initialVelocity: relative(v, to: 0))) {
                y = 0
                held = false
            }
        }
    }

    private func pullPark(_ dy: CGFloat) {
        let base = -parkDistance
        var tx = Transaction()
        tx.disablesAnimations = true
        withTransaction(tx) { y = dy >= 0 ? min(0, base + dy) : base - rubberBand(-dy, limit: 60) }
    }

    private func releasePark(_ dy: CGFloat, _ vy: CGFloat) {
        if vy > 700 || (dy > 110 && vy > -300) {
            releaseVelocity = vy
            parked = false
        } else {
            withAnimation(.interpolatingSpring(duration: 0.45, bounce: 0,
                                               initialVelocity: relative(vy, to: -parkDistance))) { y = -parkDistance }
        }
    }

    private func park() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        if !keyboardFree {
            var tx = Transaction()
            tx.disablesAnimations = true
            withTransaction(tx) {
                keyboardFree = true
                y -= keyboard
            }
        }
        let v = releaseVelocity
        releaseVelocity = 0
        withAnimation(.interpolatingSpring(duration: 0.45, bounce: 0,
                                           initialVelocity: relative(v, to: -parkDistance))) {
            y = -parkDistance
            held = false
        }
    }

    private func unpark() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        let v = releaseVelocity
        releaseVelocity = 0
        withAnimation(.interpolatingSpring(duration: 0.45, bounce: 0, initialVelocity: relative(v, to: 0)),
                      completionCriteria: .logicallyComplete) {
            y = 0
            held = false
        } completion: {
            if !parked { keyboardFree = false }
        }
    }

    private func present() {
        closing = nil
        held = false
        if mounted {
            withAnimation(.spring(duration: 0.35, bounce: 0)) { y = 0 }
            return
        }
        y = max(screen.height, 1000)
        mounted = true
        DispatchQueue.main.async {
            if y > travel { y = travel }
            withAnimation(Self.open) { y = 0 }
        }
    }

    private func dismiss() {
        let target = travel
        closing = (target, keyboard)
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        let v = releaseVelocity
        releaseVelocity = 0
        let animation: Animation = v > 0
            ? .interpolatingSpring(duration: 0.4, bounce: 0, initialVelocity: relative(v, to: target))
            : Self.close
        if parked { parked = false }
        withAnimation(animation, completionCriteria: .removed) {
            y = target
            held = false
        } completion: {
            if !isPresented {
                mounted = false
                keyboardFree = false
                closing = nil
            }
        }
    }

    private static var window: (insets: EdgeInsets, size: CGSize) {
        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
        guard let w = windows.first(where: \.isKeyWindow) ?? windows.first else { return (EdgeInsets(), .zero) }
        let i = w.safeAreaInsets
        return (EdgeInsets(top: i.top, leading: i.left, bottom: i.bottom, trailing: i.right), w.bounds.size)
    }

    private func relative(_ velocity: CGFloat, to target: CGFloat) -> Double {
        let remaining = target - y
        guard abs(remaining) > 1 else { return 0 }
        return Double(velocity / remaining)
    }

    private func rubberBand(_ x: CGFloat, limit: CGFloat = 40) -> CGFloat {
        (1 - 1 / (x * 0.55 / limit + 1)) * limit
    }
}

private struct SheetPan: UIGestureRecognizerRepresentable {
    var enabled: Bool
    var onChanged: (CGFloat) -> Void
    var onEnded: (_ translation: CGFloat, _ velocity: CGFloat) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.delegate = context.coordinator
        pan.isEnabled = enabled
        return pan
    }

    func updateUIGestureRecognizer(_ pan: UIPanGestureRecognizer, context: Context) {
        pan.isEnabled = enabled
    }

    func handleUIGestureRecognizerAction(_ pan: UIPanGestureRecognizer, context: Context) {
        let t = pan.translation(in: nil).y
        switch pan.state {
        case .changed: onChanged(t)
        case .ended, .cancelled: onEnded(t, pan.velocity(in: nil).y)
        default: break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
            guard let pan = g as? UIPanGestureRecognizer else { return true }
            let v = pan.velocity(in: nil)
            return abs(v.y) > abs(v.x)
        }

        func gestureRecognizer(_ g: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            let selecting = other is UILongPressGestureRecognizer && (other.state == .began || other.state == .changed)
            return !selecting
        }
    }
}
