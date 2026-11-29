import Testing
@testable import Perfecto

@Suite("SteelState")
@MainActor
struct SteelStateTests {

    private func shownSteel(sink: RecordingNoteSink, clock: ManualClock = ManualClock()) -> SteelState {
        let steel = SteelState(sinks: [sink], clock: clock)
        steel.isShown = true
        return steel
    }

    @Test func a_string_struck_starts_its_note_and_a_slide_bends_it() {
        let sink = RecordingNoteSink()
        let steel = shownSteel(sink: sink)
        steel.down(1, on: 3, at: 5)
        #expect(sink.started == [55])
        #expect(sink.sounds.first?.bend == 0)
        steel.move(1, to: 7.5)
        #expect(sink.changes.map(\.bend) == [2.5])
        #expect(sink.sounding == [55])
    }

    @Test func lifting_ends_the_note() {
        let sink = RecordingNoteSink()
        let steel = shownSteel(sink: sink)
        steel.down(1, on: 3, at: 5)
        steel.lift(1)
        #expect(sink.sounding.isEmpty)
    }

    @Test func a_string_struck_again_ends_its_last_note_first() {
        let sink = RecordingNoteSink()
        let steel = shownSteel(sink: sink)
        steel.down(1, on: 3, at: 5)
        steel.down(2, on: 3, at: 7)
        #expect(sink.started == [55, 57])
        #expect(sink.sounding == [57])
        steel.lift(2)
        // Handed back to the first finger: a slide of the note at 7.
        #expect(sink.changes.last?.bend == -2)
        steel.lift(1)
        #expect(sink.sounding.isEmpty)
    }

    @Test func notes_have_the_hosts_sound() {
        @MainActor final class Host: SteelHost {
            var steelSound: NoteSound { NoteSound(preset: .initial, brightness: 0.4) }
        }
        let host = Host()
        let sink = RecordingNoteSink()
        let steel = shownSteel(sink: sink)
        steel.host = host
        steel.down(1, on: 0, at: 0)
        steel.move(1, to: 1)
        #expect(sink.sounds.first?.brightness == 0.4)
        #expect(sink.changes.first?.brightness == 0.4)
    }

    @Test func notes_are_stamped_with_the_clocks_time() {
        let sink = RecordingNoteSink()
        let clock = ManualClock()
        let steel = shownSteel(sink: sink, clock: clock)
        clock.advance(seconds: 1.5)
        steel.down(1, on: 0, at: 0)
        #expect(sink.startTimes == [clock.time])
    }

    @Test func off_the_screen_nothing_sounds_and_going_off_it_lets_go() {
        let sink = RecordingNoteSink()
        let steel = SteelState(sinks: [sink], clock: ManualClock())
        steel.down(1, on: 0, at: 0)
        #expect(sink.started.isEmpty)
        steel.isShown = true
        steel.down(1, on: 0, at: 0)
        steel.down(2, on: 5, at: 0)
        steel.isShown = false
        #expect(sink.sounding.isEmpty)
        #expect(steel.steel.sounding.isEmpty)
    }

    @Test func retuning_ends_what_sounds() {
        let sink = RecordingNoteSink()
        let steel = shownSteel(sink: sink)
        steel.down(1, on: 0, at: 0)
        steel.tuning = .openG
        #expect(sink.sounding.isEmpty)
        #expect(steel.tuning == .openG)
    }

    @Test func the_display_names_the_notes_sounding_low_to_high() {
        let steel = shownSteel(sink: RecordingNoteSink())
        #expect(steel.text == "—")
        steel.down(1, on: 0, at: 0)
        steel.down(2, on: 5, at: 0.1)
        #expect(steel.text == "D2  D4")
    }

    @Test func the_play_surface_shows_the_steel_and_takes_the_keyboards_chords_away() {
        let sink = RecordingSink()
        let state = PerformanceState(sink: sink, clock: ManualClock())
        #expect(!state.steel.isShown)
        state.playSurface = .steel
        #expect(state.steel.isShown)
        state.press(.degree(.I))
        #expect(sink.playCalls.isEmpty)
        state.playSurface = .chordKeys
        #expect(!state.steel.isShown)
        state.press(.degree(.I))
        #expect(!sink.playCalls.isEmpty)
    }

    @Test func leaving_the_screen_lets_go_of_the_strings() {
        let notes = RecordingNoteSink()
        let state = PerformanceState(sink: RecordingSink(), steelSinks: [notes], clock: ManualClock())
        state.playSurface = .steel
        state.steel.down(1, on: 2, at: 3)
        #expect(notes.sounding == [57])
        state.enterBackground()
        #expect(notes.sounding.isEmpty)
    }
}
