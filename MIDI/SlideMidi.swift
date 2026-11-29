import Foundation

/// Notes that slide, as MIDI 1.0 can say them: each on a channel of its
/// own, so a pitch bend reaches it alone, as a guitar's strings are sent
/// (and MPE's member channels are). A value, changed by the notes given to
/// it; each change gives back the messages to send (`Message`).
///
/// A note's pitch is a MIDI note and a bend from it, any number of
/// semitones. MIDI's bend reaches only `bendRange` either way, so a note is
/// sent on the semitone nearest its pitch and bent from there, and one that
/// slides past the range is struck again on the semitone it has reached,
/// bent from that (as Velosteel does): a long slide is heard as a few
/// strikes along the way, and short ones and vibrato as one note.
///
/// The keys' notes are on channel 1, so the sliding notes take channels 2
/// to 7, one each: a seventh note at once takes the channel of the one held
/// longest, which is ended first. Each channel is told the bend range once,
/// before its first note (RPN 0), for an instrument that reads it.
struct SlideMidi: Equatable, Sendable {

    enum Message: Equatable, Sendable {
        case noteOn(channel: UInt8, note: UInt8)
        case noteOff(channel: UInt8, note: UInt8)
        /// 14 bits, 8192 the pitch unbent.
        case pitchBend(channel: UInt8, value: UInt16)
        case control(channel: UInt8, controller: UInt8, value: UInt8)
    }

    /// How far a bend reaches either way, in semitones: what GarageBand
    /// and most instruments assume.
    static let bendRange = 2
    /// The channels the notes are sent on, counted from 0: MIDI's 2 to 7.
    static let channels: [UInt8] = Array(1...6)

    private struct Sent: Equatable, Sendable {
        let channel: UInt8
        /// The note sent, which the pitch is bent from.
        var note: UInt8
        var bend: UInt16
        /// When the note was given, to choose the oldest.
        let order: Int
    }

    /// Each note sounding, by its id's number.
    private var sent: [UInt64: Sent] = [:]
    /// The channels told the bend range.
    private var told: Set<UInt8> = []
    /// The channels in the order they were last let go, the longest ago
    /// first, so a note's release rings as long as it can.
    private var free: [UInt8] = SlideMidi.channels
    private var count = 0

    /// Note `id` starts at `note`, `bend` semitones from it.
    mutating func noteOn(_ id: UInt64, note: Int, bend: Double) -> [Message] {
        var messages: [Message] = []
        if free.isEmpty, let oldest = sent.min(by: { $0.value.order < $1.value.order })?.key {
            messages += noteOff(oldest)
        }
        let channel = free.removeFirst()
        if told.insert(channel).inserted { messages += Self.rangeMessages(channel) }
        let (sentNote, value) = Self.place(Double(note) + bend)
        count += 1
        sent[id] = Sent(channel: channel, note: sentNote, bend: value, order: count)
        return messages + [.pitchBend(channel: channel, value: value), .noteOn(channel: channel, note: sentNote)]
    }

    /// Note `id`, struck at `note`, is now `bend` semitones from it.
    mutating func noteChange(_ id: UInt64, note: Int, bend: Double) -> [Message] {
        guard var held = sent[id] else { return [] }
        let pitch = Double(note) + bend
        let reach = Double(Self.bendRange)
        if abs(pitch - Double(held.note)) <= reach {
            let value = Self.value(pitch - Double(held.note))
            guard value != held.bend else { return [] }
            held.bend = value
            sent[id] = held
            return [.pitchBend(channel: held.channel, value: value)]
        }
        let (sentNote, value) = Self.place(pitch)
        let off = Message.noteOff(channel: held.channel, note: held.note)
        held.note = sentNote
        held.bend = value
        sent[id] = held
        return [off, .pitchBend(channel: held.channel, value: value),
                .noteOn(channel: held.channel, note: sentNote)]
    }

    /// Note `id` ends. Its channel's bend is left as it was, so the
    /// release is heard where the note was; the next note there sets it.
    mutating func noteOff(_ id: UInt64) -> [Message] {
        guard let held = sent.removeValue(forKey: id) else { return [] }
        free.append(held.channel)
        return [.noteOff(channel: held.channel, note: held.note)]
    }

    // MARK: – Pitch

    /// The note nearest `pitch` within MIDI's range, and the bend from it.
    private static func place(_ pitch: Double) -> (note: UInt8, bend: UInt16) {
        let note = min(max(Int(pitch.rounded()), 0), 127)
        let offset = min(max(pitch - Double(note), -Double(bendRange)), Double(bendRange))
        return (UInt8(note), value(offset))
    }

    /// A bend of `semitones` as MIDI's 14 bits: 8192 none, 0 the whole
    /// range down and 16383 up.
    static func value(_ semitones: Double) -> UInt16 {
        let share = min(max(semitones / Double(bendRange), -1), 1)
        return UInt16((8192 + share * (share < 0 ? 8192 : 8191)).rounded())
    }

    /// Sets `channel`'s bend range (RPN 0) and closes the RPN again.
    private static func rangeMessages(_ channel: UInt8) -> [Message] {
        [.control(channel: channel, controller: 101, value: 0),
         .control(channel: channel, controller: 100, value: 0),
         .control(channel: channel, controller: 6, value: UInt8(bendRange)),
         .control(channel: channel, controller: 38, value: 0),
         .control(channel: channel, controller: 101, value: 127),
         .control(channel: channel, controller: 100, value: 127)]
    }
}

/// The steel's notes as MIDI, sent on the "Perfecto" source the keys' are
/// (the same `MidiBackend`), each on a channel of its own and bent as it
/// slides (`SlideMidi`). Notes are sent the moment they are given: the
/// steel's are never stamped for later.
@MainActor
final class SlideMidiSink: NoteSink {

    private let backend: any MidiBackend
    private let logger: (any Logger)?
    private var midi = SlideMidi()
    /// Each note's pitch as given, which its changes bend.
    private var notes: [NoteID: Int] = [:]

    init(backend: any MidiBackend, logger: (any Logger)? = nil) {
        self.backend = backend
        self.logger = logger
    }

    func noteOn(_ id: NoteID, note: Int, sound: NoteSound, at time: TimeInterval) {
        notes[id] = note
        send(midi.noteOn(id.number, note: note, bend: Double(sound.bend)))
    }

    func noteChange(_ id: NoteID, sound: NoteSound, at time: TimeInterval) {
        guard let note = notes[id] else { return }
        send(midi.noteChange(id.number, note: note, bend: Double(sound.bend)))
    }

    func noteOff(_ id: NoteID, at time: TimeInterval) {
        guard notes.removeValue(forKey: id) != nil else { return }
        send(midi.noteOff(id.number))
    }

    private func send(_ messages: [SlideMidi.Message]) {
        for message in messages {
            switch message {
            case let .noteOn(channel, note):
                backend.sendNoteOn(note: note, velocity: 100, channel: channel, at: 0)
                logger?.log(.midi_note_sent(note: Int(note), velocity: 100, channel: Int(channel), kind: .noteOn))
            case let .noteOff(channel, note):
                backend.sendNoteOff(note: note, velocity: 0, channel: channel, at: 0)
                logger?.log(.midi_note_sent(note: Int(note), velocity: 0, channel: Int(channel), kind: .noteOff))
            case let .pitchBend(channel, value):
                backend.sendPitchBend(value: value, channel: channel)
            case let .control(channel, controller, value):
                backend.sendControlChange(controller: controller, value: value, channel: channel)
            }
        }
    }
}
