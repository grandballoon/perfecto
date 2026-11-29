import SwiftUI

/// The menu's Setup page: what the play screen is played by, how the chord
/// keys are laid out (and, for the
/// edge layout, for which hand), whether the play screen has the key
/// strip, whether a finger's place on a chord key plays its brightness,
/// how the compass orders and names its places, how the colors out of the
/// key are told apart, and whether the piano is shown under them.
struct SetupPanel: View {
    @Environment(PerformanceState.self) private var state

    var body: some View {
        @Bindable var state = state
        VStack(alignment: .leading, spacing: 24) {
            if state.features.playSurfaces.count > 1 { playSurfaceSection }

            if state.playSurface == .chordKeys { chordLayoutSection }

            keyStripSection

            if state.features.keySlide { keySlideSection }

            if state.features.compassOrder {
                choiceSection("COMPASS ORDER",
                              detail: "Which two of each kind of step the compass offers, near and far: up adds a tone, right raises one, left lowers one, down takes one away. Theory: in the key first, then the chord's own next tone (its 7th, then its 9th). Common: the chords played most first (7, maj7, min7, sus4, add9, 6), in the key or not.") {
                    Picker("Order", selection: $state.compassRanking) {
                        ForEach(ColorStepRanking.allCases, id: \.self) { ranking in
                            Text(ranking.displayName).tag(ranking)
                        }
                    }
                }
            }
            compassNamesSection

            choiceSection("KEY ASSIST",
                          detail: "How the colors that take the chord held out of the key are told apart, on the compass, the table and the tree, and how the octave's notes outside the key are. Normal: they are drawn as the others. Color code: those in the key are blue and those out of it pink, outlined in dashes. Assist: those out of the key are greyed out and play nothing, so a finger can press one or slide over it and the chord stays as it was; only colors in the key are heard.") {
                Picker("Key assist", selection: $state.keyAssistance) {
                    ForEach(KeyAssistance.allCases, id: \.self) { assistance in
                        Text(assistance.displayName).tag(assistance)
                    }
                }
            }

            if state.features.piano { pianoSection }

            // Where there is a keyboard to play: the Mac.
            if state.features.keyboard && ProcessInfo.processInfo.isMacCatalystApp {
                KeyboardMapEditor(keyboard: state.keyboard)
            }
            // While there is a controller to play.
            if state.features.gamepad, let controller = state.gamepad.controller {
                KeyboardMapEditor(gamepad: state.gamepad, named: controller)
            }
        }
    }

    // MARK: – Play surface

    private var playSurfaceSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SidePanelSectionLabel("PLAY")
            VStack(spacing: 8) {
                ForEach(state.features.playSurfaces, id: \.self) { surface in
                    choiceRow(surface.displayName, detail: surface.detail,
                              isSelected: state.playSurface == surface) {
                        state.playSurface = surface
                    }
                }
            }
            if state.playSurface == .steel { steelOptions }
        }
    }

    /// The lap steel's own settings: whether its frets are named, and
    /// which way across its strings are.
    private var steelOptions: some View {
        @Bindable var steel = state.steel
        return VStack(alignment: .leading, spacing: 10) {
            Toggle(isOn: $steel.showsNotes) {
                Text("Name the notes")
                    .font(.system(size: 15, design: .monospaced))
                    .foregroundStyle(.white)
            }
            .tint(.orange)
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color(white: 0.10)))
            Text("Every fret of every string named with its note, on the wire where it is played. The key chosen on the Key page marks them: its tonic orange, its other notes white, and the notes outside it dim, so its shapes can be seen across the strings in any tuning.")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Color(white: 0.3))
                .fixedSize(horizontal: false, vertical: true)
            Toggle(isOn: $steel.flipsStrings) {
                Text("Flip the strings")
                    .font(.system(size: 15, design: .monospaced))
                    .foregroundStyle(.white)
            }
            .tint(.orange)
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color(white: 0.10)))
            Text("Off, the highest string is at the top, as tab writes it. On, it is at the bottom, nearest you, as a guitar or a steel looks while you play it. Upright, the neck is turned a quarter, so the highest string is at the right, or with this on at the left.")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Color(white: 0.3))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: – Chord layout

    private var chordLayoutSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SidePanelSectionLabel("CHORD LAYOUT")
            VStack(spacing: 8) {
                ForEach(state.features.chordLayouts, id: \.self) { layout in
                    chordLayoutRow(layout)
                }
            }
            if state.chordGridLayout == .edge { edgeOptions }
        }
    }

    /// The edge layout's own settings: the hand it is laid out for, and
    /// what it has in the middle once there is a choice.
    private var edgeOptions: some View {
        @Bindable var state = state
        let leftHanded = Binding(get: { state.handedness == .left },
                                 set: { state.handedness = $0 ? .left : .right })
        return VStack(alignment: .leading, spacing: 10) {
            Toggle(isOn: leftHanded) {
                Text("Left-handed")
                    .font(.system(size: 15, design: .monospaced))
                    .foregroundStyle(.white)
            }
            .tint(.orange)
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color(white: 0.10)))
            Text("Mirrors the edge layout: the root in the bottom right corner and the chords going round from it the other way, so the right hand chooses the chords and the left colors them in the middle.")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Color(white: 0.3))
                .fixedSize(horizontal: false, vertical: true)
            if state.features.centerSurfaces.count > 1 {
                Picker("Middle", selection: $state.centerSurface) {
                    ForEach(state.features.centerSurfaces, id: \.self) { surface in
                        Text(surface.displayName).tag(surface)
                    }
                }
                .pickerStyle(.segmented)
                Text("What colors the chord in the middle. Compass: the step compass, larger, its switches in its corners. Table: chord qualities in rows that never move, each played on whatever chord is held. Tree: the compass's steps as branches from the chord held, a finger on a branch fanning out a step further. The pin keeps what is chosen on each of them.")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Color(white: 0.3))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func chordLayoutRow(_ layout: ChordGridLayout) -> some View {
        choiceRow(layout.displayName, detail: layout.detail, isSelected: state.chordGridLayout == layout) {
            state.chordGridLayout = layout
        }
    }

    /// One of a list of choices, its name over what it does, filled while
    /// it is the one chosen.
    private func choiceRow(_ name: String, detail: String, isSelected selected: Bool,
                           choose: @escaping () -> Void) -> some View {
        Button(action: choose) {
            VStack(alignment: .leading, spacing: 3) {
                Text(name)
                    .font(.system(size: 14, weight: .semibold, design: .monospaced))
                    .foregroundStyle(selected ? .black : .white)
                Text(detail)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(selected ? Color.black.opacity(0.65) : Color(white: 0.45))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(selected ? Color.orange : Color(white: 0.15))
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: – Key strip

    private var keyStripSection: some View {
        @Bindable var state = state
        return VStack(alignment: .leading, spacing: 10) {
            SidePanelSectionLabel("KEY STRIP")
            Toggle(isOn: $state.showsKeyStrip) {
                Text("Show the key strip")
                    .font(.system(size: 15, design: .monospaced))
                    .foregroundStyle(.white)
            }
            .tint(.orange)
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color(white: 0.10)))
            Text("The key, the octave and the inversion on the play screen, so they can be changed while playing. A swipe to the right along the key is a semitone up, to the left a semitone down. The octave and the inversion are one field: while a finger is on it, moving along takes a chord's lowest note up an octave, or its highest note down one (a 9th, 11th or 13th stays on top), and moving up or down takes the whole chord up or down an octave. A chord that is being held follows the finger. With the pin beside it off, the field is played and not set: the chords go back to where they were when the finger lifts. The scale is on the Key page.")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Color(white: 0.3))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: – Compass names

    private var compassNamesSection: some View {
        @Bindable var state = state
        return VStack(alignment: .leading, spacing: 10) {
            SidePanelSectionLabel("COMPASS NAMES")
            Toggle(isOn: $state.compassShowsChords) {
                Text("Name the compass's chords")
                    .font(.system(size: 15, design: .monospaced))
                    .foregroundStyle(.white)
            }
            .tint(.orange)
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color(white: 0.10)))
            Text("While a chord is held, each place on the compass is named by the chord it would play (G 7, G sus4). Off, the places keep their own names (plain, + tone, raise, lower, − tone) whatever chord is held, so the compass is played by where a place is and heard, not read. What sounds is the same either way.")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Color(white: 0.3))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: – Key slide

    private var keySlideSection: some View {
        @Bindable var effects = state.effects
        return VStack(alignment: .leading, spacing: 10) {
            SidePanelSectionLabel("KEY SLIDE")
            Toggle(isOn: $effects.slidePlaysBrightness) {
                Text("Slide plays brightness")
                    .font(.system(size: 15, design: .monospaced))
                    .foregroundStyle(.white)
            }
            .tint(.orange)
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color(white: 0.10)))
            Text("Where a finger is on a chord key plays how bright its chord is: dark at the bottom of the key, and the whole sound at the top. Sliding while the chord is held sweeps it, and a loop keeps what was played.")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Color(white: 0.3))
                .fixedSize(horizontal: false, vertical: true)
            Toggle(isOn: $effects.slidePlaysInversion) {
                Text("Slide plays inversion")
                    .font(.system(size: 15, design: .monospaced))
                    .foregroundStyle(.white)
            }
            .tint(.orange)
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color(white: 0.10)))
            Text("Where a finger is on a chord key plays how its chord is voiced: as the key strip's inversion has it in the middle of the key, with the lowest note taken up an octave for each step above that, and the highest note down an octave for each step below. Sliding while the chord is held rolls it, striking only the note that moves.")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Color(white: 0.3))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: – Piano

    private var pianoSection: some View {
        @Bindable var piano = state.piano
        return VStack(alignment: .leading, spacing: 10) {
            SidePanelSectionLabel("PIANO")
            VStack(alignment: .leading, spacing: 14) {
                Toggle(isOn: $piano.isOn) {
                    Text("Show the piano")
                        .font(.system(size: 15, design: .monospaced))
                        .foregroundStyle(.white)
                }
                .tint(.orange)
                if piano.isOn {
                    ForEach(PianoSource.allCases, id: \.self) { source in
                        Toggle(isOn: Binding(get: { piano.lit.contains(source) },
                                             set: { piano.light(source, $0) })) {
                            HStack(spacing: 8) {
                                RoundedRectangle(cornerRadius: 3)
                                    .fill(source.color)
                                    .frame(width: 12, height: 12)
                                Text(source.displayName)
                                    .font(.system(size: 12, design: .monospaced))
                                    .foregroundStyle(Color(white: 0.6))
                            }
                        }
                        .tint(.orange)
                    }
                }
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 10).fill(Color(white: 0.10)))
            Text("A piano's 88 keys along the bottom of the screen, lit with the notes being sounded: each part of the app in its own color, and a key several are sounding in all of theirs. It is only looked at: pinch it to see fewer keys or more, drag it along, and double-tap it or use its corner button to give it the whole screen, where a score and a recording of it can be practised run by run.")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Color(white: 0.3))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: – Choices

    private func choiceSection<Choice: View>(_ title: String,
                                             detail: String,
                                             @ViewBuilder picker: () -> Choice) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SidePanelSectionLabel(title)
            picker()
                .pickerStyle(.segmented)
            Text(detail)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Color(white: 0.3))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
