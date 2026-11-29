import Testing
@testable import Perfecto

@Suite("SlideMidi")
struct SlideMidiTests {

    private static func rpn(_ channel: UInt8) -> [SlideMidi.Message] {
        [.control(channel: channel, controller: 101, value: 0),
         .control(channel: channel, controller: 100, value: 0),
         .control(channel: channel, controller: 6, value: 2),
         .control(channel: channel, controller: 38, value: 0),
         .control(channel: channel, controller: 101, value: 127),
         .control(channel: channel, controller: 100, value: 127)]
    }

    @Test func a_bend_is_fourteen_bits_centred_on_8192() {
        #expect(SlideMidi.value(0) == 8192)
        #expect(SlideMidi.value(2) == 16383)
        #expect(SlideMidi.value(-2) == 0)
        #expect(SlideMidi.value(1) == 12288)
        #expect(SlideMidi.value(9) == 16383)
    }

    @Test func a_first_note_tells_its_channel_the_range_then_is_bent_and_struck() {
        var midi = SlideMidi()
        #expect(midi.noteOn(1, note: 60, bend: 0)
                == Self.rpn(1) + [.pitchBend(channel: 1, value: 8192), .noteOn(channel: 1, note: 60)])
    }

    @Test func a_note_given_bent_is_sent_on_the_semitone_nearest_and_bent_from_it() {
        var midi = SlideMidi()
        let sent = midi.noteOn(1, note: 60, bend: 0.75)
        #expect(sent.suffix(2) == [.pitchBend(channel: 1, value: SlideMidi.value(-0.25)),
                                   .noteOn(channel: 1, note: 61)])
    }

    @Test func a_slide_within_range_only_bends() {
        var midi = SlideMidi()
        _ = midi.noteOn(1, note: 60, bend: 0)
        #expect(midi.noteChange(1, note: 60, bend: 1.5) == [.pitchBend(channel: 1, value: SlideMidi.value(1.5))])
        #expect(midi.noteChange(1, note: 60, bend: 1.5).isEmpty)
    }

    @Test func a_slide_past_the_range_strikes_again_where_it_has_got_to() {
        var midi = SlideMidi()
        _ = midi.noteOn(1, note: 60, bend: 0)
        #expect(midi.noteChange(1, note: 60, bend: 2.6)
                == [.noteOff(channel: 1, note: 60), .pitchBend(channel: 1, value: SlideMidi.value(-0.4)),
                    .noteOn(channel: 1, note: 63)])
        // From there it bends again, from 63.
        #expect(midi.noteChange(1, note: 60, bend: 4) == [.pitchBend(channel: 1, value: SlideMidi.value(1))])
        #expect(midi.noteOff(1) == [.noteOff(channel: 1, note: 63)])
    }

    @Test func notes_at_once_each_have_a_channel_and_the_range_is_told_once() {
        var midi = SlideMidi()
        _ = midi.noteOn(1, note: 60, bend: 0)
        let second = midi.noteOn(2, note: 64, bend: 0)
        #expect(second == Self.rpn(2) + [.pitchBend(channel: 2, value: 8192), .noteOn(channel: 2, note: 64)])
        #expect(midi.noteChange(2, note: 64, bend: 1) == [.pitchBend(channel: 2, value: SlideMidi.value(1))])
        _ = midi.noteOff(1)
        _ = midi.noteOff(2)
        // Channel 1 is told nothing again.
        var all: [SlideMidi.Message] = []
        for id in 3...8 { all += midi.noteOn(UInt64(id), note: 50, bend: 0) }
        #expect(all.filter { if case .control = $0 { true } else { false } }.count == 6 * 4)
    }

    @Test func a_channel_let_go_longest_ago_is_taken_first() {
        var midi = SlideMidi()
        _ = midi.noteOn(1, note: 60, bend: 0)  // channel 1
        _ = midi.noteOff(1)
        // 2 to 6 are still unused and older than 1's release.
        #expect(midi.noteOn(2, note: 60, bend: 0).last == .noteOn(channel: 2, note: 60))
    }

    @Test func a_seventh_note_ends_the_oldest_and_takes_its_channel() {
        var midi = SlideMidi()
        for id in 1...6 { _ = midi.noteOn(UInt64(id), note: 40 + id, bend: 0) }
        #expect(midi.noteOn(7, note: 70, bend: 0)
                == [.noteOff(channel: 1, note: 41), .pitchBend(channel: 1, value: 8192),
                    .noteOn(channel: 1, note: 70)])
        #expect(midi.noteOff(1).isEmpty)
    }

    @Test func a_note_unknown_sends_nothing() {
        var midi = SlideMidi()
        #expect(midi.noteChange(9, note: 60, bend: 1).isEmpty)
        #expect(midi.noteOff(9).isEmpty)
    }
}

@Suite("SlideMidiSink")
@MainActor
struct SlideMidiSinkTests {

    @Test func the_steels_slide_goes_out_bent_on_its_own_channel() {
        let backend = RecordingMidiBackend()
        let steel = SteelState(sinks: [SlideMidiSink(backend: backend)], clock: ManualClock())
        steel.isShown = true
        steel.down(1, on: 3, at: 5)   // Open D: G3
        steel.move(1, to: 6)
        steel.lift(1)
        #expect(backend.noteOnCalls.map(\.note) == [55])
        #expect(backend.noteOnCalls.map(\.channel) == [1])
        #expect(backend.noteOffCalls.map(\.note) == [55])
        #expect(backend.bends.map(\.value) == [8192, SlideMidi.value(1)])
        #expect(backend.bends.allSatisfy { $0.channel == 1 })
    }
}
