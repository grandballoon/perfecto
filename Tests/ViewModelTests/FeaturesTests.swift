import Foundation
import Testing
@testable import Perfecto

@Suite("Features")
@MainActor
struct FeaturesTests {

    // MARK: – Static configurations

    @Test func everythingHasAll() {
        let f = Features.everything
        #expect(f.chordLayouts == ChordGridLayout.allCases)
        #expect(f.centerSurfaces == CenterSurface.allCases)
        #expect(f.soundCategories == SynthPreset.Category.allCases)
        #expect(f.effects)
        #expect(f.keySlide)
        #expect(f.loops)
        #expect(f.piano)
        #expect(f.scorePractice)
        #expect(f.keyboard)
        #expect(f.gamepad)
        #expect(f.chordLink)
        #expect(f.sampledSounds)
    }

    @Test func v0_1HasOnlyWhatItShould() {
        let f = Features.v0_1
        #expect(f.chordLayouts == ChordGridLayout.allCases)
        #expect(f.centerSurfaces == CenterSurface.allCases)
        #expect(f.effects)
        #expect(f.keySlide)
        #expect(f.loops)
        #expect(f.piano)
        #expect(f.scorePractice)
        #expect(f.keyboard)
        #expect(f.gamepad)
        #expect(f.chordLink)
    }

    @Test func v0_1ExcludesMicSample() {
        let f = Features.v0_1
        #expect(!f.sampledSounds)
        #expect(!f.soundCategories.contains(.recorded))
        #expect(!f.sounds.contains(.micSample))
    }

    @Test func shippingIsV0_1() {
        #expect(Features.shipping == Features.v0_1)
    }

    @Test func scorePracticeNeedsPiano() {
        var f = Features.everything
        f.piano = false
        #expect(!f.offersScorePractice)
        f.piano = true
        f.scorePractice = false
        #expect(!f.offersScorePractice)
    }

    // MARK: – PerformanceState integration

    @Test func appStartsWithinFeatures() {
        let f = Features.v0_1
        let state = PerformanceState(sink: RecordingSink(), features: f)
        #expect(f.chordLayouts.contains(state.chordGridLayout))
        #expect(f.sounds.contains(state.synthPreset))
    }

    @Test func withoutLoopsTheLoopKeyDoesNothing() {
        var f = Features.everything
        f.loops = false
        let state = PerformanceState(sink: RecordingSink(), features: f,
                                     sequencer: SequencerState(defaults: isolatedDefaults()))
        state.tap(.loop)
        #expect(state.quickLoopState.phase == .idle)
    }

    @Test func withLoopsItCountsIn() {
        let clock = ManualClock()
        let state = PerformanceState(sink: RecordingSink(), features: .everything,
                                     sequencer: SequencerState(defaults: isolatedDefaults()),
                                     clock: clock)
        state.quickLoopState.triggerTapped()
        state.quickLoopState.choose(bars: 1)
        if case .countingIn = state.quickLoopState.phase { } else {
            Issue.record("Expected countingIn, got \(state.quickLoopState.phase)")
        }
    }

    @Test func v0_1ChordKeysPlay() {
        let sink = RecordingSink()
        let state = PerformanceState(sink: sink, features: .v0_1)
        state.press(.degree(.I))
        #expect(!sink.calls.isEmpty)
    }

    // MARK: – Menu pages

    @Test func menuPagesExcludeEffectsWhenOff() {
        var f = Features.everything
        f.effects = false
        #expect(!f.menuPages.contains(.effects))
        #expect(f.menuPages.contains(.key))
        #expect(f.menuPages.contains(.sound))
        #expect(f.menuPages.contains(.setup))
    }
}
