import CoreGraphics
import Testing
@testable import Perfecto

/// The play screen on its side: a compass a third smaller in the bottom
/// leading corner, and the column with the chord keys against the trailing
/// edge.
@Suite("CornerCompassLayout")
struct CornerCompassLayoutTests {

    /// About a phone on its side.
    private let size = CGSize(width: 760, height: 390)

    @Test func theCompassHasAThirdLessArea() {
        let compass = CornerCompassLayout(size: size).compass
        let full = (size.width / 2 - 2 * CornerCompassLayout.margin)
            * (size.height - 2 * CornerCompassLayout.margin)
        #expect(abs(compass.width * compass.height - full * 2 / 3) < 0.001)
    }

    @Test func theCompassIsInTheBottomLeadingCorner() {
        let compass = CornerCompassLayout(size: size).compass
        #expect(compass.minX == CornerCompassLayout.edgeMargin)
        #expect(abs(compass.maxY - (size.height - CornerCompassLayout.edgeMargin)) < 0.001)
    }

    @Test func theCompassIsClearOfTheMenuButton() {
        let compass = CornerCompassLayout(size: size).compass
        #expect(compass.minY > SidePanelLayout.buttonTop + SidePanelLayout.buttonSize)
    }

    @Test func theColumnIsAgainstTheTrailingEdge() {
        let column = CornerCompassLayout(size: size).column
        #expect(column.maxX == size.width - CornerCompassLayout.edgeMargin)
        #expect(column.maxY == size.height - CornerCompassLayout.edgeMargin)
        #expect(column.minX > CornerCompassLayout(size: size).compass.maxX)
    }

    @Test func noSizeLeavesNoNegativeFrames() {
        let layout = CornerCompassLayout(size: .zero)
        #expect(layout.compass.width == 0 && layout.compass.height == 0)
        #expect(layout.column.width == 0 && layout.column.height == 0)
    }
}
