import SwiftUI

struct BuddyActions {
    var activate: (String) -> Void
    var dragChanged: () -> Void
    var dragEnded: () -> Void
}

/// Layout shared by the live window and snapshots. The window is the buddy's column (bubble over
/// buddy, `width` wide) with room on its left for the mini clones.
enum BuddyLayout {
    static let width: CGFloat = 240
    static let bubbleArea: CGFloat = 64
    /// Room left of the column for `MiniClones` at the largest size (the row reaches past the
    /// column's own margin there).
    static let minisRoom: CGFloat = (MiniClones.reach - (width - 160) / 2).rounded(.up)

    static func windowSize(height: CGFloat) -> CGSize {
        CGSize(width: minisRoom + width, height: bubbleArea + height)
    }
}

// MARK: - Pure pieces

/// The speech bubble, bottom-aligned in the area above Mochi. A notice, when present, replaces
/// the session bubble for a few seconds. A compacting session that isn't waiting gets a quiet one.
struct BubbleSlot: View {
    let state: BuddyState
    var isError = false
    var project: String?
    /// The tool a permission prompt is for, shown after "Need you!".
    var tool: String?
    var compacting = false
    /// A usage limit's quiet bubble, e.g. "Limit · back at 3:45pm" (the buddy dozes under it).
    var limit: String? = nil
    var notice: Notice?
    /// Said after "Oops!": why it failed, when known ("offline").
    var errorDetail: String?
    var animationKey = ""
    var animated = true
    var onTap: () -> Void = {}

    private var title: String {
        if state == .attention {
            if isError { return errorDetail.map { "Oops! · \($0)" } ?? "Oops!" }
            return tool.map { "Need you! · \(SessionStore.shortened($0, to: 16))" } ?? "Need you!"
        }
        return "Done!"
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            if let notice {
                SpeechBubble(title: notice.title, subtitle: notice.subtitle, urgent: false)
                    .id(notice.id)
                    .transition(.scale(scale: 0.5, anchor: .bottom).combined(with: .opacity))
            } else if state.isWaiting, let project {
                SpeechBubble(title: title, subtitle: project, urgent: state == .attention)
                    .id(animationKey)
                    .onTapGesture(perform: onTap)
                    .transition(.scale(scale: 0.5, anchor: .bottom).combined(with: .opacity))
            } else if compacting, let project {
                SpeechBubble(title: "Compacting…", subtitle: project, urgent: false)
                    .id(animationKey)
                    .onTapGesture(perform: onTap)
                    .transition(.scale(scale: 0.5, anchor: .bottom).combined(with: .opacity))
            } else if let limit, let project {
                SpeechBubble(title: limit, subtitle: project, urgent: false)
                    .id(animationKey)
                    .onTapGesture(perform: onTap)
                    .transition(.scale(scale: 0.5, anchor: .bottom).combined(with: .opacity))
            }
        }
        .frame(width: BuddyLayout.width, height: BuddyLayout.bubbleArea, alignment: .bottom)
        .animation(animated ? .spring(response: 0.35, dampingFraction: 0.7) : nil,
                   value: animationKey + (notice?.id.uuidString ?? ""))
    }
}

/// The buddy plus the waiting badge; tap to activate, drag to move the window.
struct CharacterSlot: View {
    let character: BuddyCharacter
    let state: BuddyState
    var isError = false
    var waitingCount = 0
    let height: CGFloat
    var animationKey = ""
    var animated = true
    /// The context gauge and cost coin (see UsageOverlay.swift).
    var usage: UsageOverlay.Info?
    var onTap: () -> Void = {}
    var onDragChanged: () -> Void = {}
    var onDragEnded: () -> Void = {}

    var body: some View {
        let s = height / 140
        let badge = character.spec.badgeAnchor
        BuddyView(character: character, state: state, isError: isError, height: height, animated: animated)
            .id("\(character.id)|\(animationKey)")
            .overlay {
                if waitingCount > 0 {
                    CountBadge(count: waitingCount).position(x: badge.x * s, y: badge.y * s)
                }
            }
            .overlay {
                if let usage { UsageOverlay(info: usage, s: s) }
            }
            .contentShape(Rectangle())
            .onTapGesture(perform: onTap)
            .gesture(
                DragGesture(minimumDistance: 3)
                    .onChanged { _ in onDragChanged() }
                    .onEnded { _ in onDragEnded() }
            )
    }
}

/// Static composition of the whole window (bubble, buddy, shadow) for `--snapshot`.
struct BuddyScene: View {
    var character: BuddyCharacter = .mochi
    let state: BuddyState
    var isError = false
    var project: String?
    var tool: String?
    var compacting = false
    var limit: String? = nil
    var waitingCount = 0
    let height: CGFloat
    var errorDetail: String?
    var usage: UsageOverlay.Info?

    var body: some View {
        let s = height / 140
        VStack(spacing: 0) {
            BubbleSlot(state: state, isError: isError, project: project, tool: tool, compacting: compacting, limit: limit,
                       errorDetail: errorDetail, animated: false)
            ZStack {
                Ellipse().fill(.black.opacity(0.16)).unit(80, 135, 88, 8, s)
                CharacterSlot(character: character, state: state, isError: isError, waitingCount: waitingCount,
                              height: height, animated: false, usage: usage)
            }
            .frame(width: 160 * s, height: height)
        }
        .frame(width: BuddyLayout.width, height: BuddyLayout.bubbleArea + height)
    }
}

// MARK: - Live views bound to the store

struct BubbleRootView: View {
    @ObservedObject var store: SessionStore
    @ObservedObject var notices: NoticeCenter
    let actions: BuddyActions
    @ObservedObject var conditions: MacConditions

    var body: some View {
        let top = store.top
        BubbleSlot(state: top?.state ?? .idle, isError: top?.isError ?? false, project: top.map(store.name(of:)),
                   tool: top?.isPermissionPrompt == true ? top?.toolLabel : nil, compacting: top?.isCompacting ?? false,
                   limit: top?.limitTitle,
                   notice: notices.current, errorDetail: top.flatMap { conditions.errorDetail(for: $0.id) },
                   animationKey: store.displayKey,
                   onTap: { if let id = top?.id { actions.activate(id) } })
    }
}

struct CharacterRootView: View {
    @ObservedObject var store: SessionStore
    @ObservedObject var settings: Settings
    let actions: BuddyActions

    var body: some View {
        let top = store.top
        CharacterSlot(character: settings.shownCharacter, state: top?.state ?? .idle, isError: top?.isError ?? false,
                      waitingCount: store.waitingCount, height: settings.size.height,
                      animationKey: store.displayKey,
                      usage: UsageOverlay.info(for: top, costCap: settings.costCap),
                      onTap: { if let id = top?.id { actions.activate(id) } },
                      onDragChanged: actions.dragChanged,
                      onDragEnded: actions.dragEnded)
    }
}
