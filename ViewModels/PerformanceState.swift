import Foundation
import Observation

enum ChordGridLayout: CaseIterable {
    case grid
    case circle
    case horizontalBar
    case octave
    case edge

    var displayName: String {
        switch self {
        case .grid:          return "Grid"
        case .circle:        return "Circle"
        case .horizontalBar: return "Horizontal bar"
        case .octave:        return "Piano octave"
        case .edge:          return "Edge"
        }
    }

    var detail: String {
        switch self {
        case .grid:          return "Default staggered Nashville grid."
        case .circle:        return "Root chord in the centre, six chords arranged clockwise around the edge."
        case .horizontalBar: return "In landscape, one tall row of all seven chords. Portrait uses the grid."
        case .octave:        return "The twelve notes from C to B as a piano has them, each the root of a chord. A note of the key plays its chord in the key; a note outside it plays a chord borrowed from the nearest scale that has it."
        case .edge:          return "In landscape, the seven chords up one side of the screen and down the other, the root in a bottom corner, around a large color surface in the middle. Portrait uses the circle."
        }
    }
}

/// Which hand the edge layout is laid out for. Right-handed, the root is in
/// the bottom leading corner, so the left hand chooses the chords as a
/// guitarist's frets them and the right colors them in the middle;
/// left-handed, everything is mirrored and the root is in the bottom
/// trailing corner.
enum Handedness: CaseIterable {
    case right
    case left
}

/// What the edge layout has in the middle, between its two columns of
/// chord keys: a surface that colors the chord held. Each is drawn by
/// `EdgeCenterSurface`; a new one is a case here and a view there, and
/// Setup offers the choice once there is more than one.
enum CenterSurface: CaseIterable {
    /// The step compass, grown to the middle, its corners holding the
    /// compass's own switches (`StepCompassSurface.hasCorners`).
    case compass
    /// A table of chord qualities that never moves (`ColorTable`), each
    /// played on whatever chord is held.
    case table
    /// The compass's steps as a tree drawn from the chord held
    /// (`ColorTree`): a branch for each place, and from the one a finger
    /// is on, a step further.
    case tree

    var displayName: String {
        switch self {
        case .compass: return "Compass"
        case .table:   return "Table"
        case .tree:    return "Tree"
        }
    }
}

/// What the play screen is played by: the chord keys, with the compass
/// that colors their chords, or the lap steel (`SteelState`), whose strings
/// are played note by note and slid along its neck.
enum PlaySurface: CaseIterable {
    case chordKeys
    case steel

    var displayName: String {
        switch self {
        case .chordKeys: return "Chord keys"
        case .steel:     return "Lap steel"
        }
    }

    var detail: String {
        switch self {
        case .chordKeys: return "The seven chords of the key, in the chord layout chosen below, colored by the step compass."
        case .steel:     return "Six strings across a neck of 22 frets, in a guitar's tunings (standard, E♭, drop D, DADGAD, all fourths), an open tuning (D, E, G, A, C) or a steel's (Dobro G, C6), chosen by the tuning beside the sound. A finger stays on the string it comes down on and slides the note along the neck, between the frets too. Its notes have the keys' sound and the effects as set, and go out over MIDI each string on a channel of its own (2 to 7), bent as it slides; the loops do not record them."
        }
    }
}

extension Handedness {
    var displayName: String {
        switch self {
        case .right: return "Right"
        case .left:  return "Left"
        }
    }
}

/// How the chord keys are arranged on screen.
enum ChordKeyArrangement: Equatable {
    /// The staggered Nashville grid, four keys over three.
    case grid
    /// The root in the centre, the other six around it.
    case circle
    /// All seven in one row.
    case row
    /// An octave of piano keys, a key to each note: the chords' roots
    /// (`ChordKey.root`), where the others have the seven degrees.
    case octave
    /// The seven degrees in two columns at the screen's sides, the root's
    /// bottom to top and the other's top to bottom, around a surface in
    /// the middle (`EdgeKeyLayout`), laid out for `Handedness`.
    case edge(Handedness)
}

extension ChordGridLayout {
    /// The arrangement this layout gives a screen held upright or on its
    /// side, for a player of `handedness`. Every screen that shows the
    /// chord keys asks here, so they all show the layout chosen.
    func arrangement(isLandscape: Bool, handedness: Handedness) -> ChordKeyArrangement {
        switch self {
        case .grid:          return .grid
        case .circle:        return .circle
        case .horizontalBar: return isLandscape ? .row : .grid
        case .octave:        return .octave
        case .edge:          return isLandscape ? .edge(handedness) : .circle
        }
    }
}

extension ColorStepRanking {
    var displayName: String {
        switch self {
        case .theory: return "Theory"
        case .common: return "Common"
        }
    }
}

@Observable
@MainActor
final class PerformanceState {
    var key = Key(root: .C, scale: .major) {
        didSet {
            guard key != oldValue else { return }
            timelinePlayer?.live = liveSettings
            logger?.log(.key_changed(key: "\(key.root.name) \(key.scale.displayName)"))
        }
    }
    /// How the keys' chords are voiced, as set: the octave and the
    /// inversion. A change reaches the chord being held at once, tied to
    /// it, so only the notes that move are struck.
    var voicing = KeyVoicing(octave: 4, inversion: .root) {
        didSet {
            guard voicing != oldValue else { return }
            timelinePlayer?.live = liveSettings
            if voicing.octave != oldValue.octave { logger?.log(.octave_changed(octave: voicing.octave)) }
            if voicing.inversion != oldValue.inversion {
                logger?.log(.inversion_changed(steps: voicing.inversion.steps))
            }
            mode.onColorChange(state: self)
        }
    }
    /// The octave the keys' chords are built in, as set.
    var octave: Int {
        get { voicing.octave }
        set { voicing.octave = newValue }
    }
    /// The octaves the keys can be set to.
    nonisolated static let octaves = 2...7
    /// How far the keys' chords are rolled from root position, as set
    /// (`Inversion`).
    var inversion: Inversion {
        get { voicing.inversion }
        set { voicing.inversion = newValue }
    }
    /// The inversions the keys can be set to, as steps: two octaves of a
    /// four-note chord either way.
    nonisolated static let inversions = -8...8

    /// The key the chord keys are in now: the key zone's under the finger
    /// if it has one of its own (`KeyZone.key`), the key chosen otherwise.
    var homeKey: Key { effects.heldZone?.key ?? key }
    /// The key a chord played now is in: the key the keys are in, or for a
    /// root outside it the key its chord is borrowed from (`ChordKey.chord`).
    var playedKey: Key { activeKey?.chord(in: homeKey).key ?? homeKey }
    /// Whether the voicing field keeps what it is set to (`VoicingField`).
    /// While it does not, the field is played: the chords are held where
    /// its finger is and go back to the voicing as set when it lifts.
    var keepsVoicing = true {
        didSet {
            guard keepsVoicing != oldValue else { return }
            logger?.log(.voicing_keep_switched(isOn: keepsVoicing))
        }
    }
    /// How far the voicing field's finger holds the chords from the voicing
    /// as set, while the field does not keep it.
    private(set) var voicingBend = VoicingBend.none
    /// The voicing as the voicing field has it: as set, and as far from
    /// that as its finger holds it.
    var heldVoicing: KeyVoicing { voicing.bent(by: voicingBend) }

    /// The octave a chord of the key the keys are in is built in now: the
    /// key zone's under the finger if it has one of its own, or else the
    /// octave chosen, as far up or down as the voicing field holds it.
    private var builtOctave: Int {
        (effects.heldZone?.octave ?? octave) + voicingBend.octaves
    }
    /// The octave a chord played now is in: the one chords are built in,
    /// moved as the key played moves it (`ChordKey.octaveShift`).
    var playedOctave: Int {
        builtOctave + (activeKey?.octaveShift(in: homeKey) ?? 0)
    }
    /// The inversion a chord played now is in: the key zone's under the
    /// finger if it has one of its own, the inversion chosen otherwise,
    /// rolled as far as the slide plays it (`EffectsState.slideRoll`) and
    /// the voicing field holds it.
    var playedInversion: Inversion {
        (effects.heldZone?.inversion ?? inversion).rolled(by: effects.slideRoll + voicingBend.steps)
    }
    private(set) var synthPreset: SynthPreset = .initial
    /// Always within `MusicalTime.tempoRange`; change it with `setBPM`.
    private(set) var bpm = MusicalTime.defaultTempo

    var chordGridLayout: ChordGridLayout = .circle
    /// Which hand the edge layout is laid out for (`Handedness`).
    var handedness = Handedness.right {
        didSet {
            guard handedness != oldValue else { return }
            logger?.log(.handedness_switched(hand: handedness.displayName))
        }
    }
    /// What the edge layout has in the middle (`CenterSurface`). A color
    /// played or kept on one surface does not carry over to the next.
    var centerSurface = CenterSurface.compass {
        didSet {
            guard centerSurface != oldValue else { return }
            logger?.log(.center_surface_switched(surface: centerSurface.displayName))
            compassCleared()
        }
    }
    /// What the play screen is played by (`PlaySurface`). The surface left
    /// lets go of whatever it held.
    var playSurface = PlaySurface.chordKeys {
        didSet {
            guard playSurface != oldValue else { return }
            logger?.log(.play_surface_switched(surface: playSurface.displayName))
            if playSurface != .chordKeys {
                keyboard.releaseAll()
                gamepad.releaseAll()
                release(heldKeys)
                letGoOfHeldColor()
                releaseVoicing()
            }
            steel.isShown = playSurface == .steel
        }
    }
    /// Whether the play screen has the key strip (`KeyStrip`): the key and
    /// the voicing.
    var showsKeyStrip = true
    var isExternalSynth: Bool = false {
        didSet { output?.isExternalSynth = isExternalSynth }
    }

    private(set) var mode: any PerformanceMode = PlayMode()
    /// The order the step compass's choices are in (`ColorStepRanking`).
    var compassRanking = ColorStepRanking.theory {
        didSet {
            guard compassRanking != oldValue else { return }
            logger?.log(.compass_ranking_switched(ranking: compassRanking.displayName))
            compassColorChanged()
        }
    }
    /// Whether the step compass keeps what it is set to. While it does not,
    /// a place plays while a finger is on it, a step from the plain chord,
    /// and can come down before the chord, so the chord starts colored.
    /// While it does, each place tapped is a step from the last (two adds
    /// are a 9th chord), kept for every chord until the middle clears it.
    var keepsCompassColor = false {
        didSet {
            guard keepsCompassColor != oldValue else { return }
            logger?.log(.compass_keep_switched(isOn: keepsCompassColor))
            heldPath = []
            compassWalk = []
            tableTones = nil
            compassColorChanged()
        }
    }
    /// Whether the compass names each place by the chord it plays on the
    /// chord held. Off, its places keep their own names ("+ tone", "raise"),
    /// whatever chord is held. It changes nothing that sounds.
    var compassShowsChords = true
    /// How the color surfaces and the octave help keep to the key
    /// (`KeyAssistance`): not at all, by coloring what is in the key and
    /// what is not, or by greying out what is not so it plays nothing.
    var keyAssistance = KeyAssistance.colorCode {
        didSet {
            guard keyAssistance != oldValue else { return }
            logger?.log(.key_assistance_switched(assistance: keyAssistance.displayName))
            // A color kept out of the key is heard or not from now on.
            if tableTones != nil { tableColorChanged() } else { compassColorChanged() }
        }
    }
    /// The places a finger holds, played on top of the walk kept: the
    /// compass's one place while it does not keep, or the path to the tree's
    /// node a finger is on, which the walk takes up when it lifts.
    private(set) var heldPath: [CompassPlace] = []
    /// The places tapped while the compass keeps, in order: each a step
    /// from where the last led, so each degree takes the walk as its own.
    private(set) var compassWalk: [CompassPlace] = []
    /// The places the color is made by: the walk kept, if the compass
    /// keeps, then the places held.
    var compassPlaces: [CompassPlace] { (keepsCompassColor ? compassWalk : []) + heldPath }
    /// The color table's quality playing (`ColorTable`), held or kept by
    /// the pin as the compass's places are. While there is one it is the
    /// color, on every degree, and the places are not.
    private(set) var tableTones: ChordTones? = nil

    /// The live chord color for `degree`: the table's quality if one is
    /// playing, or else the compass's places, each a step resolved against
    /// the degree that plays in `key` (the key being played, unless another
    /// is given). With neither, the diatonic triad plays. While the key
    /// assistance holds to the key, a quality or a step out of it on this
    /// degree is not heard: the table's is the triad, and the walk leaves
    /// the step out.
    func color(for degree: Degree, in key: Key? = nil) -> ChordColor {
        let key = key ?? playedKey
        if let tableTones {
            let isInKey = KeyAssistance.isInKey(tableTones, key: key, degree: degree)
            return keyAssistance.sounds(isInKey: isInKey) ? .tones(tableTones) : .base
        }
        let places = compassPlaces
        guard !places.isEmpty else { return .base }
        return .tones(keyAssistance.walk(places, from: StepCompass.base(key: key, degree: degree),
                                         key: key, degree: degree, ranking: compassRanking))
    }
    private(set) var activeDegree: Degree? = nil
    /// The chord keys that are down, oldest first; the last is the active press.
    private(set) var heldKeys: [ChordKey] = []
    /// The key whose press is the active one; nil while none is down.
    var activeKey: ChordKey? { heldKeys.last }
    /// How far up each held key its finger is, 0 at the bottom to 1 at the
    /// top. The active key's is the one that plays the effects (`EffectsState.slide`).
    private var slides: [ChordKey: Float] = [:]
    private(set) var currentVoicing: Voicing? = nil
    /// The context `currentVoicing` was built from; a single note of the
    /// active chord (lead) is sent with it.
    private var currentContext: ChordContext? = nil
    private(set) var activeVoicingText = "—"

    /// What this build offers (`Features`): the screens and the menu show
    /// only what it has, and the start is within it.
    let features: Features
    let sequencerState: SequencerState
    let quickLoopState: QuickLoopState
    let effects: EffectsState
    /// The computer keyboard, as a way to play the keys and the compass.
    let keyboard: KeyboardState
    /// A game controller, as one more way to play them.
    let gamepad: GamepadState
    /// The piano along the bottom of the screen, lit with what is sounding.
    let piano: PianoState
    /// Score practice, on the piano when it has the whole screen.
    let practice: ScorePracticeState
    let micSample: MicSampleState
    /// Whether the app may use the mic, for the sample and the vocoder.
    let micAccess: MicAccess
    /// The lap steel, the play screen's other surface (`PlaySurface`).
    let steel: SteelState

    private let sink:   any ChordEventSink
    /// Hears the chord that is held, whole (ChordLink).
    private let chordListener: (any ChordEventSink)?
    /// Makes the sink a layer of the timeline sounds its notes through.
    private let layerSink: () -> any ChordEventSink
    /// The sequencer whose timeline is playing.
    private var playingSequencer: SequencerState?
    /// Plays the sequencer's timeline against the clock, under whatever mode is on.
    private var timelinePlayer: TimelinePlayer?
    /// How long after the clock's time the layers' sinks sound their notes.
    let layerLead: Double
    /// The sound of the notes the keys play.
    private let liveSound: (any SoundControl)?
    private let output: AudioOutput?
    /// What is told the tempo, to keep time with it.
    private let tempoListener: (any TempoControl)?
    private let clock:  any ClockTickable
    private let logger: (any Logger)?

    /// Designated initializer. Sinks, clock and logger are always injected.
    /// Production: pass a NotePlayer on the audio and MIDI sinks, the same
    /// player as `liveSound`, the same clock, the announcer, the audio
    /// output and a FileLogger.
    /// Tests: pass RecordingSink + ManualClock + RecordingLogger; omit the output.
    ///
    /// `sink` sounds the notes, so it sits behind the arpeggiator and hears
    /// one note at a time while that is on. `chordListener` is told which
    /// chord is held, whole, however its notes are being played.
    /// `liveSound` is given the preset and the sound effects as they are
    /// played, for the notes the keys start; `effectsListener` follows the
    /// effects beside it (MIDI does).
    /// `layerSink` makes a sink for each layer of the timeline, so layers
    /// sound together: production passes a new `NotePlayer` on the same note
    /// sinks each time, and a sink that is a `SoundControl` is given each of
    /// its chords' own sound. Without one, layers share `sink`.
    /// `layerLead` is the lead those sinks were made with (see
    /// `NotePlayer`), so a loop recorded over them lands where it was heard.
    /// `micGate` says whether the mic sample may be recorded.
    /// `sequencer` is the app's sequencer and its saved timeline; tests pass
    /// one with a store of its own.
    /// `keyboard` is the computer keyboard and its saved map, likewise,
    /// and `gamepad` a game controller and its.
    /// `piano` is the piano whose lines the sinks above were made with
    /// (`PianoState.line`); without one the piano stays dark.
    /// `practiceSinks` are what score practice plays its score on, and
    /// `steelSinks` what the lap steel's strings sound on.
    /// `features` is what the build offers; tests pass a release's list to
    /// play the app as that release has it.
    init(sink: any ChordEventSink,
         features: Features = .everything,
         chordListener: (any ChordEventSink)? = nil,
         layerSink: (() -> any ChordEventSink)? = nil,
         layerLead: Double = 0,
         sequencer: SequencerState? = nil,
         keyboard: KeyboardState? = nil,
         gamepad: GamepadState? = nil,
         piano: PianoState? = nil,
         scoreLibrary: ScoreLibrary? = nil,
         practiceSinks: [any NoteSink] = [],
         steelSinks: [any NoteSink] = [],
         liveSound: (any SoundControl & EffectsControl)? = nil,
         output: AudioOutput? = nil,
         micGate: any PermissionGate = NoopPermissionGate(),
         effectsListener: (any EffectsControl)? = nil,
         tempoListener: (any TempoControl)? = nil,
         clock: (any ClockTickable)? = nil,
         logger: (any Logger)? = nil) {
        let clock = clock ?? MasterClock()
        self.features     = features
        let arpeggiator = Arpeggiator(downstream: sink, clock: clock)
        self.sink         = chordListener.map { CompositeSink([arpeggiator, $0]) } ?? arpeggiator
        self.chordListener = chordListener
        self.layerSink    = layerSink ?? { sink }
        self.layerLead    = layerLead
        self.liveSound    = liveSound
        self.output       = output
        self.clock        = clock
        self.logger       = logger
        self.effects      = EffectsState(arpeggiator: arpeggiator, audio: liveSound,
                                         effectsListener: effectsListener, logger: logger)
        self.keyboard     = keyboard ?? KeyboardState(logger: logger)
        self.gamepad      = gamepad ?? GamepadState(logger: logger)
        self.piano        = piano ?? PianoState(logger: logger)
        self.practice     = ScorePracticeState(piano: self.piano, library: scoreLibrary,
                                               makePlayer: { ScorePlayer(sinks: practiceSinks, clock: clock) },
                                               logger: logger)
        self.sequencerState = sequencer ?? SequencerState(logger: logger)
        self.quickLoopState = QuickLoopState(logger: logger)
        self.micAccess = MicAccess(gate: micGate)
        self.micSample = MicSampleState(recorder: output?.sampleRecorder, access: micAccess)
        self.steel = SteelState(sinks: steelSinks, clock: clock, logger: logger)
        self.tempoListener = tempoListener
        self.clock.bpm = bpm
        tempoListener?.setTempo(bpm)
        self.timelinePlayer = TimelinePlayer(live: liveSettings, clock: clock) { [weak self] layer in
            let sink = self?.layerSink() ?? CompositeSink([])
            return LayerVoice(sink: sink, sound: sink as? any SoundControl, clock: clock) { chord in
                self?.layerSounded(layer, chord)
            }
        }
        self.effects.onSetChange = { [weak self] in
            guard let self else { return }
            timelinePlayer?.live = liveSettings
            hearTheMicIfWanted()
        }
        self.effects.onPlayedChange = { [weak self] in self?.quickLoopState.effectsChanged() }
        self.quickLoopState.host = self
        self.keyboard.host = self
        self.gamepad.host = self
        self.steel.host = self
        // A sample just recorded is what the keys play next.
        self.micSample.onRecorded = { [weak self] in self?.setSynthPreset(.micSample) }
        attach(sequencerState)
        startWithin(features)
        self.clock.onTick { [weak self] in
            guard let self else { return }
            self.mode.onClockTick(state: self)
        }
    }

    /// Moves each choice the app starts with that `features` leaves out
    /// to the first it offers.
    private func startWithin(_ features: Features) {
        if !features.chordLayouts.contains(chordGridLayout), let first = features.chordLayouts.first {
            chordGridLayout = first
        }
        if !features.centerSurfaces.contains(centerSurface), let first = features.centerSurfaces.first {
            centerSurface = first
        }
        if !features.playSurfaces.contains(playSurface), let first = features.playSurfaces.first {
            playSurface = first
        }
        if !features.sounds.contains(synthPreset), let first = features.sounds.first {
            setSynthPreset(first)
        }
    }

    // MARK: – Mode / preset switching

    /// Replaces the active mode. The app has Play mode alone; this is for
    /// callers that supply a configured instance (tests).
    func setMode(_ newMode: any PerformanceMode) {
        logger?.log(.mode_changed(from: mode.name, to: newMode.name))
        heldKeys = []
        mode.deactivate(state: self)
        followSlide()
        clock.stop()
        mode = newMode
        if newMode.requiresClock { clock.start() }
        newMode.activate(state: self)
    }

    func setBPM(_ value: Double) {
        bpm = value.clamped(to: MusicalTime.tempoRange)
        clock.bpm = bpm
        tempoListener?.setTempo(bpm)
    }

    /// Whether anything that can be played now sends notes to the vocoder:
    /// the keys' effects as set.
    private var hearsTheMic: Bool { effects.hearsTheMic }

    /// Opens the mic to the vocoder while something wants it, asking for
    /// the mic first if need be; a refusal switches the keys' vocoder back
    /// off, since it would have nothing to hear.
    private func hearTheMicIfWanted() {
        guard let output else { return }
        guard hearsTheMic else {
            output.isVocoding = false
            return
        }
        guard !output.isVocoding else { return }
        micAccess.ask(then: { [weak self] in
            guard let self, hearsTheMic else { return }
            output.isVocoding = true
        }, refused: { [weak self] in
            self?.effects.vocoder.isOn = false
        })
    }

    /// Switches the synth sound. It is heard on the next chord played.
    func setSynthPreset(_ preset: SynthPreset) {
        synthPreset = preset
        liveSound?.sound.preset = preset
        timelinePlayer?.live = liveSettings
        logger?.log(.sound_changed(preset: preset.rawValue))
    }

    // MARK: – Chord button (delegates to mode)

    // The pointer contract lives here, so every mode gets it (see
    // PerformanceMode): presses stack, the most recent one is active, and
    // lifting it hands the chord back to the press beneath it.

    func press(_ key: ChordKey) {
        guard playsChordKeys, !isSilent(key) else { return }
        heldKeys.append(key)
        followSlide()
        mode.onButtonDown(key: key, state: self)
    }

    func release(_ key: ChordKey) {
        release([key])
    }

    /// Keys lifted together (several fingers at once, or the chord surface
    /// going away). They leave as one step, so the chord is handed back only
    /// to a key that is still down afterwards.
    func release(_ keys: [ChordKey]) {
        guard let active = heldKeys.last else { return }
        var activeLifted = false
        for key in keys {
            guard let index = heldKeys.lastIndex(of: key) else { continue }
            if index == heldKeys.count - 1 { activeLifted = true }
            heldKeys.remove(at: index)
        }
        // The last key up ends its chord before its slide: an effect the
        // finger was holding on (a key zone) must not switch off under a
        // chord that is about to stop, which would sound it once more.
        if activeLifted, heldKeys.isEmpty { mode.onButtonUp(key: active, state: self) }
        followSlide()
        // Two presses of the same key: it is still held, nothing changes.
        if activeLifted, let resumed = heldKeys.last, resumed != active {
            mode.onButtonDown(key: resumed, state: self)
        }
    }

    /// One key change: `old` went up and `new` came down (either may be nil: touch down,
    /// lift). The new key is pressed before the old one is released, so a
    /// finger sliding across chords never leaves a gap: the new chord replaces
    /// the old, and the old release is superseded.
    func movePointer(from old: ChordKey?, to new: ChordKey?) {
        guard old != new else { return }
        if let new { press(new) }
        if let old { release(old) }
    }

    // MARK: – Key slide

    /// The finger on `key` is `height` of the way up it (0 at the bottom,
    /// 1 at the top). Report it before pressing the key, so the chord
    /// starts where the finger landed. Like the chord, the slide that is
    /// heard is the most recent press's, and lifting that press hands it
    /// back to the key held beneath.
    ///
    /// A finger that moves into a key zone with another key, octave or
    /// inversion changes the chord it is holding, as a change of color
    /// does, and so does one that moves to another inversion while the
    /// slide plays that.
    func slide(on key: ChordKey, to height: Float) {
        slides[key] = height
        guard key == heldKeys.last else { return }
        let was = (playedKey, playedOctave, playedInversion)
        followSlide()
        if (playedKey, playedOctave, playedInversion) != was { mode.onColorChange(state: self) }
    }

    /// Makes the active key and its slide the ones that are heard, and
    /// forgets the slides of keys no longer held.
    private func followSlide() {
        slides = slides.filter { heldKeys.contains($0.key) }
        let active = heldKeys.last
        effects.hold(active.flatMap(zonedDegree), at: active.flatMap { slides[$0] })
    }

    /// The degree whose zones `key` is divided by: a degree's key has that
    /// degree's, and so has the octave's key for a note of the key chosen.
    /// A root outside the key has every key's (`EffectsState.zones(of:)`),
    /// and is read against them by its finger's place, which a touch
    /// always has.
    /// Whether `key` plays nothing: an octave's root outside the key the
    /// keys are in, while the key assistance holds to the key. Its finger
    /// keeps the key it had (`KeyTouches.silent`).
    func isSilent(_ key: ChordKey) -> Bool {
        !keyAssistance.sounds(isInKey: key.degree(in: homeKey) != nil)
    }

    func zonedDegree(of key: ChordKey) -> Degree? {
        key.degree(in: self.key)
    }

    // MARK: – Leaving the screen

    /// The app has left the screen (the phone locked, another app in
    /// front): every key, place and voicing held is let go, by touch, key
    /// or button, the take being made is called off, and the loops and the
    /// app's own sound stop, so nothing goes on sounding. The keys come
    /// up before the compass's place, so the chord is not struck again
    /// plain on the way out.
    func enterBackground() {
        keyboard.releaseAll()
        gamepad.releaseAll()
        release(heldKeys)
        letGoOfHeldColor()
        releaseVoicing()
        steel.liftAll()
        quickLoopState.stop()
        practice.stop()
        output?.isInBackground = true
        logger?.log(.app_left_screen)
    }

    /// The app is on the screen again: its sound starts again, and the
    /// loops wait to be started.
    func enterForeground() {
        output?.isInBackground = false
        logger?.log(.app_returned)
    }

    // MARK: – Chord colors (delegate to mode)

    /// A finger came down on the compass's `place`. Played, it is a step
    /// from the plain chord until it lifts (`compassLifted`), the latest
    /// place if several are down; kept, it is one more step of the walk.
    func compassPressed(_ place: CompassPlace) {
        guard playsChordKeys, placesSound([place]) else { return }
        tableTones = nil
        if keepsCompassColor {
            compassWalk.append(place)
        } else {
            guard heldPath != [place] else { return }
            heldPath = [place]
        }
        compassColorChanged()
    }

    /// A finger lifted from the compass's `place`: if it was the place
    /// playing, the chord is plain again. A walk kept is not changed.
    func compassLifted(_ place: CompassPlace) {
        guard !keepsCompassColor, heldPath == [place] else { return }
        heldPath = []
        compassColorChanged()
    }

    /// A finger is on the tree's node at the end of `path` (`ColorTree`):
    /// its places play on top of the walk kept, every step of the path at
    /// once, whether the compass keeps or not.
    func treeHeld(_ path: [CompassPlace]) {
        guard playsChordKeys, path != heldPath || tableTones != nil, placesSound(path) else { return }
        tableTones = nil
        heldPath = path
        compassColorChanged()
    }

    /// The finger on the tree lifted: kept, the walk takes up the path it
    /// was on, so its node is where the tree is drawn from next; played,
    /// the chord is plain again.
    func treeLifted() {
        guard !heldPath.isEmpty else { return }
        if keepsCompassColor {
            compassWalk += heldPath
            heldPath = []
        } else {
            heldPath = []
            compassColorChanged()
        }
    }

    /// A finger is on the color table's `quality`: it plays on whatever
    /// chord is held, until the finger lifts or, kept, until another is
    /// chosen or the table is cleared.
    func tablePressed(_ quality: ChordTones) {
        guard playsChordKeys, quality != tableTones, qualitySounds(quality) else { return }
        heldPath = []
        compassWalk = []
        tableTones = quality
        tableColorChanged()
    }

    /// A finger lifted from the color table's `quality`: played, the chord
    /// is plain again; kept, it stays.
    func tableLifted(_ quality: ChordTones) {
        guard !keepsCompassColor, tableTones == quality else { return }
        tableTones = nil
        tableColorChanged()
    }

    /// Whatever a finger holds on a color surface is let go, and nothing
    /// is kept of it.
    private func letGoOfHeldColor() {
        if !keepsCompassColor, tableTones != nil {
            tableTones = nil
            tableColorChanged()
        }
        guard !heldPath.isEmpty else { return }
        heldPath = []
        compassColorChanged()
    }

    /// The walk kept, less its last step: the chord it led to before.
    func compassStepBack() {
        guard keepsCompassColor, !compassWalk.isEmpty else { return }
        compassWalk.removeLast()
        compassColorChanged()
    }

    /// The compass's middle: back to the plain chord.
    func compassCleared() {
        guard !heldPath.isEmpty || !compassWalk.isEmpty || tableTones != nil else { return }
        let hadTable = tableTones != nil
        heldPath = []
        compassWalk = []
        tableTones = nil
        if hadTable { tableColorChanged() } else { compassColorChanged() }
    }

    /// The chord the compass's places step from for `degree`: the plain
    /// chord while it plays, the walk so far while it keeps.
    func compassOrigin(for degree: Degree) -> ChordTones {
        let base = StepCompass.base(key: playedKey, degree: degree)
        return keepsCompassColor
            ? keyAssistance.walk(compassWalk, from: base, key: playedKey, degree: degree, ranking: compassRanking)
            : base
    }

    /// Whether a finger may take the places of `path` (one, on the
    /// compass) from where the compass is, on the chord held: not, while the
    /// key assistance holds to the key, if a step on it leads out of the
    /// key. With no chord held there is no telling, so any may come down.
    func placesSound(_ path: [CompassPlace]) -> Bool {
        guard let degree = activeDegree else { return true }
        return keyAssistance.sounds(path, from: compassOrigin(for: degree), key: playedKey, degree: degree,
                                    ranking: compassRanking)
    }

    /// Whether a finger may play the color table's `quality` on the chord
    /// held, by the same rule.
    func qualitySounds(_ quality: ChordTones) -> Bool {
        guard let degree = activeDegree else { return true }
        return keyAssistance.sounds(isInKey: KeyAssistance.isInKey(quality, key: playedKey, degree: degree))
    }

    /// Whether `tones` on the chord held are in the key; nil with no chord held.
    func isInKey(_ tones: ChordTones) -> Bool? {
        activeDegree.map { KeyAssistance.isInKey(tones, key: playedKey, degree: $0) }
    }

    private func tableColorChanged() {
        let degree = activeDegree ?? .I
        logger?.log(.table_color_changed(
            quality: tableTones?.name,
            color: chordLabel(key: playedKey, spec: ChordSpec(degree: degree, color: color(for: degree)))))
        mode.onColorChange(state: self)
    }

    private func compassColorChanged() {
        let degree = activeDegree ?? .I
        logger?.log(.compass_color_changed(
            places: compassPlaces.map { "\($0.kind)\($0.rank)" },
            color: chordLabel(key: playedKey, spec: ChordSpec(degree: degree, color: color(for: degree)))))
        mode.onColorChange(state: self)
    }

    // MARK: – Mode-facing API

    func startChord(_ key: ChordKey) {
        let sounding = activeDegree == nil ? nil : currentContext
        let voicing = select(key)
        if let context = currentContext {
            logger?.log(.chord_button_pressed(
                degree: context.spec.degree.rawValue,
                key: "\(context.key.root.name) \(context.key.scale.displayName)",
                color: colorActionLabel(context.spec.color),
                resultingNotes: voicing.notes
            ))
        }
        // A chord voiced another way keeps the notes it has in common with
        // the one sounding: only those that moved are struck.
        let isRevoiced = sounding.map { currentContext?.isRevoiced(from: $0) == true } ?? false
        sound(voicing, isRevoiced ? .tied : .block, source: .button)
    }

    // MARK: – The voicing field

    /// The voicing field's finger is at `voicing`. It is set, if the field
    /// keeps what it is set to; if not it is played, and the voicing as set
    /// is left as it was. Either way the chord being held takes it up.
    func holdVoicing(at voicing: KeyVoicing) {
        if keepsVoicing {
            self.voicing = voicing
        } else {
            bendVoicing(by: self.voicing.bend(to: voicing))
        }
    }

    /// The voicing field's finger has lifted: what it played and did not
    /// set is over, and the chord being held goes back to the voicing as
    /// set.
    func releaseVoicing() {
        bendVoicing(by: .none)
    }

    private func bendVoicing(by bend: VoicingBend) {
        guard bend != voicingBend else { return }
        voicingBend = bend
        logger?.log(.voicing_bent(octaves: bend.octaves, steps: bend.steps))
        mode.onColorChange(state: self)
    }

    func endChord() {
        let notes = currentVoicing?.notes ?? []
        activeDegree = nil
        activeVoicingText = "—"
        sink.stopChord()
        quickLoopState.chordEnded()
        logger?.log(.chord_stopped(notes: notes, source: .button))
    }

    /// The sequencer pattern exactly as playback runs through it, in the
    /// current key, octave and tempo — ready to share as a MIDI file.
    var sequencerMidiExport: SequencerMidiExport {
        let pattern = SequencerPattern(timeline: sequencerState.timeline, live: liveSettings, bpm: bpm)
        return SequencerMidiExport(pattern: pattern) { [weak self] noteCount, byteCount in
            self?.logger?.log(.sequencer_midi_exported(stepCount: pattern.stepCount,
                                                       noteCount: noteCount,
                                                       byteCount: byteCount))
        }
    }

    /// Everything the timeline plays, the loops and the sequence together,
    /// as it sounds in the current key, sound and tempo: ready to share as
    /// an audio file.
    var timelineAudioExport: TimelineAudioExport {
        let timeline = sequencerState.timeline
        return TimelineAudioExport(timeline: timeline, live: liveSettings, bpm: bpm,
                                   sample: output?.sampleRecorder.recording) { [weak self] seconds in
            self?.logger?.log(.timeline_audio_exported(seconds: seconds, layerCount: timeline.layers.count))
        }
    }

    // MARK: – The timeline

    /// What a timeline's notes follow where they have no settings of their own.
    private var liveSettings: LiveSettings {
        LiveSettings(key: key, octave: octave, inversion: inversion, preset: synthPreset, effects: effects.asSet)
    }

    /// Makes `sequencer`'s timeline the one that plays, in place of
    /// whichever was. The app has one sequencer and it is attached from the
    /// start; this is for a caller that brings its own (tests).
    func attach(_ sequencer: SequencerState) {
        guard let timelinePlayer, playingSequencer !== sequencer else { return }
        playingSequencer?.detach(timelinePlayer)
        playingSequencer = sequencer
        sequencer.attach(timelinePlayer)
    }

    /// A layer of the timeline started `chord`, or fell silent (nil). Its
    /// notes are already sounding through the layer's own sink. The layer
    /// on screen in the sequencer is also shown and announced as the chord
    /// being played, while no key is held to say otherwise.
    private func layerSounded(_ layer: Layer.ID, _ chord: TimedChord?) {
        guard layer == playingSequencer?.layerID, heldKeys.isEmpty else { return }
        guard let chord else {
            chordListener?.stopChord()
            return
        }
        let context = chord.event.context
        activeDegree = context.spec.degree
        currentContext = context
        currentVoicing = chord.event.voicing
        activeVoicingText = chordLabel(key: context.key, spec: context.spec)
        chordListener?.playChord(chord.event)
        logger?.log(.chord_played(notes: chord.event.voicing.notes, source: .sequencer))
    }

    // MARK: – Private

    /// Makes the chord `key` plays the active one: voices it and updates
    /// the display. The chord is the key's in the key the keys are in now,
    /// in the color on the surface, whichever key's press is the active
    /// one. The OLED text is `chordLabel` of the same spec, which reads the
    /// shape that produces these notes, so the label can never disagree
    /// with what sounds.
    @discardableResult
    private func select(_ key: ChordKey) -> Voicing {
        let chord = key.chord(in: homeKey)
        let spec = ChordSpec(degree: chord.degree, color: color(for: chord.degree, in: chord.key))
        let octave = builtOctave + key.octaveShift(in: homeKey)
        let context = performanceContext(key: chord.key, octave: octave, spec: spec, inversion: playedInversion)
        let voicing = context.voicing(after: currentVoicing)
        activeDegree = spec.degree
        currentContext = context
        currentVoicing = voicing
        activeVoicingText = chordLabel(key: chord.key, spec: spec)
        return voicing
    }

    /// Sends `voicing` to every sink as part of the active chord. `pitch`
    /// says what of the chord it is, for a loop being recorded.
    private func sound(_ voicing: Voicing, _ articulation: Articulation, pitch: NotePitch = .chord,
                       source: ChordSource) {
        guard let currentContext else { return }
        let event = ChordEvent(voicing: voicing, articulation: articulation, context: currentContext)
        sink.playChord(event)
        // A loop keeps the chord in the key, octave and inversion it was built in.
        let playing = NotePlaying(key: currentContext.key, octave: currentContext.octave,
                                  inversion: currentContext.inversion,
                                  preset: synthPreset, effects: effects.asPlayed)
        quickLoopState.chordStarted(event, pitch: pitch, playing: playing)
        logger?.log(.chord_played(notes: voicing.notes, source: source))
    }
}

extension PerformanceState: LoopHost {
    var loopSequencer: SequencerState? { playingSequencer }

    var loopClock: any ClockTickable { clock }

    var playedNow: NotePlaying {
        NotePlaying(key: playedKey, octave: playedOctave, inversion: playedInversion, preset: synthPreset,
                    effects: effects.asPlayed)
    }
}

extension PerformanceState: KeyboardHost {
    /// Whether score practice has the screen: the piano is expanded over
    /// the play screen, so the keys and the compass play nothing and the
    /// play/stop key plays the score, not the loops.
    var isPractising: Bool { piano.isOn && piano.isExpanded }
    /// Whether the chord keys and the compass play: the play screen has
    /// them, and score practice is not over it. The keyboard's and a
    /// controller's presses are theirs, so they play nothing either while
    /// the lap steel has the screen.
    var playsChordKeys: Bool { !isPractising && playSurface == .chordKeys }

    func tap(_ button: KeyboardButton) {
        if isPractising {
            switch button {
            case .playStop:    practice.playOrStop()
            case .loop, .midi: break
            }
            return
        }
        switch button {
        case .loop:     if features.loops { quickLoopState.hotkeyTapped() }
        case .midi:     isExternalSynth.toggle()
        case .playStop: if features.loops { quickLoopState.toggleRunning() }
        }
    }
}

extension PerformanceState: SteelHost {
    var steelSound: NoteSound { NoteSound(preset: synthPreset, effects: effects.asSet) }
}
