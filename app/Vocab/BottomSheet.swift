import SwiftUI
import QuartzCore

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

@Observable @MainActor
final class SheetFollow {
    var on = false
    var peek: CGFloat = 0
    var rise: CGFloat = 0 {
        didSet {
            let out = rise > rowsAt
            if out != rowsOut { rowsOut = out }
        }
    }
    private(set) var rowsOut = false
    var settle: CGFloat = 0
    var goal: CGFloat = 0
    var opening = false
    var lean: CGFloat = 0
    var touched = false
    var scroll: CGFloat = 0
    var list: CGFloat = 0
    let peekHeight: CGFloat
    let midShare: CGFloat
    let formingTop: CGFloat
    let rowsAt: CGFloat
    @ObservationIgnored var screen: CGFloat = 0
    @ObservationIgnored private var most: CGFloat = 0
    @ObservationIgnored var reduce = false
    @ObservationIgnored var handoff: ((CGFloat) -> Void)?
    @ObservationIgnored private(set) var round = 0

    init(peekHeight: CGFloat, midShare: CGFloat, formingTop: CGFloat, rowsAt: CGFloat) {
        self.peekHeight = peekHeight
        self.midShare = midShare
        self.formingTop = formingTop
        self.rowsAt = rowsAt
    }

    var forming: Bool { on && !opening }
    var closing: Bool { on && !opening && settle == 1 }

    func begin() {
        round += 1
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            on = true
            peek = 0
            rise = 0
            settle = 0
            goal = 0
            opening = false
            lean = 0
            touched = false
            scroll = 0
        }
    }

    func fit(rows count: Int, step: CGFloat) {
        let full = CardSlide.listHead + step * CGFloat(count)
        if abs(full - list) > 0.5 { list = full }
        most = CardSlide.listHead + step * min(CGFloat(count), CardSlide.mostRows)
    }

    func height(screen: CGFloat) -> CGFloat {
        max(screen * midShare, min(most, screen * CardSlide.mostShare))
    }

    func below(seen: CGFloat) -> CGFloat {
        min(1, max(0, (list - scroll - seen) / 24))
    }

    func touch(_ on: Bool, lean height: CGFloat) {
        withAnimation(.strongEaseOut(0.2)) { touched = on }
        withAnimation(.spring(duration: 0.3, bounce: 0)) { lean = on ? height : 0 }
    }

    func panelTop() -> CGFloat {
        screen - visible(screen: screen, peek: peek, rise: rise) - lean + formingTop
    }

    func letGo() {
        round += 1
        on = false
        opening = false
        settle = 0
        goal = 0
        if scroll != 0 { withAnimation(.spring(duration: 0.3, bounce: 0)) { scroll = 0 } }
    }

    func open(riseSpeed: CGFloat) {
        if let handoff { handoff(riseSpeed) } else { on = false }
    }

    var fogNow: CGFloat {
        on && opening ? settle : 0
    }

    func visible(screen: CGFloat, peek: CGFloat, rise: CGFloat) -> CGFloat {
        peek * peekHeight + Self.eased(rise) * (height(screen: screen) - peekHeight)
    }

    func fog(visible: CGFloat, screen: CGFloat) -> CGFloat {
        let span = max(1, height(screen: screen) - peekHeight)
        return min(1, max(0, (visible - peekHeight) / span))
    }

    static func place(held: CGFloat, settle: CGFloat, goal: CGFloat) -> CGFloat {
        held * (1 - settle) + goal
    }

    static func eased(_ p: CGFloat) -> CGFloat {
        p <= 1 ? 0.9 * max(0, p) : 0.9 + 0.1 * (1 - exp(-9 * (p - 1)))
    }

    static func slope(_ p: CGFloat) -> CGFloat {
        p < 0 ? 0 : p <= 1 ? 0.9 : 0.9 * exp(-9 * (p - 1))
    }
}

@MainActor
private final class SheetPlace {
    var y: CGFloat = 0
}

private struct FollowPlaced<Body: View>: View {
    let content: Body
    let follow: SheetFollow?
    let base: CGFloat
    let travel: CGFloat
    let closeTravel: CGFloat
    let screen: CGFloat
    let inset: CGFloat
    let radius: CGFloat
    let reduce: Bool
    let resting: Bool
    let place: SheetPlace

    var body: some View {
        content.modifier(FollowOffset(base: base, peek: follow?.peek ?? 0, settle: follow?.settle ?? 0,
                                      goal: follow?.goal ?? 0, lean: follow?.lean ?? 0, follow: follow, on: follow?.on ?? false,
                                      rise: follow?.rise ?? 0, travel: travel, closeTravel: closeTravel, screen: screen,
                                      inset: inset, radius: radius, reduce: reduce, resting: resting, place: place))
    }
}

private struct FollowFog<Body: View>: View {
    let content: Body
    let follow: SheetFollow?
    let fallback: CGFloat
    let obscured: Bool
    let held: Bool

    var body: some View {
        let p = follow.flatMap { $0.on ? $0.fogNow : nil } ?? fallback
        content.modifier(Fogged(p: p, obscured: obscured, holdBlur: held))
    }
}

private struct FollowOffset: ViewModifier, Animatable {
    var base: CGFloat
    var peek: CGFloat
    var settle: CGFloat
    var goal: CGFloat
    var lean: CGFloat
    let follow: SheetFollow?
    let on: Bool
    var rise: CGFloat
    let travel: CGFloat
    let closeTravel: CGFloat
    let screen: CGFloat
    let inset: CGFloat
    let radius: CGFloat
    let reduce: Bool
    let resting: Bool
    let place: SheetPlace

    nonisolated var animatableData: AnimatablePair<AnimatablePair<AnimatablePair<CGFloat, CGFloat>, CGFloat>,
                                                   AnimatablePair<CGFloat, AnimatablePair<CGFloat, CGFloat>>> {
        get { AnimatablePair(AnimatablePair(AnimatablePair(base, peek), rise), AnimatablePair(settle, AnimatablePair(goal, lean))) }
        set {
            base = newValue.first.first.first
            peek = newValue.first.first.second
            rise = newValue.first.second
            settle = newValue.second.first
            goal = newValue.second.second.first
            lean = newValue.second.second.second
        }
    }

    func body(content: Content) -> some View {
        let y: CGFloat
        let opacity: CGFloat
        if on, let follow {
            if reduce {
                y = 0
                opacity = peek * (1 - settle) + settle - goal / max(1, travel)
            } else {
                y = SheetFollow.place(held: travel - follow.visible(screen: screen, peek: peek, rise: rise) - lean, settle: settle, goal: goal)
                opacity = 1
            }
        } else {
            y = reduce ? 0 : base
            opacity = reduce ? min(1, max(0, 1 - base / max(1, closeTravel))) : 1
        }
        #if DEBUG
        if SheetFollow.log { print(String(format: "FOLLOW %.4f y=%.1f o=%.2f on=%d s=%.3f", CACurrentMediaTime(), y, opacity, on ? 1 : 0, settle)) }
        #endif
        place.y = y
        let hidden = resting && !on
        return content
            .opacity(hidden ? 0 : 1)
            .transaction(value: hidden) { $0.animation = nil }
            .mask(alignment: .top) {
                if on, !reduce, let follow {
                    let top = follow.formingTop * (1 - settle)
                    let out = 40 * settle
                    RoundedRectangle(cornerRadius: radius, style: .continuous)
                        .padding(.horizontal, inset - out)
                        .frame(height: max(0, travel - inset - y - top + 2 * out))
                        .offset(y: top - out)
                } else {
                    Rectangle().padding(-200)
                }
            }
            .overlay(alignment: .top) {
                if on, !reduce, let follow {
                    LinearGradient(stops: [.init(color: Theme.sheet.opacity(0), location: 0),
                                           .init(color: Theme.sheet.opacity(0.1), location: 0.25),
                                           .init(color: Theme.sheet.opacity(0.45), location: 0.5),
                                           .init(color: Theme.sheet.opacity(0.8), location: 0.75),
                                           .init(color: Theme.sheet.opacity(0.95), location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                        .frame(height: 36)
                        .padding(.horizontal, inset)
                        .offset(y: max(follow.formingTop, travel - inset - y) - 36)
                        .opacity(rise > follow.rowsAt ? follow.below(seen: travel - y) * (1 - settle) : 0)
                        .allowsHitTesting(false)
                }
            }
            .offset(y: y)
            .opacity(opacity)
    }
}

struct SheetFormingHidden: ViewModifier {
    let follow: SheetFollow?
    var whileForming = false
    var touched: Bool?
    @Environment(\.accessibilityReduceMotion) private var reduce

    func body(content: Content) -> some View {
        let away = touched.map { $0 != (follow?.touched ?? false) } ?? false
        let off = (follow?.forming ?? false) != whileForming
        let forming = off || away
        let roll: CGFloat = away && !off && !reduce ? (touched == true ? -8 : 8) : 0
        content
            .opacity(forming ? 0 : 1)
            .blur(radius: forming && !reduce ? 4 : 0)
            .scaleEffect(off && !reduce ? 0.97 : 1)
            .offset(y: roll)
            .allowsHitTesting(!forming)
            .accessibilityHidden(forming)
            .animation((follow?.forming ?? false) ? nil : reduce ? .easeOut(duration: 0.2) : .strongEaseOut(0.2).delay(0.25),
                       value: follow?.forming ?? false)
    }
}

struct SheetFormingRow: ViewModifier {
    let follow: SheetFollow?
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduce

    func body(content: Content) -> some View {
        let hidden = follow.map { $0.forming && !reduce && !$0.rowsOut } ?? false
        content
            .opacity(hidden ? 0 : 1)
            .blur(radius: hidden ? 4 : 0)
            .offset(y: hidden ? -12 : 0)
            .transaction(value: hidden) { t in
                t.disablesAnimations = false
                t.animation = hidden ? .strongEaseOut(0.15)
                    : .strongEaseOut(CardSlide.rowFade).delay(CardSlide.rowDelays[min(index, CardSlide.rowDelays.count - 1)])
            }
    }
}

#if DEBUG
extension SheetFollow {
    nonisolated static let log = ProcessInfo.processInfo.arguments.contains("-followLog")
}
#endif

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

    func bottomSheet<Item, Sheet: View>(item: Binding<Item?>, size: SheetSize = .large, follow: SheetFollow? = nil,
                                        @ViewBuilder content: @escaping (Item) -> Sheet) -> some View {
        modifier(ItemBottomSheet(item: item, size: size, follow: follow, sheet: content))
    }
}

private struct ItemBottomSheet<Item, Sheet: View>: ViewModifier {
    @Binding var item: Item?
    let size: SheetSize
    let follow: SheetFollow?
    let sheet: (Item) -> Sheet
    @State private var shown: Item?

    func body(content: Content) -> some View {
        content
            .modifier(BottomSheet(isPresented: Binding(get: { shown != nil && item != nil },
                                                       set: { if !$0 { item = nil } }),
                                  size: size, parked: .constant(false), parkable: false,
                                  sheet: { shown.map(sheet) }, under: { _ in EmptyView() },
                                  follow: follow))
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
    @Environment(SheetFollow.self) private var follow: SheetFollow?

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
        let t = min(1, max(scrolled, follow?.scroll ?? 0) / length)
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
    var follow: SheetFollow? = nil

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
    @State private var place = SheetPlace()
    @State private var grabbedAt: CGFloat?
    private let peek: CGFloat = 44
    private let gap: CGFloat = 12

    private let inset: CGFloat = 8
    private let radius: CGFloat = 32

    private static var open: Animation { .drawerOpen }
    private static var close: Animation { .drawerClose }

    private var travel: CGFloat { max(1, sheetHeight > 0 ? sheetHeight + inset : screen.height) }
    private var progress: CGFloat { mounted ? min(1, max(0, 1 - y / (closing?.travel ?? travel))) : 0 }

    private var fog: CGFloat {
        guard let follow, mounted else { return progress }
        return follow.fog(visible: (closing?.travel ?? travel) - y, screen: screen.height)
    }

    private var parkDistance: CGFloat { max(1, screen.height - inset - insets.top - peek) }
    private var parkProgress: CGFloat { parkable ? min(1, max(0, -y / parkDistance)) : 0 }

    func body(content: Content) -> some View {
        FollowFog(content: content, follow: mounted ? follow : nil, fallback: fog,
                  obscured: mounted && (isPresented || closing != nil), held: held)
        .overlay {
            Color.clear
                .allowsHitTesting(false)
                .onGeometryChange(for: CGSize.self) { $0.size } action: { _ in
                    let window = Self.window
                    insets = window.insets
                    screen = window.size
                    follow?.screen = window.size.height
                }
        }
        .overlay {
            if mounted { sheetLayer }
        }
        .onChange(of: isPresented) { _, show in show ? present() : dismiss() }
        .onAppear(perform: attachFollow)
        .onChange(of: reduceMotion) { _, now in follow?.reduce = now }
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

            FollowPlaced(content: sheetBody, follow: follow, base: y, travel: travel,
                         closeTravel: closing?.travel ?? travel, screen: screen.height,
                         inset: inset, radius: radius, reduce: reduceMotion,
                         resting: !isPresented && closing == nil, place: place)
                .ignoresSafeArea(keyboardFree ? .keyboard : [])
        }
        .ignoresSafeArea(.container)
        .allowsHitTesting(closing == nil && isPresented)
        .accessibilityHidden(!isPresented && closing == nil)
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
            .overlay(alignment: .top) { grabber.modifier(SheetFormingHidden(follow: follow)) }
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
            let from = grabbedAt ?? grab()
            let to = from + t
            if to >= 0 {
                y = to
            } else if parkable {
                y = -to <= parkDistance ? to : -parkDistance - rubberBand(-to - parkDistance)
            } else {
                y = -rubberBand(-to)
            }
        }
    }

    private func grab() -> CGFloat {
        let from = place.y
        if let follow, follow.on { follow.letGo() }
        grabbedAt = from
        return from
    }

    private func release(_ t: CGFloat, _ v: CGFloat) {
        grabbedAt = nil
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

    private func attachFollow() {
        guard let follow else { return }
        follow.reduce = reduceMotion
        if screen.height > 0 { follow.screen = screen.height }
        let y = $y, height = $sheetHeight, screen = $screen, inset = inset
        follow.handoff = { [weak follow] riseSpeed in
            guard let follow, follow.on, !follow.opening else { return }
            let travel = max(1, height.wrappedValue > 0 ? height.wrappedValue + inset : screen.wrappedValue.height)
            let tall = screen.wrappedValue.height
            let now = travel - follow.visible(screen: tall, peek: follow.peek, rise: follow.rise)
            let speed = -SheetFollow.slope(follow.rise) * (follow.height(screen: tall) - follow.peekHeight) * riseSpeed
            let v = now > 1 && !follow.reduce ? min(20, max(-10, speed / -now)) : 0
            let round = follow.round
            withAnimation(follow.reduce ? .easeOut(duration: 0.2)
                          : .interpolatingSpring(duration: 0.5, bounce: 0, initialVelocity: v),
                          completionCriteria: .removed) {
                follow.opening = true
                follow.scroll = 0
                follow.goal = 0
                follow.settle = 1
            } completion: {
                guard follow.round == round, follow.on, follow.opening else { return }
                var still = Transaction()
                still.disablesAnimations = true
                withTransaction(still) {
                    y.wrappedValue = 0
                    follow.on = false
                    follow.settle = 0
                }
            }
        }
    }

    private func present() {
        let reopening = closing != nil
        closing = nil
        held = false
        if let follow, follow.on {
            y = travel
            mounted = true
            if follow.closing { follow.open(riseSpeed: 0) }
            return
        }
        if mounted {
            withAnimation(reopening ? .spring(duration: 0.35, bounce: 0) : Self.open) { y = 0 }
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
        if let follow, follow.on {
            dismissFollow(follow, to: target)
            return
        }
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
                if follow == nil { mounted = false }
                keyboardFree = false
                closing = nil
            }
        }
    }

    private func dismissFollow(_ follow: SheetFollow, to target: CGFloat) {
        releaseVelocity = 0
        if parked { parked = false }
        y = target
        let round = follow.round
        withAnimation(Self.close, completionCriteria: .removed) {
            follow.opening = false
            follow.goal = target
            follow.settle = 1
            held = false
        } completion: {
            if follow.round == round, follow.on, !follow.opening {
                var still = Transaction()
                still.disablesAnimations = true
                withTransaction(still) {
                    follow.on = false
                    follow.settle = 0
                }
            }
            if !isPresented {
                keyboardFree = false
                closing = nil
            }
        }
    }

    private static var window: (insets: EdgeInsets, size: CGSize) { KeyWindow.metrics }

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
        case .ended: onEnded(t, pan.velocity(in: nil).y)
        case .cancelled: onEnded(0, 0)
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
