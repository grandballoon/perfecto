import Foundation
import Observation

/// What the lap steel needs from whatever plays the chords.
@MainActor
protocol SteelHost: AnyObject {
    /// The sound a string's note is struck with: the keys' sound, with the
    /// effects as set.
    var steelSound: NoteSound { get }
}

/// The lap steel, played: the shell around `Steel`, which says what the
/// fingers do to the strings. It holds the steel, hands it each finger, and
/// sounds what it gives back on its note sinks: a string struck is a note
/// started, a slide a change of the note's bend (`NoteSound.bend`), which a
/// sink with a sound of its own glides to, and a mute the note's end.
///
/// It is a line of notes of its own, beside the keys' chords, and no mode
/// knows of it. Its notes are not recorded by a loop.
@Observable
@MainActor
final class SteelState {

    private(set) var steel = Steel()

    /// How the strings are tuned. A change mutes what is sounding.
    var tuning: SteelTuning {
        get { steel.tuning }
        set {
            guard newValue != steel.tuning else { return }
            sound(steel.tune(to: newValue))
            logger?.log(.steel_tuned(tuning: newValue.displayName))
        }
    }

    /// Whether the strings are drawn the other way across the neck
    /// (`SteelBoard.flipsStrings`): on its side, the highest at the bottom,
    /// nearest the player. It changes nothing that sounds.
    var flipsStrings = false {
        didSet {
            guard flipsStrings != oldValue else { return }
            logger?.log(.steel_strings_flipped(isOn: flipsStrings))
        }
    }

    /// Whether every fret of every string is named with its note, marked
    /// by how it stands to the key (`SteelNoteMark`). It changes nothing
    /// that sounds.
    var showsNotes = true {
        didSet {
            guard showsNotes != oldValue else { return }
            logger?.log(.steel_notes_shown(isOn: showsNotes))
        }
    }

    /// Whether the steel is on screen. Off it, nothing of its sounds.
    var isShown = false {
        didSet { if !isShown { liftAll() } }
    }

    /// The notes sounding, low to high, each named by the semitone it is
    /// nearest; a dash while none is.
    var text: String {
        let pitches = steel.tuning.strings.indices.compactMap(steel.pitch(of:)).sorted()
        guard !pitches.isEmpty else { return "—" }
        return pitches.map { Self.name(of: Int($0.rounded())) }.joined(separator: "  ")
    }

    @ObservationIgnored weak var host: (any SteelHost)?

    private let sinks: [any NoteSink]
    private let clock: any ClockTickable
    private let logger: (any Logger)?
    /// The note each string is sounding, and the sound it was struck with,
    /// which a slide bends.
    @ObservationIgnored private var notes: [Int: (id: NoteID, sound: NoteSound)] = [:]

    /// `sinks` sound the strings' notes; without any the steel is silent.
    init(sinks: [any NoteSink] = [], clock: any ClockTickable, logger: (any Logger)? = nil) {
        self.sinks = sinks
        self.clock = clock
        self.logger = logger
    }

    // MARK: – Fingers

    /// Finger `id` comes down on `string`, `fret` frets along the neck.
    func down(_ id: Int, on string: Int, at fret: Double) {
        guard isShown else { return }
        sound(steel.down(id, on: string, at: fret))
    }

    /// Finger `id` moves to `fret` along the neck, on the string it came
    /// down on.
    func move(_ id: Int, to fret: Double) {
        sound(steel.move(id, to: fret))
    }

    /// Finger `id` lifts.
    func lift(_ id: Int) {
        sound(steel.lift(id))
    }

    /// Every finger lifts, so nothing is left sounding.
    func liftAll() {
        sound(steel.liftAll())
    }

    // MARK: – Sound

    private func sound(_ effects: [SteelEffect]) {
        let time = clock.time
        for effect in effects {
            switch effect {
            case let .strike(string, note, bend):
                end(string, at: time)
                let id = NoteID.next()
                var sound = host?.steelSound ?? NoteSound()
                sound.bend = Float(bend)
                notes[string] = (id, sound)
                sinks.forEach { $0.noteOn(id, note: note, sound: sound, at: time) }
                logger?.log(.steel_string_struck(string: string, note: note))
            case let .slide(string, bend):
                guard var held = notes[string] else { continue }
                held.sound.bend = Float(bend)
                notes[string] = held
                sinks.forEach { $0.noteChange(held.id, sound: held.sound, at: time) }
            case let .mute(string):
                end(string, at: time)
            }
        }
    }

    private func end(_ string: Int, at time: TimeInterval) {
        guard let held = notes.removeValue(forKey: string) else { return }
        sinks.forEach { $0.noteOff(held.id, at: time) }
    }

    /// A MIDI note's name and octave, middle C being C4.
    static func name(of note: Int) -> String {
        "\(PitchClass(rawValue: note % 12)!.name)\(note / 12 - 1)"
    }
}
