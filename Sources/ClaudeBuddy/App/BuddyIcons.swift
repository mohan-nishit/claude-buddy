import AppKit
import SwiftUI

/// 18 pt template silhouettes of each buddy, for the menu bar and the Buddy menu.
/// Drawn in a flipped context (y grows downwards); eyes are punched out.
@MainActor
enum BuddyIcons {
    private static var cache: [BuddyCharacter: NSImage] = [:]

    static func icon(for character: BuddyCharacter) -> NSImage {
        if let image = cache[character] { return image }
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            guard let cg = NSGraphicsContext.current?.cgContext else { return false }
            cg.setFillColor(NSColor.black.cgColor)
            cg.setStrokeColor(NSColor.black.cgColor)
            cg.setLineCap(.round)
            character.spec.icon(cg)
            return true
        }
        image.isTemplate = true
        cache[character] = image
        return image
    }

    static func drawMochi(_ cg: CGContext) {
        cg.addPath(DumplingShape().path(in: CGRect(x: 2, y: 5.5, width: 14, height: 11.5)).cgPath)
        cg.fillPath()
        cg.setLineWidth(1.3)
        cg.move(to: CGPoint(x: 9, y: 6))
        cg.addQuadCurve(to: CGPoint(x: 9.6, y: 2.6), control: CGPoint(x: 8.3, y: 4.2))
        cg.strokePath()
        leaf(cg, center: CGPoint(x: 7.3, y: 2.6), angle: -0.5, width: 4)
        leaf(cg, center: CGPoint(x: 11.6, y: 2.2), angle: 0.4, width: 4.4)
        cg.fillPath()
        eyes(cg, y: 10, left: 5.7, right: 10.4)
    }

    static func drawBolt(_ cg: CGContext) {
        cg.addPath(CGPath(roundedRect: CGRect(x: 2.5, y: 6, width: 13, height: 10.5), cornerWidth: 2.5, cornerHeight: 2.5, transform: nil))
        cg.fillPath()
        cg.setLineWidth(1.2)
        cg.move(to: CGPoint(x: 9, y: 6))
        cg.addLine(to: CGPoint(x: 9, y: 3.2))
        cg.strokePath()
        cg.fillEllipse(in: CGRect(x: 7.5, y: 0.8, width: 3, height: 3))
        // Screen outline, then eyes inside it.
        cg.setBlendMode(.clear)
        cg.addPath(CGPath(roundedRect: CGRect(x: 4.3, y: 7.8, width: 9.4, height: 6.4), cornerWidth: 1.5, cornerHeight: 1.5, transform: nil))
        cg.fillPath()
        cg.setBlendMode(.normal)
        cg.fill(CGRect(x: 6.2, y: 9.6, width: 1.6, height: 2.6))
        cg.fill(CGRect(x: 10.2, y: 9.6, width: 1.6, height: 2.6))
    }

    static func drawPuff(_ cg: CGContext) {
        for (x, y, r) in [(6.0, 11.5, 3.6), (8.6, 8.4, 4.4), (12.4, 10.6, 3.8)] {
            cg.addEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
        }
        cg.addPath(CGPath(roundedRect: CGRect(x: 2.4, y: 10.5, width: 13.6, height: 5.5), cornerWidth: 2.7, cornerHeight: 2.7, transform: nil))
        cg.fillPath()
        eyes(cg, y: 10.6, left: 6.4, right: 10.3)
    }

    static func drawPrickle(_ cg: CGContext) {
        cg.addPath(CGPath(roundedRect: CGRect(x: 6.5, y: 3, width: 5, height: 9.5), cornerWidth: 2.5, cornerHeight: 2.5, transform: nil))
        cg.addPath(CGPath(roundedRect: CGRect(x: 3.2, y: 5, width: 2.2, height: 4.6), cornerWidth: 1.1, cornerHeight: 1.1, transform: nil))
        cg.addPath(CGPath(roundedRect: CGRect(x: 3.2, y: 8.2, width: 4, height: 1.8), cornerWidth: 0.9, cornerHeight: 0.9, transform: nil))
        cg.addPath(CGPath(roundedRect: CGRect(x: 12.6, y: 6.2, width: 2.2, height: 4.6), cornerWidth: 1.1, cornerHeight: 1.1, transform: nil))
        cg.addPath(CGPath(roundedRect: CGRect(x: 10.8, y: 9.2, width: 4, height: 1.8), cornerWidth: 0.9, cornerHeight: 0.9, transform: nil))
        cg.addPath(CGPath(rect: CGRect(x: 4.6, y: 12, width: 8.8, height: 1.7), transform: nil))
        cg.move(to: CGPoint(x: 5.4, y: 13.7))
        cg.addLine(to: CGPoint(x: 12.6, y: 13.7))
        cg.addLine(to: CGPoint(x: 11.8, y: 17))
        cg.addLine(to: CGPoint(x: 6.2, y: 17))
        cg.closePath()
        cg.fillPath()
        eyes(cg, y: 6.2, left: 7.4, right: 9.6, size: CGSize(width: 1.2, height: 1.7))
    }

    static func drawPip(_ cg: CGContext) {
        for (x, angle) in [(7.9, -0.45), (9.0, 0.0), (10.1, 0.45)] {
            var t = CGAffineTransform(translationX: x, y: 3.6).rotated(by: angle)
            if let tuft = CGPath(ellipseIn: CGRect(x: -0.8, y: -2.2, width: 1.6, height: 4.4), transform: &t) as CGPath? {
                cg.addPath(tuft)
            }
        }
        cg.addEllipse(in: CGRect(x: 2.5, y: 4.5, width: 13, height: 12))
        cg.fillPath()
        eyes(cg, y: 8.6, left: 6.1, right: 10.3)
        cg.setBlendMode(.clear)
        cg.move(to: CGPoint(x: 7.7, y: 11.6))
        cg.addLine(to: CGPoint(x: 10.3, y: 11.6))
        cg.addLine(to: CGPoint(x: 9, y: 13.4))
        cg.closePath()
        cg.fillPath()
        cg.setBlendMode(.normal)
    }

    static func drawInky(_ cg: CGContext) {
        cg.addEllipse(in: CGRect(x: 2.5, y: 1.5, width: 13, height: 11))
        cg.fillPath()
        cg.setLineWidth(1.8)
        for (x, d) in [(4.6, -1.0), (7.3, -1.0), (10.7, 1.0), (13.4, 1.0)] {
            cg.move(to: CGPoint(x: x, y: 10.5))
            cg.addQuadCurve(to: CGPoint(x: x + d * 1.2, y: 15.6), control: CGPoint(x: x, y: 14.6))
            cg.addQuadCurve(to: CGPoint(x: x + d * 2.4, y: 14.8), control: CGPoint(x: x + d * 2, y: 16.6))
        }
        cg.strokePath()
        eyes(cg, y: 6.4, left: 6.2, right: 10)
    }

    static func leaf(_ cg: CGContext, center: CGPoint, angle: CGFloat, width: CGFloat) {
        let leaf = LeafShape().path(in: CGRect(x: -width / 2, y: -1.1, width: width, height: 2.2)).cgPath
        var transform = CGAffineTransform(translationX: center.x, y: center.y).rotated(by: angle)
        if let placed = leaf.copy(using: &transform) { cg.addPath(placed) }
    }

    static func eyes(_ cg: CGContext, y: CGFloat, left: CGFloat, right: CGFloat,
                             size: CGSize = CGSize(width: 1.9, height: 2.5)) {
        cg.setBlendMode(.clear)
        cg.fillEllipse(in: CGRect(x: left, y: y, width: size.width, height: size.height))
        cg.fillEllipse(in: CGRect(x: right, y: y, width: size.width, height: size.height))
        cg.setBlendMode(.normal)
    }
}
