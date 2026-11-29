/// What a build of the app offers: a plain value, read where the app is put
/// together and where its screens and menu choose what to show, so a part
/// left out is never offered and nothing below the shell knows of it.
///
/// Every part is in the code and its tests whatever a build offers: a part
/// held back from a release is not deleted or kept on a branch, only left
/// out of that release's list. A release's list is a `static let` here,
/// and the build configuration chooses the list a build has (`build`):
/// Debug has everything, Release the one shipping (`shipping`). Bringing a
/// part back is adding it to the next release's list.
///
/// Saved data is read whole either way: a loop kept by a build that had
/// the effects still has them, and a build without them plays nothing of
/// it, since without the loops nothing plays a loop.
struct Features: Equatable, Sendable {
    /// What the play screen can be played by; with one alone Setup offers
    /// no choice. The app starts on the first of these, of the layouts and
    /// the sounds below, when the one it starts on is left out.
    var playSurfaces: [PlaySurface]
    /// The chord layouts Setup offers.
    var chordLayouts: [ChordGridLayout]
    /// What the edge layout can have in the middle.
    var centerSurfaces: [CenterSurface]
    /// The sounds' categories, on the Sound page and the sound field.
    /// Without `.recorded` the mic sample is neither played nor recorded.
    var soundCategories: [SynthPreset.Category]
    /// Setup's choice of the order the compass offers its chords in
    /// (`ColorStepRanking`). Without it the compass has the one it starts with.
    var compassOrder: Bool
    /// The effects: the effect strip, the Effects page and its key zones.
    var effects: Bool
    /// The slide on a chord key playing its brightness or its inversion.
    var keySlide: Bool
    /// The loops: the loop bar, and the loop and play/stop keys.
    var loops: Bool
    /// The piano along the bottom of the screen.
    var piano: Bool
    /// Score practice, the piano with the whole screen. Only with `piano`.
    var scorePractice: Bool
    /// The computer keyboard as a way to play.
    var keyboard: Bool
    /// A game controller as a way to play.
    var gamepad: Bool
    /// ChordLink: the chord held announced over MIDI as SysEx.
    var chordLink: Bool
    /// The Sound page's sampled instruments, which are still to come.
    var sampledSounds: Bool

    /// Whether score practice can be opened: the piano is offered, and it.
    var offersScorePractice: Bool { piano && scorePractice }

    /// The menu's pages, in the order its tabs show them.
    var menuPages: [SidePanelPage] {
        SidePanelPage.allCases.filter { $0 != .effects || effects }
    }

    /// The sounds, in the order the Sound page lists them.
    var sounds: [SynthPreset] { soundCategories.flatMap(\.presets) }
}

extension Features {
    /// Everything the app has: what a Debug build offers.
    static let everything = Features(
        playSurfaces: PlaySurface.allCases,
        chordLayouts: ChordGridLayout.allCases,
        centerSurfaces: CenterSurface.allCases,
        soundCategories: SynthPreset.Category.allCases,
        compassOrder: true,
        effects: true, keySlide: true, loops: true, piano: true, scorePractice: true,
        keyboard: true, gamepad: true, chordLink: true, sampledSounds: true)

    /// v0.1.0: the chord keys on the circle or the bar, colored by the step
    /// compass, with the key strip, the synth's sounds, and MIDI out.
    static let v0_1 = Features(
        playSurfaces: [.chordKeys],
        chordLayouts: [.circle, .horizontalBar],
        centerSurfaces: [.compass],
        soundCategories: SynthPreset.Category.allCases.filter { $0 != .recorded },
        compassOrder: false,
        effects: false, keySlide: false, loops: false, piano: false, scorePractice: false,
        keyboard: false, gamepad: false, chordLink: false, sampledSounds: false)

    /// The release being made.
    static let shipping = v0_1

    /// What this build offers, by its configuration: the release being made
    /// in a Release build (`SHIPPING`), everything otherwise.
    static var build: Features {
        #if SHIPPING
        shipping
        #else
        everything
        #endif
    }
}
