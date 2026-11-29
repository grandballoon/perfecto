import Foundation

/// How the lap steel's six strings are tuned: each an open chord, so the
/// bar laid straight across a fret plays a chord, as a steel is played.
/// The strings are listed from the highest, which is drawn farthest from
/// the player, to the lowest.
enum SteelTuning: CaseIterable, Sendable {
    case openD
    case openE
    case openG
    case c6

    /// Each string's open note, a MIDI note, the highest string first.
    var strings: [Int] {
        switch self {
        case .openD: return [62, 57, 54, 50, 45, 38]  // D4 A3 F#3 D3 A2 D2
        case .openE: return [64, 59, 56, 52, 47, 40]  // E4 B3 G#3 E3 B2 E2
        case .openG: return [62, 59, 55, 50, 47, 38]  // D4 B3 G3 D3 B2 D2
        case .c6:    return [64, 60, 57, 52, 48, 43]  // E4 C4 A3 E3 C3 G2
        }
    }

    var displayName: String {
        switch self {
        case .openD: return "Open D"
        case .openE: return "Open E"
        case .openG: return "Open G"
        case .c6:    return "C6"
        }
    }
}

/// The steel's neck: where its frets are along it and its strings across
/// it, each as a share of its length or width. The one place that says
/// so: the neck is drawn by it and a finger is read against it, so the two
/// cannot disagree.
///
/// The frets are spaced as a real neck's are, each a twelfth root of two
/// nearer the last than the one before, and scaled so the last fret's wire
/// is at the far end. A fret's note is under its wire, so a finger between
/// two wires plays a pitch between their notes.
enum SteelNeck {
    static let stringCount = 6
    static let fretCount = 22
    /// The frets marked with a dot between their wire and the one before,
    /// as a guitar's are; the twelfth with two.
    static let markedFrets = [3, 5, 7, 9, 12, 15, 17, 19, 21]
    static let doubleMarkedFrets: Set<Int> = [12]

    /// How far along the neck each fret's wire is, from the nut (0) to the
    /// last fret (1).
    static let wires: [Double] = {
        let last = 1 - 1 / pow(2, Double(fretCount) / 12)
        return (0...fretCount).map { (1 - 1 / pow(2, Double($0) / 12)) / last }
    }()

    /// How far along the neck a marked fret's dot is: halfway between its
    /// wire and the one before.
    static func marker(of fret: Int) -> Double {
        (wires[fret] + wires[fret - 1]) / 2
    }

    /// The fret `along` the neck is at, and any part of the way to the
    /// next: a fret's wire is the fret itself, and between two wires the
    /// share of the way from one to the other. Before the nut is the open
    /// string, past the last fret the last.
    static func fret(at along: Double) -> Double {
        guard along > wires[0] else { return 0 }
        guard along < wires[fretCount] else { return Double(fretCount) }
        let above = wires.firstIndex { along <= $0 } ?? fretCount
        let below = wires[above - 1]
        return Double(above - 1) + (along - below) / (wires[above] - below)
    }

    /// How far along the neck `fret` is, the inverse of `fret(at:)`.
    static func along(ofFret fret: Double) -> Double {
        let fret = min(max(fret, 0), Double(fretCount))
        let below = Int(fret.rounded(.down))
        guard below < fretCount else { return wires[fretCount] }
        return wires[below] + (fret - Double(below)) * (wires[below + 1] - wires[below])
    }

    /// How far across the neck `string` lies, from the highest string's
    /// edge (0) to the lowest's (1): each string in the middle of a lane
    /// of its own, the lanes as wide as one another.
    static func across(ofString string: Int) -> Double {
        (Double(string) + 0.5) / Double(stringCount)
    }

    /// The string whose lane `across` is in. A place off the neck is on
    /// the nearest string.
    static func string(at across: Double) -> Int {
        min(max(Int((across * Double(stringCount)).rounded(.down)), 0), stringCount - 1)
    }
}

/// What the fingers on the steel do to its strings, as data for the shell
/// to sound.
enum SteelEffect: Equatable, Sendable {
    /// `string` is struck: `note` starts, `bend` semitones from its pitch.
    /// A string that was sounding is struck again.
    case strike(string: Int, note: Int, bend: Double)
    /// The note `string` is sounding slides to `bend` semitones from the
    /// pitch it was struck at.
    case slide(string: Int, bend: Double)
    /// `string` stops sounding.
    case mute(string: Int)
}

/// The lap steel being played: its tuning, the fingers on its strings and
/// what each string sounds. A value, changed by what the fingers do; each
/// change gives back what is to be heard of it (`SteelEffect`).
///
/// A finger comes down on a string and stays on it wherever it goes, as
/// the bar does: only along the neck is read from then on. Each string is
/// one voice, so of the fingers on a string the one that came down last
/// plays it, and lifting that one hands the string to the finger beneath,
/// which it slides to without being struck again.
///
/// A string's pitch is exactly where its finger is: its open note and the
/// fret under the finger, any part of the way between two. It is struck at
/// the nearest whole fret and bent from there, so a finger that moves
/// along the neck is one note sliding, as far as it goes.
struct Steel: Equatable, Sendable {

    /// A finger on a string, how far along the neck it is, in frets.
    struct Finger: Equatable, Sendable {
        let id: Int
        var fret: Double
    }

    /// What a string is sounding.
    struct Sounding: Equatable, Sendable {
        /// The note the string was struck at, which it is bent from.
        let note: Int
        /// The fret under the finger playing it.
        var fret: Double
    }

    private(set) var tuning: SteelTuning
    /// The fingers on each string, the oldest first.
    private(set) var fingers: [Int: [Finger]] = [:]
    /// What each string that is sounding sounds.
    private(set) var sounding: [Int: Sounding] = [:]

    init(tuning: SteelTuning = .openD) {
        self.tuning = tuning
    }

    /// The pitch `string` is sounding, as a MIDI note and any part of a
    /// semitone; nil while it is not.
    func pitch(of string: Int) -> Double? {
        sounding[string].map { Double(tuning.strings[string]) + $0.fret }
    }

    /// The fret under the finger playing `string`, while it sounds.
    func fret(of string: Int) -> Double? {
        sounding[string]?.fret
    }

    // MARK: – Fingers

    /// Finger `id` comes down on `string`, `fret` frets along the neck: the
    /// string is struck there.
    mutating func down(_ id: Int, on string: Int, at fret: Double) -> [SteelEffect] {
        guard tuning.strings.indices.contains(string) else { return [] }
        let fret = Self.clamped(fret)
        fingers[string, default: []].append(Finger(id: id, fret: fret))
        let note = tuning.strings[string] + Int(fret.rounded())
        sounding[string] = Sounding(note: note, fret: fret)
        return [.strike(string: string, note: note, bend: bend(of: string))]
    }

    /// Finger `id` moves to `fret` along the neck. Its string slides with
    /// it if it is the finger playing it.
    mutating func move(_ id: Int, to fret: Double) -> [SteelEffect] {
        guard let (string, index) = place(of: id) else { return [] }
        let fret = Self.clamped(fret)
        fingers[string]?[index].fret = fret
        guard index == fingers[string]!.count - 1, sounding[string]?.fret != fret else { return [] }
        sounding[string]?.fret = fret
        return [.slide(string: string, bend: bend(of: string))]
    }

    /// Finger `id` lifts. If it was playing its string, the finger beneath
    /// takes the string over, and with none the string is muted.
    mutating func lift(_ id: Int) -> [SteelEffect] {
        guard let (string, index) = place(of: id) else { return [] }
        fingers[string]!.remove(at: index)
        let wasPlaying = index == fingers[string]!.count
        guard wasPlaying else { return [] }
        if let beneath = fingers[string]!.last {
            guard sounding[string]?.fret != beneath.fret else { return [] }
            sounding[string]?.fret = beneath.fret
            return [.slide(string: string, bend: bend(of: string))]
        }
        fingers[string] = nil
        sounding[string] = nil
        return [.mute(string: string)]
    }

    /// Every finger lifts at once, and every string is muted.
    mutating func liftAll() -> [SteelEffect] {
        defer {
            fingers = [:]
            sounding = [:]
        }
        return sounding.keys.sorted().map { .mute(string: $0) }
    }

    /// Tunes the strings to `tuning`. Whatever was sounding is muted, and
    /// the fingers are lifted with it.
    mutating func tune(to tuning: SteelTuning) -> [SteelEffect] {
        guard tuning != self.tuning else { return [] }
        let muted = liftAll()
        self.tuning = tuning
        return muted
    }

    // MARK: – Helpers

    /// How far `string`'s pitch is from the note it was struck at.
    private func bend(of string: Int) -> Double {
        guard let sounding = sounding[string] else { return 0 }
        return Double(tuning.strings[string]) + sounding.fret - Double(sounding.note)
    }

    /// The string finger `id` is on, and where it is among that string's.
    private func place(of id: Int) -> (string: Int, index: Int)? {
        for (string, held) in fingers {
            if let index = held.firstIndex(where: { $0.id == id }) { return (string, index) }
        }
        return nil
    }

    private static func clamped(_ fret: Double) -> Double {
        min(max(fret, 0), Double(SteelNeck.fretCount))
    }
}
