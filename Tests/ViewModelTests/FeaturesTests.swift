import Testing
@testable import Perfecto

@Suite("Features")
struct FeaturesTests {

    @Test func everything_offers_every_part_the_app_has() {
        let all = Features.everything
        #expect(all.playSurfaces == PlaySurface.allCases)
        #expect(all.chordLayouts == ChordGridLayout.allCases)
        #expect(all.centerSurfaces == CenterSurface.allCases)
        #expect(all.soundCategories == SynthPreset.Category.allCases)
        #expect(all.sounds == SynthPreset.Category.allCases.flatMap(\.presets))
        #expect(all.menuPages == SidePanelPage.allCases)
        #expect(all.compassOrder && all.effects && all.keySlide && all.loops && all.piano && all.offersScorePractice)
        #expect(all.keyboard && all.gamepad && all.chordLink && all.sampledSounds)
    }

    @Test func v0_1_is_the_chord_keys_on_the_circle_or_the_bar_and_nothing_more() {
        let release = Features.v0_1
        #expect(release.playSurfaces == [.chordKeys])
        #expect(release.chordLayouts == [.circle, .horizontalBar])
        #expect(release.centerSurfaces == [.compass])
        #expect(release.menuPages == [.key, .sound, .setup])
        #expect(!release.compassOrder && !release.effects && !release.keySlide && !release.loops)
        #expect(!release.piano && !release.offersScorePractice)
        #expect(!release.keyboard && !release.gamepad && !release.chordLink && !release.sampledSounds)
    }

    @Test func v0_1_has_the_synths_sounds_and_not_the_mic_sample() {
        let sounds = Features.v0_1.sounds
        #expect(!sounds.contains(.micSample))
        #expect(sounds == SynthPreset.allCases.filter { $0 != .micSample })
    }

    @Test func the_release_being_made_is_v0_1() {
        #expect(Features.shipping == .v0_1)
    }

    @Test func score_practice_needs_the_piano() {
        var features = Features.everything
        features.piano = false
        #expect(!features.offersScorePractice)
    }
}

@Suite("Features in the app")
@MainActor
struct FeaturesInTheAppTests {

    @Test func the_app_starts_on_what_the_build_offers() {
        var features = Features.v0_1
        features.chordLayouts = [.horizontalBar]
        features.soundCategories = [.bass]
        let state = PerformanceState(sink: RecordingSink(), features: features, clock: ManualClock())
        #expect(state.chordGridLayout == .horizontalBar)
        #expect(state.synthPreset == SynthPreset.Category.bass.presets.first)
        #expect(state.playSurface == .chordKeys)
    }

    @Test func a_start_the_build_offers_is_kept() {
        let state = PerformanceState(sink: RecordingSink(), features: .v0_1, clock: ManualClock())
        #expect(state.chordGridLayout == .circle)
        #expect(state.synthPreset == .initial)
    }

    @Test func without_the_loops_the_loop_and_play_keys_do_nothing_and_midi_still_switches() {
        let state = PerformanceState(sink: RecordingSink(), features: .v0_1, clock: ManualClock())
        state.tap(.loop)
        #expect(state.quickLoopState.phase == .idle)
        state.tap(.playStop)
        #expect(!state.quickLoopState.isRunning)
        state.tap(.midi)
        #expect(state.isExternalSynth)
    }

    @Test func with_the_loops_the_loop_key_counts_in() {
        let state = PerformanceState(sink: RecordingSink(), features: .everything, clock: ManualClock())
        state.tap(.loop)
        #expect(state.quickLoopState.phase != .idle)
    }

    @Test func the_v0_1_chord_keys_play() {
        let sink = RecordingSink()
        let state = PerformanceState(sink: sink, features: .v0_1, clock: ManualClock())
        state.press(.degree(.I))
        #expect(!sink.playCalls.isEmpty)
    }
}
