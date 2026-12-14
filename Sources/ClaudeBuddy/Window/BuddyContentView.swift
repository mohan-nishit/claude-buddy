import AppKit
import Combine
import SwiftUI

/// The panel's content. Bottom to top:
///   shadow · mini clones · body (back effects, Mochi, front effects) · bubble
/// The buddy's column (body and bubble) sits at the right; the mini clones stand to its left.
/// `body` and `bubble` are plain unflipped views wrapping the SwiftUI hosts. Core Animation moves
/// the wrappers (`BuddyMotion`), and the effect views host looping layers (`BuddyEffects`).
/// Animating the hosting views' own layers directly is unreliable: they are flipped, which
/// reversed the jump in testing.
@MainActor
final class BuddyContentView: NSView {
    private let store: SessionStore
    private let settings: Settings
    private let shadowView = NSView()
    private let bodyView = NSView()
    private let backEffects = EffectLayerView()
    private let frontEffects = EffectLayerView()
    private let minisView = EffectLayerView()
    private let minis: MiniClones
    private let bubbleView = NSView()
    private let mochiHost: FirstMouseHostingView<CharacterRootView>
    private let bubbleHost: FirstMouseHostingView<BubbleRootView>
    private var motionKey: String?
    private var subscriptions = Set<AnyCancellable>()
    private var hoverArea: NSTrackingArea?
    private let conditions: MacConditions
    /// The Mac condition props (`ConditionProps`), over the buddy but outside its moving body.
    private let conditionsView = EffectLayerView()
    private let conditionProps: ConditionProps

    /// The pointer entered or left Mochi (not the bubble area).
    var onHoverChanged: ((Bool) -> Void)?

    /// Menu shown when right-clicking Mochi or the bubble.
    var menuProvider: (() -> NSMenu?)? {
        didSet {
            mochiHost.menuProvider = menuProvider
            bubbleHost.menuProvider = menuProvider
        }
    }

    /// Mochi's frame in screen coordinates.
    var mochiScreenFrame: NSRect {
        guard let window else { return .zero }
        return window.convertToScreen(convert(bodyView.frame, to: nil))
    }

    init(store: SessionStore, settings: Settings, notices: NoticeCenter, conditions: MacConditions, actions: BuddyActions) {
        self.store = store
        self.settings = settings
        self.conditions = conditions
        mochiHost = FirstMouseHostingView(rootView: CharacterRootView(store: store, settings: settings, actions: actions))
        bubbleHost = FirstMouseHostingView(rootView: BubbleRootView(store: store, notices: notices, actions: actions,
                                                                    conditions: conditions))
        minis = MiniClones(host: minisView.layer!)
        conditionProps = ConditionProps(host: conditionsView.layer!)
        super.init(frame: NSRect(origin: .zero, size: BuddyLayout.windowSize(height: settings.size.height)))
        wantsLayer = true

        shadowView.wantsLayer = true
        shadowView.layer?.backgroundColor = NSColor.black.withAlphaComponent(0.16).cgColor
        for view in [bodyView, bubbleView, mochiHost, bubbleHost] as [NSView] {
            view.wantsLayer = true
        }
        mochiHost.sizingOptions = []
        bubbleHost.sizingOptions = []

        bodyView.addSubview(backEffects)
        bodyView.addSubview(mochiHost)
        bodyView.addSubview(frontEffects)
        bubbleView.addSubview(bubbleHost)
        addSubview(shadowView)
        addSubview(minisView)
        addSubview(bodyView)
        addSubview(bubbleView)
        layoutParts()

        // Restart motion and effects whenever what the buddy shows, or which buddy it is, changes.
        store.$sessions
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.updateMotion()
                self?.updateMinis()
            }
            .store(in: &subscriptions)
        settings.$shownCharacter
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.updateMotion(force: true)
                self?.updateMinis()
            }
            .store(in: &subscriptions)

        // Mac condition props: above the buddy, below the bubble; they follow the conditions and the buddy.
        addSubview(conditionsView, positioned: .above, relativeTo: bodyView)
        conditions.$shown.map { _ in }.merge(with: settings.$shownCharacter.map { _ in })
            .receive(on: DispatchQueue.main)
            .sink { [weak self] in self?.updateConditionProps() }
            .store(in: &subscriptions)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        updateMotion(force: true)
        layoutMinis()
        updateConditionProps()
    }

    /// Positions the parts for the current size (this view is not flipped: y grows upwards).
    func layoutParts() {
        let height = settings.size.height
        let s = height / 140
        setFrameSize(BuddyLayout.windowSize(height: height))
        let column = BuddyLayout.minisRoom
        let mochiFrame = NSRect(x: column + (BuddyLayout.width - 160 * s) / 2, y: 0, width: 160 * s, height: height)
        bodyView.frame = mochiFrame
        for view in [backEffects, mochiHost, frontEffects] as [NSView] {
            view.frame = bodyView.bounds
        }
        bubbleView.frame = NSRect(x: column, y: height, width: BuddyLayout.width, height: BuddyLayout.bubbleArea)
        minisView.frame = bounds
        bubbleHost.frame = bubbleView.bounds
        // Shadow ellipse: centre (80, 135), 88×8 on Mochi's canvas.
        shadowView.frame = NSRect(x: mochiFrame.minX + 36 * s, y: 1 * s, width: 88 * s, height: 8 * s)
        shadowView.layer?.cornerRadius = 4 * s
        updateTrackingAreas()
        updateMotion(force: true)
        layoutMinis()
        conditionsView.frame = mochiFrame
        updateConditionProps()
    }

    // Tracking areas with .activeAlways work although our app is never the active one.
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let hoverArea { removeTrackingArea(hoverArea) }
        let area = NSTrackingArea(rect: bodyView.frame, options: [.mouseEnteredAndExited, .activeAlways],
                                  owner: self, userInfo: nil)
        addTrackingArea(area)
        hoverArea = area
    }

    override func mouseEntered(with event: NSEvent) { onHoverChanged?(true) }
    override func mouseExited(with event: NSEvent) { onHoverChanged?(false) }

    private func layoutMinis() {
        guard let window else { return }
        minis.layout(buddyFrame: bodyView.frame, scale: settings.size.height / 140, contentsScale: window.backingScaleFactor)
        updateMinis()
    }

    private func updateMinis() {
        guard window != nil else { return }
        minis.update(agents: store.runningAgents, character: settings.shownCharacter)
    }

    private func updateConditionProps() {
        guard let window else { return }
        conditionProps.show(conditions.shown, character: settings.shownCharacter, scale: settings.size.height / 140,
                            contentsScale: window.backingScaleFactor)
    }

    private func updateMotion(force: Bool = false) {
        guard let window,
              let body = bodyView.layer, let shadow = shadowView.layer, let bubble = bubbleView.layer,
              let back = backEffects.layer, let front = frontEffects.layer else { return }
        let key = store.displayKey
        guard force || key != motionKey else { return }
        motionKey = key
        let state = store.top?.state ?? .idle
        let character = settings.shownCharacter
        let s = settings.size.height / 140
        BuddyMotion.apply(state, workingMotion: character.spec.workingMotion,
                          body: body, shadow: shadow, bubble: bubble, scale: s)
        BuddyEffects.apply(state, isError: store.top?.isError ?? false, character: character,
                           back: back, front: front, scale: s, contentsScale: window.backingScaleFactor)
    }
}

/// Lets the first click land on the buddy even though our app is never active, and shows
/// `menuProvider`'s menu on right-click.
final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    var menuProvider: (() -> NSMenu?)?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func rightMouseDown(with event: NSEvent) {
        if let menu = menuProvider?() {
            NSMenu.popUpContextMenu(menu, with: event, for: self)
        } else {
            super.rightMouseDown(with: event)
        }
    }
}
