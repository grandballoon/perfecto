/// Which parts of the app a build ships. Debug builds get everything;
/// Release builds get only what `Features.shipping` says, via the
/// `SHIPPING` Swift compilation condition.
///
/// The gate is a plain value read at the shell: a part held back is never
/// offered, and nothing below the views knows of it.
struct Features: Equatable, Sendable {

    /// The chord layouts offered in Setup.
    var chordLayouts: [ChordGridLayout]
    /// The center surfaces offered for the edge layout.
    var centerSurfaces: [CenterSurface]
    /// The sound categories shown on the Sound page.
    var soundCategories: [SynthPreset.Category]
    /// Whether the effect strip and the Effects page are offered.
    var effects: Bool
    /// Whether a finger's place on a chord key plays anything (the slide).
    var keySlide: Bool
    /// Whether the loop button and the loop bar are offered.
    var loops: Bool
    /// Whether the piano is offered in Setup.
    var piano: Bool
    /// Whether score practice is offered (the piano expanded).
    var scorePractice: Bool
    /// Whether the computer keyboard plays.
    var keyboard: Bool
    /// Whether a game controller plays.
    var gamepad: Bool
    /// Whether ChordLink is announced.
    var chordLink: Bool
    /// Whether the Samples section is shown on the Sound page.
    var sampledSounds: Bool

    // MARK: – Computed

    /// Whether the piano's expand button opens score practice.
    var offersScorePractice: Bool { piano && scorePractice }

    /// The menu's pages: Effects only when effects are offered.
    var menuPages: [SidePanelPage] {
        SidePanelPage.allCases.filter { page in
            switch page {
            case .effects: return effects
            default:       return true
            }
        }
    }

    /// The sounds offered, in the order the Sound page and the sound field
    /// list them: each category's presets, only the categories shipped.
    var sounds: [SynthPreset] {
        soundCategories.flatMap(\.presets)
    }

    // MARK: – Configurations

    /// Everything the app can do: debug builds and tests.
    static let everything = Features(
        chordLayouts:    ChordGridLayout.allCases,
        centerSurfaces:  CenterSurface.allCases,
        soundCategories: SynthPreset.Category.allCases,
        effects:         true,
        keySlide:        true,
        loops:           true,
        piano:           true,
        scorePractice:   true,
        keyboard:        true,
        gamepad:         true,
        chordLink:       true,
        sampledSounds:   true
    )

    /// v0.1.0: Play mode alone, stripped to a solid first release.
    static let v0_1 = Features(
        chordLayouts:    ChordGridLayout.allCases,
        centerSurfaces:  CenterSurface.allCases,
        soundCategories: SynthPreset.Category.allCases.filter { $0 != .recorded },
        effects:         true,
        keySlide:        true,
        loops:           true,
        piano:           true,
        scorePractice:   true,
        keyboard:        true,
        gamepad:         true,
        chordLink:       true,
        sampledSounds:   false
    )

    /// What this build ships.
    static let shipping = v0_1

    /// What the running build offers: everything in Debug, only what ships
    /// in Release.
    static var build: Features {
        #if SHIPPING
        return shipping
        #else
        return everything
        #endif
    }
}
