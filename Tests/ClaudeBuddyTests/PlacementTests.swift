import AppKit
import Testing
@testable import ClaudeBuddy

/// A 1440×900 main screen with a 25 pt menu bar and a 70 pt Dock, and a 1920×1080 screen to its right.
private let main = NSRect(x: 0, y: 0, width: 1440, height: 900)
private let mainVisible = NSRect(x: 0, y: 70, width: 1440, height: 805)
private let side = NSRect(x: 1440, y: 0, width: 1920, height: 1080)
private let screens = [(frame: main, visible: mainVisible), (frame: side, visible: side)]
private let window = NSSize(width: 350, height: 184)

struct PlacementTests {
    // MARK: Corners

    @Test func bottomRightKeepsTheMargin() {
        let frame = PlacementMath.cornerFrame(.bottomRight, size: window, visible: mainVisible)
        #expect(frame.maxX == mainVisible.maxX - PlacementMath.margin)
        #expect(frame.minY == mainVisible.minY + PlacementMath.margin)
        #expect(frame.size == window)
    }

    @Test func leftCornersLeaveTheMinisOnScreen() {
        let frame = PlacementMath.cornerFrame(.bottomLeft, size: window, visible: mainVisible)
        #expect(frame.minX == mainVisible.minX)
    }

    @Test func topCornersStayUnderTheMenuBar() {
        for corner in [Placement.topLeft, .topRight] {
            let frame = PlacementMath.cornerFrame(corner, size: window, visible: mainVisible)
            #expect(frame.maxY == mainVisible.maxY)
            #expect(mainVisible.contains(frame))
        }
    }

    @Test func freeStartsAtTheBottomRight() {
        #expect(PlacementMath.cornerFrame(.free, size: window, visible: side)
                == PlacementMath.cornerFrame(.bottomRight, size: window, visible: side))
    }

    // MARK: Screens

    @Test func screenIndexPicksTheLargestOverlap() {
        let frames = [main, side]
        #expect(PlacementMath.screenIndex(for: NSRect(x: 1400, y: 100, width: 200, height: 100), in: frames) == 1)
        #expect(PlacementMath.screenIndex(for: NSRect(x: 1300, y: 100, width: 200, height: 100), in: frames) == 0)
        #expect(PlacementMath.screenIndex(for: NSRect(x: -500, y: 0, width: 100, height: 100), in: frames) == nil)
    }

    @Test func aBuddyStillOnScreenStaysPut() {
        // Tucked half under the Dock, which is still on the screen.
        let column = NSRect(x: 600, y: 10, width: 240, height: 120)
        #expect(PlacementMath.rescued(column, headroom: 64, screens: screens) == column)
    }

    @Test func aBuddyOnAnUnpluggedDisplayComesBack() {
        // It was on the side screen; now only the main one is left.
        let column = NSRect(x: 2800, y: 500, width: 240, height: 120)
        let rescued = PlacementMath.rescued(column, headroom: 64, screens: [screens[0]])
        #expect(rescued.maxX == mainVisible.maxX)
        #expect(rescued.minY == 500)
        #expect(mainVisible.contains(rescued))
    }

    @Test func rescueLeavesRoomForTheBubble() {
        let column = NSRect(x: 2000, y: 2000, width: 240, height: 120)
        let rescued = PlacementMath.rescued(column, headroom: 64, screens: screens)
        #expect(rescued.maxY + 64 <= side.maxY)
        #expect(side.contains(rescued))
    }

    @Test func noScreensLeavesTheBuddyAlone() {
        let column = NSRect(x: 5000, y: 5000, width: 240, height: 120)
        #expect(PlacementMath.rescued(column, headroom: 64, screens: []) == column)
    }

    // MARK: Full screen

    @Test func aWindowCoveringTheScreenIsFullScreen() {
        #expect(PlacementMath.isCovered(main, by: [main]))
        #expect(PlacementMath.isCovered(main, by: [side, main]))
    }

    @Test func onlyTheFrontWindowOnThatScreenCounts() {
        let small = NSRect(x: 100, y: 100, width: 400, height: 300)
        #expect(!PlacementMath.isCovered(main, by: [small, main]))
        #expect(!PlacementMath.isCovered(main, by: [mainVisible]))
        #expect(!PlacementMath.isCovered(main, by: []))
    }

    @Test func coreGraphicsBoundsFlipToAppKit() {
        // A window 25 pt below the top of a 900 pt primary screen.
        let rect = PlacementMath.appKitRect(CGRect(x: 10, y: 25, width: 300, height: 200), primaryHeight: 900)
        #expect(rect == NSRect(x: 10, y: 675, width: 300, height: 200))
    }
}
