import AppKit
import SwiftUI

extension Snapshot {
    private static let conditionCases: [(label: String, state: BuddyState, isError: Bool, condition: MacCondition?, errorDetail: String?, ghosted: Bool)] = [
        ("Keeping awake", .working, false, .awake, nil, false),
        ("Low battery", .working, false, .lowBattery, nil, false),
        ("Offline", .working, false, .offline, nil, false),
        ("Hot", .idle, false, .hot, nil, false),
        ("Failed offline", .attention, true, nil, "offline", false),
        ("On a call", .working, false, .awake, nil, true),
    ]

    /// `conditions.png`: each Mac condition prop (`ConditionProps`) on a few buddies, light and dark,
    /// the Oops! bubble of a session that failed offline, and the faded buddy of a call. Drawn by the
    /// live layers at rest over the static buddy, like the mini clones.
    static func conditionsSheet() -> CGImage? {
        let rows: [(BuddyCharacter, Color)] = [
            (.mochi, Color(white: 0.94)), (.mochi, Color(white: 0.15)), (.sherlock, Color(white: 0.94)),
            (.pip, Color(white: 0.94)), (.puff, Color(white: 0.2)),
        ]
        let sheet = VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                ForEach(conditionCases.indices, id: \.self) { i in
                    Text(conditionCases[i].label).font(.system(size: 13, weight: .semibold)).foregroundStyle(Color(white: 0.3))
                        .frame(width: BuddyLayout.width)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            ForEach(rows.indices, id: \.self) { r in
                HStack(spacing: 4) {
                    ForEach(conditionCases.indices, id: \.self) { i in
                        if let image = conditionScene(rows[r].0, conditionCases[i]) {
                            Image(decorative: image, scale: 2).opacity(conditionCases[i].ghosted ? 0.5 : 1)
                        }
                    }
                }
                .padding(10)
                .background(rows[r].1)
            }
        }
        .background(Color.white)
        let renderer = ImageRenderer(content: sheet.fixedSize())
        renderer.scale = 1.5
        return renderer.cgImage
    }

    /// The buddy's column at 2×: the static scene, with the condition's prop layer over the buddy.
    private static func conditionScene(_ character: BuddyCharacter,
                                       _ c: (label: String, state: BuddyState, isError: Bool, condition: MacCondition?,
                                             errorDetail: String?, ghosted: Bool)) -> CGImage? {
        let height: CGFloat = 140, scale: CGFloat = 2, s = height / 140
        let size = CGSize(width: BuddyLayout.width, height: BuddyLayout.bubbleArea + height)
        let buddy = ImageRenderer(content: BuddyScene(character: character, state: c.state, isError: c.isError,
                                                      project: "my-project", waitingCount: c.state.isWaiting ? 1 : 0,
                                                      height: height, errorDetail: c.errorDetail))
        buddy.scale = scale
        let host = CALayer()
        host.frame = CGRect(x: (BuddyLayout.width - 160 * s) / 2, y: 0, width: 160 * s, height: height)
        ConditionProps(host: host).show(c.condition, character: character, scale: s, contentsScale: scale, animated: false)
        guard let buddyImage = buddy.cgImage,
              let context = CGContext(data: nil, width: Int(size.width * scale), height: Int(size.height * scale),
                                      bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.scaleBy(x: scale, y: scale)
        context.draw(buddyImage, in: CGRect(origin: .zero, size: size))
        context.translateBy(x: host.frame.minX, y: host.frame.minY)
        host.render(in: context)
        return context.makeImage()
    }
}
