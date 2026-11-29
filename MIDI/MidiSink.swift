import CoreMIDI
import Foundation

// Seam for testing: separates MIDI byte construction from CoreMIDI transport.
@MainActor
protocol MidiBackend: AnyObject {
    /// `time` is when the note starts or ends, in seconds of the device's
    /// uptime; a moment already past means now.
    func sendNoteOn(note: UInt8, velocity: UInt8, channel: UInt8, at time: TimeInterval)
    func sendNoteOff(note: UInt8, velocity: UInt8, channel: UInt8, at time: TimeInterval)
    func sendControlChange(controller: UInt8, value: UInt8, channel: UInt8)
    /// `value` is 14 bits, 8192 the pitch unbent.
    func sendPitchBend(value: UInt16, channel: UInt8)
}

// Production backend. Creates a virtual source (visible to Mac via USB) and an output
// port that sends directly to all destinations (e.g. "GarageBand Virtual In" on-device).
// GarageBand does not auto-subscribe to virtual sources; direct destination sends are required.
@MainActor
final class CoreMidiBackend: MidiBackend {

    private var client:     MIDIClientRef   = 0
    private var source:     MIDIEndpointRef = 0
    private var outputPort: MIDIPortRef     = 0
    private var isReady = false
    private let logger: (any Logger)?

    init(name: String = "Perfecto", logger: (any Logger)? = nil) {
        self.logger = logger
        let clientStatus = MIDIClientCreateWithBlock(name as CFString, &client) { _ in }
        guard clientStatus == noErr else {
            logger?.log(.midi_source_created(name: name, status: clientStatus))
            return
        }
        let sourceStatus = MIDISourceCreateWithProtocol(client, name as CFString, ._1_0, &source)
        MIDIOutputPortCreate(client, "PerfectoOut" as CFString, &outputPort)
        isReady = sourceStatus == noErr
        logger?.log(.midi_source_created(name: name, status: sourceStatus))
    }

    func sendNoteOn(note: UInt8, velocity: UInt8, channel: UInt8, at time: TimeInterval) {
        send(status: 0x90 | (channel & 0x0F), data1: note, data2: velocity, at: time)
    }

    func sendNoteOff(note: UInt8, velocity: UInt8, channel: UInt8, at time: TimeInterval) {
        send(status: 0x80 | (channel & 0x0F), data1: note, data2: velocity, at: time)
    }

    func sendControlChange(controller: UInt8, value: UInt8, channel: UInt8) {
        send(status: 0xB0 | (channel & 0x0F), data1: controller, data2: value)
    }

    func sendPitchBend(value: UInt16, channel: UInt8) {
        send(status: 0xE0 | (channel & 0x0F), data1: UInt8(value & 0x7F), data2: UInt8((value >> 7) & 0x7F))
    }

    // MARK: – Private

    /// Ticks of the host's clock (what MIDI stamps its events in) in a second.
    private let ticksPerSecond: Double = {
        var timebase = mach_timebase_info_data_t()
        mach_timebase_info(&timebase)
        return Double(timebase.denom) / Double(timebase.numer) * 1e9
    }()

    /// `time` nil sends at once. Otherwise the event is stamped with its
    /// moment, and whoever receives it plays it then.
    private func send(status: UInt8, data1: UInt8, data2: UInt8, at time: TimeInterval? = nil) {
        guard isReady else { return }
        let stamp = time.map { MIDITimeStamp(max(0, $0) * ticksPerSecond) } ?? 0
        // UMP MIDI 1.0 channel voice: bits 31-28 = type 0x2, 27-24 = group 0x0,
        // 23-16 = status, 15-8 = data1, 7-0 = data2
        var word = (UInt32(0x20) << 24) | (UInt32(status) << 16)
                 | (UInt32(data1) << 8) | UInt32(data2)
        var eventList = MIDIEventList()
        let packetPtr = MIDIEventListInit(&eventList, ._1_0)
        // MIDIEventListAdd is imported as returning a non-optional pointer, so its
        // result can't signal failure; adding one word to a fresh list always fits.
        _ = MIDIEventListAdd(&eventList, MemoryLayout<MIDIEventList>.size, packetPtr, stamp, 1, &word)

        // Broadcast via virtual source (Mac via USB; apps that subscribe to "Perfecto")
        MIDIReceivedEventList(source, &eventList)

        // Send directly to all destinations (GarageBand Virtual In, etc.)
        let destCount = MIDIGetNumberOfDestinations()
        for i in 0..<destCount {
            let dest = MIDIGetDestination(i)
            let result = MIDISendEventList(outputPort, dest, &eventList)
            if result != noErr {
                logger?.log(.midi_send_failed(status: result, attemptedNote: Int(data1)))
                print("[MIDI] MIDISendEventList dest[\(i)] error: \(result)")
            }
        }
    }
}

// Silent backend — used when CoreMIDI is unavailable or unwanted.
@MainActor
final class NoopMidiBackend: MidiBackend {
    func sendNoteOn(note: UInt8, velocity: UInt8, channel: UInt8, at time: TimeInterval) {}
    func sendNoteOff(note: UInt8, velocity: UInt8, channel: UInt8, at time: TimeInterval) {}
    func sendControlChange(controller: UInt8, value: UInt8, channel: UInt8) {}
    func sendPitchBend(value: UInt16, channel: UInt8) {}
}

/// Broadcasts notes as MIDI note-on/off messages via an on-device virtual source.
/// GarageBand on the same device sees "Perfecto" in its MIDI input list.
/// When the iPhone is connected to a Mac via USB, the source also appears there automatically.
///
/// Channel 1, velocity 100 fixed in v1. Per-note Note Off (no CC 123 / All Notes Off).
///
/// The chorus and the reverb go out as the controllers synths read them
/// from, each time one is switched: its amount while it is on, and none
/// once it is off.
@MainActor
final class MidiSink: NoteSink, EffectsControl {

    static let chorusController: UInt8 = 93
    static let reverbController: UInt8 = 91

    private let backend: any MidiBackend
    private let logger: (any Logger)?
    /// The pitch of each note sent note-on and not yet ended.
    private var sounding: [NoteID: UInt8] = [:]
    /// The value last sent to each controller. An effect that has never been
    /// switched on has none.
    private var sentControllers: [UInt8: UInt8] = [:]

    init(backend: (any MidiBackend)? = nil, logger: (any Logger)? = nil) {
        self.logger  = logger
        self.backend = backend ?? CoreMidiBackend(logger: logger)
    }

    /// MIDI carries no sound: the receiving instrument has its own. The
    /// chorus and the reverb go out as controllers (see `setChorus`).
    func noteOn(_ id: NoteID, note: Int, sound: NoteSound, at time: TimeInterval) {
        let pitch = UInt8(note)   // in range: the NoteSink contract
        sounding[id] = pitch
        backend.sendNoteOn(note: pitch, velocity: 100, channel: 0, at: time)
        logger?.log(.midi_note_sent(note: note, velocity: 100, channel: 0, kind: .noteOn))
    }

    func noteChange(_ id: NoteID, sound: NoteSound, at time: TimeInterval) {}

    /// MIDI knows a note only by its pitch, so a pitch that two notes are
    /// sounding is sent note-off when the last of them ends.
    func noteOff(_ id: NoteID, at time: TimeInterval) {
        guard let pitch = sounding.removeValue(forKey: id), !sounding.values.contains(pitch) else { return }
        backend.sendNoteOff(note: pitch, velocity: 0, channel: 0, at: time)
        logger?.log(.midi_note_sent(note: Int(pitch), velocity: 0, channel: 0, kind: .noteOff))
    }

    func setChorus(_ played: ChorusSettings) {
        send(Self.chorusController, played.isOn ? ChorusSettings.amount : 0, isOn: played.isOn)
    }

    func setReverb(_ played: ReverbSettings) {
        send(Self.reverbController, played.isOn ? ReverbSettings.mix : 0, isOn: played.isOn)
    }

    /// The echoes are this device's own: there is no controller for them
    /// that synths agree on.
    func setDelay(_ played: DelaySettings) {}

    /// The vocoder is a voice at this device's mic: there is nothing of it
    /// to send.
    func setVocoder(_ played: VocoderSettings) {}

    /// Brightness is how this device's own sound is played: nothing is sent.
    func setBrightness(_ played: Float) {}

    /// Sends `amount` (0...1) to `controller`, unless that is the value it
    /// already has. An effect that has never been on sends nothing: there is
    /// nothing of it at the other end to undo.
    private func send(_ controller: UInt8, _ amount: Float, isOn: Bool) {
        guard isOn || sentControllers[controller] != nil else { return }
        let value = UInt8((amount.clamped(to: 0...1) * 127).rounded())
        guard value != sentControllers[controller] else { return }
        sentControllers[controller] = value
        backend.sendControlChange(controller: controller, value: value, channel: 0)
    }

    // MARK: – Diagnostics

    nonisolated static func logTopology() {
        let srcCount  = MIDIGetNumberOfSources()
        let destCount = MIDIGetNumberOfDestinations()
        print("[MIDI] topology: \(srcCount) src, \(destCount) dest")
        for i in 0..<srcCount {
            let ep = MIDIGetSource(i)
            var cf: Unmanaged<CFString>?
            MIDIObjectGetStringProperty(ep, kMIDIPropertyDisplayName, &cf)
            print("[MIDI]   src[\(i)] \(cf?.takeRetainedValue() as String? ?? "?")")
        }
        for i in 0..<destCount {
            let ep = MIDIGetDestination(i)
            var cf: Unmanaged<CFString>?
            MIDIObjectGetStringProperty(ep, kMIDIPropertyDisplayName, &cf)
            print("[MIDI]   dest[\(i)] \(cf?.takeRetainedValue() as String? ?? "?")")
        }
    }
}
