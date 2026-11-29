import SwiftUI
import UIKit

/// Where the lap steel's neck lies on a board of a given size, and where a
/// point is on it. The one place that says so: the board draws its neck
/// here and reads its fingers against the same frame, so the two cannot
/// disagree.
///
/// The neck runs along the board's longer side, so it is as long as the
/// screen lets it be however it is held. On its side, the nut is at the
/// leading edge and the highest string at the top, as tab writes it;
/// upright, the board is that turned a quarter clockwise: the nut at the
/// top and the highest string at the trailing edge. Flipped
/// (`flipsStrings`), the strings are the other way across, so on its side
/// the highest string is at the bottom, nearest the player, as a guitar or
/// a steel being played looks.
struct SteelBoard: Equatable {
    let size: CGSize
    var flipsStrings = false

    var axis: Axis { size.width >= size.height ? .horizontal : .vertical }

    /// Where `point` is on the neck: how far along it, from the nut (0) to
    /// the last fret (1), and how far across, from the highest string's
    /// edge (0) to the lowest's (1). A point off the neck is beyond 0 or 1.
    func place(of point: CGPoint) -> (along: Double, across: Double) {
        guard size.width > 0, size.height > 0 else { return (0, 0) }
        let right = Double(point.x / size.width)
        let down = Double(point.y / size.height)
        let (along, across) = axis == .horizontal ? (right, down) : (down, 1 - right)
        return (along, flipsStrings ? 1 - across : across)
    }

    /// The point `along` and `across` the neck are.
    func point(along: Double, across: Double) -> CGPoint {
        let across = flipsStrings ? 1 - across : across
        switch axis {
        case .horizontal: return CGPoint(x: size.width * along, y: size.height * across)
        case .vertical:   return CGPoint(x: size.width * (1 - across), y: size.height * along)
        }
    }

    /// How long the neck is on screen, and how wide.
    var length: CGFloat { axis == .horizontal ? size.width : size.height }
    var width: CGFloat { axis == .horizontal ? size.height : size.width }
}

/// The lap steel, wired to the live performance (`SteelState`): a neck of
/// six strings across 22 frets, played by where fingers are on it. A finger
/// is lit where it is, with the note it is nearest named beside it.
struct SteelView: View {
    @Environment(PerformanceState.self) private var state

    private static let corner: CGFloat = 8

    var body: some View {
        let steel = state.steel
        GeometryReader { geo in
            let board = SteelBoard(size: geo.size, flipsStrings: steel.flipsStrings)
            ZStack {
                SteelNeckDrawing(board: board, playing: steel.steel,
                                 namesIn: steel.showsNotes ? state.homeKey : nil)
                SteelTouchLayer(board: board, steel: steel)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: Self.corner))
        .overlay(RoundedRectangle(cornerRadius: Self.corner).strokeBorder(Color(white: 0.25), lineWidth: 1))
    }
}

/// The neck drawn: the wood, the fret wires and the nut, the marks between
/// the wires, the strings, thicker the lower, the notes named on every
/// fret if they are shown, and a glow where each string is being played,
/// with its note's name.
private struct SteelNeckDrawing: View {
    let board: SteelBoard
    let playing: Steel
    /// The key the frets' names are marked in; nil leaves them unnamed.
    let namesIn: Key?

    private static let wood = Color(red: 0.165, green: 0.122, blue: 0.078)
    private static let wire = Color(white: 0.75)
    private static let nut = Color(red: 0.88, green: 0.82, blue: 0.69)
    private static let string = Color(white: 0.83)
    private static let mark = Color.white.opacity(0.12)
    private static let glow = Color.orange

    /// How thick each string is beside the highest's, highest first.
    private static let gauges: [CGFloat] = [0.5, 0.65, 0.8, 1.0, 1.2, 1.5]

    var body: some View {
        Canvas { context, _ in
            context.fill(Path(CGRect(origin: .zero, size: board.size)), with: .color(Self.wood))
            drawMarks(in: &context)
            drawWires(in: &context)
            drawStrings(in: &context)
            if let namesIn { drawNames(in: &context, key: namesIn) }
            drawFingers(in: &context)
        }
    }

    private func drawWires(in context: inout GraphicsContext) {
        for (fret, wire) in SteelNeck.wires.enumerated() {
            let isNut = fret == 0
            let width: CGFloat = isNut ? 6 : 1.5
            // The nut lies wholly on the neck, against its end.
            let along = isNut ? Double(width / 2 / board.length) : wire
            var path = Path()
            path.move(to: board.point(along: along, across: 0))
            path.addLine(to: board.point(along: along, across: 1))
            context.stroke(path, with: .color(isNut ? Self.nut : Self.wire), lineWidth: width)
        }
    }

    private func drawMarks(in context: inout GraphicsContext) {
        let radius = min(board.width * 0.035, 7)
        for fret in SteelNeck.markedFrets {
            let along = SteelNeck.marker(of: fret)
            // Between strings, as a guitar's dots are: across the middle,
            // or for the double mark a third of the way from either edge.
            let places: [Double] = SteelNeck.doubleMarkedFrets.contains(fret) ? [1 / 3, 2 / 3] : [0.5]
            for across in places {
                let center = board.point(along: along, across: across)
                context.fill(Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius,
                                                    width: radius * 2, height: radius * 2)),
                             with: .color(Self.mark))
            }
        }
    }

    private func drawStrings(in context: inout GraphicsContext) {
        for string in 0..<SteelNeck.stringCount {
            let across = SteelNeck.across(ofString: string)
            var path = Path()
            path.move(to: board.point(along: 0, across: across))
            path.addLine(to: board.point(along: 1, across: across))
            let isSounding = playing.sounding[string] != nil
            context.stroke(path, with: .color(isSounding ? Self.glow.opacity(0.9) : Self.string),
                           lineWidth: 1 + Self.gauges[string] * 2)
        }
    }

    /// Each string's note at each fret, on the fret's wire where the note
    /// is played, in a chip that hides the wire and the string under it:
    /// the key's tonic in orange, its other notes in white and the rest
    /// dim. The open strings' are against the nut, and the last fret's
    /// inside the neck's end.
    private func drawNames(in context: inout GraphicsContext, key: Key) {
        let lane = board.width / CGFloat(SteelNeck.stringCount)
        let size = min(lane * 0.3, 11)
        let chip = CGSize(width: size * 2.1, height: size * 1.45)
        // Along the neck, the chip is never wider than the narrowest gap.
        let narrowest = CGFloat(SteelNeck.wires[SteelNeck.fretCount] - SteelNeck.wires[SteelNeck.fretCount - 1])
            * board.length
        let along = min(chip.width, narrowest - 2)
        let chipSize = board.axis == .horizontal ? CGSize(width: along, height: chip.height)
                                                 : CGSize(width: chip.height, height: along)
        let reach = Double(along / 2 / board.length)
        for (string, open) in playing.tuning.strings.enumerated() {
            let across = SteelNeck.across(ofString: string)
            for fret in 0...SteelNeck.fretCount {
                let note = open + fret
                let place = min(max(SteelNeck.wires[fret], reach), 1 - reach)
                let center = board.point(along: place, across: across)
                let mark = SteelNoteMark(note: note, in: key)
                let rect = CGRect(x: center.x - chipSize.width / 2, y: center.y - chipSize.height / 2,
                                  width: chipSize.width, height: chipSize.height)
                context.fill(Path(roundedRect: rect, cornerRadius: 3), with: .color(Self.wood.opacity(0.92)))
                let name = Text(PitchClass(rawValue: note % 12)!.name)
                    .font(.system(size: size, weight: mark == .outside ? .regular : .semibold,
                                  design: .monospaced))
                    .foregroundStyle(Self.color(of: mark))
                context.draw(name, at: center)
            }
        }
    }

    private static func color(of mark: SteelNoteMark) -> Color {
        switch mark {
        case .tonic:   return .orange
        case .inKey:   return Color(white: 0.92)
        case .outside: return Color(white: 0.42)
        }
    }

    private func drawFingers(in context: inout GraphicsContext) {
        let lane = board.width / CGFloat(SteelNeck.stringCount)
        let radius = min(lane * 0.32, 18)
        for string in 0..<SteelNeck.stringCount {
            guard let fret = playing.fret(of: string), let pitch = playing.pitch(of: string) else { continue }
            let center = board.point(along: SteelNeck.along(ofFret: fret),
                                     across: SteelNeck.across(ofString: string))
            let halo = CGRect(x: center.x - radius * 2, y: center.y - radius * 2,
                              width: radius * 4, height: radius * 4)
            context.fill(Path(ellipseIn: halo),
                         with: .radialGradient(Gradient(colors: [Self.glow.opacity(0.55), Self.glow.opacity(0)]),
                                               center: center, startRadius: radius * 0.5, endRadius: radius * 2))
            context.fill(Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius,
                                                width: radius * 2, height: radius * 2)),
                         with: .color(Self.glow))
            let name = Text(SteelState.name(of: Int(pitch.rounded())))
                .font(.system(size: max(radius * 0.75, 10), weight: .bold, design: .monospaced))
                .foregroundStyle(Color.black)
            context.draw(name, at: center)
        }
    }
}

/// Receives the board's raw touches and plays the steel by them.
private struct SteelTouchLayer: UIViewRepresentable {
    let board: SteelBoard
    let steel: SteelState

    func makeUIView(context: Context) -> SteelTouchView {
        let view = SteelTouchView()
        view.isMultipleTouchEnabled = true
        return view
    }

    func updateUIView(_ view: SteelTouchView, context: Context) {
        view.board = board
        view.steel = steel
    }
}

/// Plays the steel by the fingers on it. A finger takes the string whose
/// lane it comes down in and keeps it; from then on only how far along the
/// neck it is counts. A cancelled touch, or the view leaving the screen,
/// lifts its finger, so a string can never be left sounding.
private final class SteelTouchView: UIView {
    var board = SteelBoard(size: .zero)
    weak var steel: SteelState?

    /// Each touch's finger, numbered as it came down.
    private var fingers: [ObjectIdentifier: Int] = [:]
    private var nextFinger = 0
    private let haptic = UIImpactFeedbackGenerator(style: .light)

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            let place = board.place(of: touch.location(in: self))
            guard (0...1).contains(place.across) else { continue }
            let finger = nextFinger
            nextFinger += 1
            fingers[ObjectIdentifier(touch)] = finger
            haptic.impactOccurred()
            steel?.down(finger, on: SteelNeck.string(at: place.across), at: SteelNeck.fret(at: place.along))
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for touch in touches {
            guard let finger = fingers[ObjectIdentifier(touch)] else { continue }
            let place = board.place(of: touch.location(in: self))
            steel?.move(finger, to: SteelNeck.fret(at: place.along))
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        lift(touches)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        lift(touches)
    }

    override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        guard newWindow == nil else { return }
        fingers.values.forEach { steel?.lift($0) }
        fingers = [:]
    }

    private func lift(_ touches: Set<UITouch>) {
        for touch in touches {
            guard let finger = fingers.removeValue(forKey: ObjectIdentifier(touch)) else { continue }
            steel?.lift(finger)
        }
    }
}

/// The steel's tuning, changed by a swipe along it (`SwipeField`) or
/// chosen from its list. A change mutes what is sounding.
struct SteelTuningField: View {
    @Environment(PerformanceState.self) private var state

    static let width: CGFloat = 124
    private static let tunings = SteelTuning.Family.allCases.flatMap(\.tunings)
    private static let sections = tuningSections()

    var body: some View {
        SwipeField(name: "TUNING", value: Self.tunings.firstIndex(of: state.steel.tuning) ?? 0,
                   range: 0...(Self.tunings.count - 1), textSize: 12,
                   sections: Self.sections,
                   label: { Self.tunings[$0].displayName }) {
            state.steel.tuning = Self.tunings[$0]
        }
        .frame(width: Self.width)
    }

    /// Each family of tunings, over its run of `tunings`.
    private static func tuningSections() -> [SwipeSection] {
        var first = 0
        return SteelTuning.Family.allCases.map { family in
            let count = family.tunings.count
            defer { first += count }
            return SwipeSection(title: family.displayName, values: first...(first + count - 1))
        }
    }
}
