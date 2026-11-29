import Foundation

enum MidiNoteKind: String, Codable {
    case noteOn, noteOff
}

enum SinkKind: String, Codable {
    case audio, midi, composite
}

enum ChordSource: String, Codable {
    case button, sequencer, looper
}

enum EffectKind: String, Codable, CaseIterable {
    case arpeggiator, chorus, reverb, delay, vocoder
}

enum ChordLinkFrameKind: String, Codable {
    case chord, release
}

enum PrePromptChoice: String, Codable {
    case `continue`, notNow
}

enum LogEvent {
    // Audio session
    case audio_session_activated(category: String, mode: String, sampleRate: Double)
    case audio_session_failed(status: Int32)
    case audio_route_changed(to: String, reason: String)
    case audio_session_interrupted(reason: String)
    case audio_session_resumed(reason: String)
    case audio_engine_started
    case audio_engine_stopped
    case audio_engine_failed(message: String)
    /// The app left the screen, and everything it was playing stopped.
    case app_left_screen
    case app_returned

    // MIDI
    case midi_source_created(name: String, status: Int32)
    case midi_note_sent(note: Int, velocity: Int, channel: Int, kind: MidiNoteKind)
    case midi_send_failed(status: Int32, attemptedNote: Int?)
    case midi_network_session_enabled(name: String)

    // ChordLink (semantic SysEx plane; see chordlink.md)
    case chordlink_frame_sent(kind: ChordLinkFrameKind, byteCount: Int)

    // Sinks
    case sink_attached(kind: SinkKind)
    case sink_detached(kind: SinkKind)
    case sink_error(kind: SinkKind, message: String)

    // Performance
    case mode_changed(from: String, to: String)
    case mode_clock_required(mode: String, clockRunning: Bool)
    /// The key was changed, from the Key page or the key strip: "D Dorian".
    case key_changed(key: String)
    /// The keys' octave was changed, from the Key page or the key strip.
    case octave_changed(octave: Int)
    /// The keys' inversion was changed, from the key strip: steps up from
    /// root position, below 0 down.
    case inversion_changed(steps: Int)
    /// Whether the voicing field keeps what it is set to was switched.
    case voicing_keep_switched(isOn: Bool)
    /// The voicing field's finger holds the chords this far from the
    /// voicing as set (octaves up, steps rolled); 0 and 0 once it lifts.
    case voicing_bent(octaves: Int, steps: Int)
    /// The step compass's color changed: the places it is made by (e.g.
    /// "add1", "raise2") and the chord it gives the active degree, "G 7".
    case compass_color_changed(places: [String], color: String)
    /// Whether the step compass keeps what it is set to was switched.
    case compass_keep_switched(isOn: Bool)
    /// The order of the step compass's choices was switched.
    case compass_ranking_switched(ranking: String)
    /// The color table's quality playing changed (e.g. "maj7"; nil once
    /// none is), and the chord it gives the active degree, "G maj7".
    case table_color_changed(quality: String?, color: String)
    /// What the edge layout has in its middle was switched (e.g. "Tree").
    case center_surface_switched(surface: String)
    /// How the play screen helps keep to the key was switched (`KeyAssistance`).
    case key_assistance_switched(assistance: String)
    /// The hand the edge layout is laid out for was switched.
    case handedness_switched(hand: String)
    /// What the play screen is played by was switched (e.g. "Lap steel").
    case play_surface_switched(surface: String)
    /// The lap steel was tuned (e.g. "Open G").
    case steel_tuned(tuning: String)
    /// The steel's strings were drawn the other way across its neck.
    case steel_strings_flipped(isOn: Bool)
    /// The steel's frets were named with their notes, or no longer.
    case steel_notes_shown(isOn: Bool)
    /// A string of the lap steel was struck, the highest being 0.
    case steel_string_struck(string: Int, note: Int)
    case chord_button_pressed(degree: Int, key: String, color: String, resultingNotes: [Int])
    case chord_played(notes: [Int], source: ChordSource)
    case chord_stopped(notes: [Int], source: ChordSource)

    // Sequencer
    case sequencer_bars_changed(barCount: Int)
    /// `signature` as written on a score: "6/8".
    case sequencer_signature_changed(signature: String)
    /// `stepCount` 0 means the whole pattern loops.
    case sequencer_loop_changed(stepCount: Int)

    // Sound
    case sound_changed(preset: String)
    case effect_switched(effect: EffectKind, isOn: Bool)
    case key_zones_switched(isOn: Bool)
    /// The zones one chord key has of its own were switched.
    case key_own_zones_switched(degree: Int, isOn: Bool)
    /// Whether the slide plays the notes' brightness was switched.
    case slide_brightness_switched(isOn: Bool)
    /// Whether the slide plays the chord's inversion was switched.
    case slide_inversion_switched(isOn: Bool)

    // Piano
    case piano_switched(isOn: Bool)
    /// The piano was given the whole screen, or put back along its bottom.
    case piano_expanded(isExpanded: Bool)

    // Score practice
    /// A score was read, newly imported or opened again.
    case practice_piece_opened(title: String, notes: Int)
    /// The piece open was taken off the piano, kept among the pieces.
    case practice_piece_closed
    /// A score could not be taken in or read.
    case practice_import_failed(reason: String)
    /// A run was added: of `hands` ("right", "left" or "both"), `steps`
    /// long, and made within another run as its sub-run or not.
    case practice_run_added(hands: String, steps: Int, isSubRun: Bool)
    /// A run was edited and saved, now `steps` long.
    case practice_run_edited(steps: Int)
    case practice_run_removed
    /// A change to the runs was undone, or redone.
    case practice_runs_undone(isRedo: Bool)
    case practice_playback_started(segments: Int, repeats: Bool)
    case practice_playback_stopped
    /// A run given a name, or its name taken away.
    case practice_run_named(isNamed: Bool)
    /// Tapping the runs watched on the keys was begun, or ended.
    case practice_tapping_switched(isOn: Bool)
    /// Whether the next notes to tap are marked on the keys was switched.
    case practice_tap_hint_switched(isOn: Bool)
    /// A key tapped while tapping a run, right or wrong.
    case practice_tapped(pitch: Int, isRight: Bool)
    /// A pass of tapping was finished: `steps` long, with `mistakes` wrong taps.
    case practice_tap_pass_finished(steps: Int, mistakes: Int)
    /// The playhead was stepped a note on, or back, and the note heard.
    case practice_stepped(isForward: Bool)
    /// A moment of the score was flagged, in the view of `hands`, with a
    /// note or without.
    case practice_flag_added(hands: String, hasNote: Bool)
    /// A flag's note was written, changed or taken away.
    case practice_flag_noted(hasNote: Bool)
    case practice_flag_removed

    // Computer keyboard
    /// `key` nil: the action was left with no key.
    case keyboard_key_chosen(action: String, key: String?)
    case keyboard_map_reset

    // Game controller
    /// `name` nil: the controller went, and there is none now.
    case gamepad_connected(name: String?)

    // Mic sample
    case sample_record_started
    /// `seconds` 0: nothing audible was recorded.
    case sample_recorded(seconds: Double)

    // Looper
    /// A length was chosen, and the count-in to a take of it began.
    case loop_count_in_started(track: Int, bars: Int)
    case loop_record_started(track: Int)
    /// `setsLength`: the take that defined the loop's length; later takes are layered onto it.
    case loop_recorded(track: Int, seconds: Double, setsLength: Bool)
    case loop_take_discarded(track: Int, reason: String)
    case loop_cleared(track: Int)
    /// A loop's own effects were changed in the Effects panel.
    case loop_effects_edited(track: Int)

    // Export
    case sequencer_midi_exported(stepCount: Int, noteCount: Int, byteCount: Int)
    case timeline_audio_exported(seconds: Double, layerCount: Int)

    // Permissions
    case permission_state_observed(permission: String, state: String)
    case permission_pre_prompt_shown(permission: String, feature: String)
    case permission_pre_prompt_response(permission: String, choice: PrePromptChoice)
    case permission_system_prompt_requested(permission: String)
    case permission_system_prompt_response(permission: String, granted: Bool)
    case permission_settings_redirect_shown(permission: String)
    case permission_settings_redirect_taken(permission: String)

    // Diagnostics
    case theory_unexpected_voicing(degree: Int, key: String, notes: [Int])
}

extension LogEvent: Encodable {
    // Dynamic string keys so every case encodes its fields flat alongside "type".
    private struct Key: CodingKey {
        var stringValue: String
        var intValue: Int? { nil }
        init(_ s: String) { stringValue = s }
        init?(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { nil }
    }

    func encode(to encoder: any Encoder) throws {
        var c = encoder.container(keyedBy: Key.self)
        switch self {
        case let .audio_session_activated(category, mode, sampleRate):
            try c.encode("audio_session_activated", forKey: Key("type"))
            try c.encode(category,    forKey: Key("category"))
            try c.encode(mode,        forKey: Key("mode"))
            try c.encode(sampleRate,  forKey: Key("sampleRate"))
        case let .audio_session_failed(status):
            try c.encode("audio_session_failed", forKey: Key("type"))
            try c.encode(status, forKey: Key("status"))
        case let .audio_route_changed(to, reason):
            try c.encode("audio_route_changed", forKey: Key("type"))
            try c.encode(to,     forKey: Key("to"))
            try c.encode(reason, forKey: Key("reason"))
        case let .audio_session_interrupted(reason):
            try c.encode("audio_session_interrupted", forKey: Key("type"))
            try c.encode(reason, forKey: Key("reason"))
        case let .audio_session_resumed(reason):
            try c.encode("audio_session_resumed", forKey: Key("type"))
            try c.encode(reason, forKey: Key("reason"))
        case .audio_engine_started:
            try c.encode("audio_engine_started", forKey: Key("type"))
        case .audio_engine_stopped:
            try c.encode("audio_engine_stopped", forKey: Key("type"))
        case .app_left_screen:
            try c.encode("app_left_screen", forKey: Key("type"))
        case .app_returned:
            try c.encode("app_returned", forKey: Key("type"))
        case let .audio_engine_failed(message):
            try c.encode("audio_engine_failed", forKey: Key("type"))
            try c.encode(message, forKey: Key("message"))
        case let .midi_source_created(name, status):
            try c.encode("midi_source_created", forKey: Key("type"))
            try c.encode(name,   forKey: Key("name"))
            try c.encode(status, forKey: Key("status"))
        case let .midi_note_sent(note, velocity, channel, kind):
            try c.encode("midi_note_sent", forKey: Key("type"))
            try c.encode(note,     forKey: Key("note"))
            try c.encode(velocity, forKey: Key("velocity"))
            try c.encode(channel,  forKey: Key("channel"))
            try c.encode(kind,     forKey: Key("kind"))
        case let .midi_send_failed(status, attemptedNote):
            try c.encode("midi_send_failed", forKey: Key("type"))
            try c.encode(status,        forKey: Key("status"))
            try c.encodeIfPresent(attemptedNote, forKey: Key("attemptedNote"))
        case let .midi_network_session_enabled(name):
            try c.encode("midi_network_session_enabled", forKey: Key("type"))
            try c.encode(name, forKey: Key("name"))
        case let .chordlink_frame_sent(kind, byteCount):
            try c.encode("chordlink_frame_sent", forKey: Key("type"))
            try c.encode(kind,      forKey: Key("kind"))
            try c.encode(byteCount, forKey: Key("byteCount"))
        case let .sink_attached(kind):
            try c.encode("sink_attached", forKey: Key("type"))
            try c.encode(kind, forKey: Key("kind"))
        case let .sink_detached(kind):
            try c.encode("sink_detached", forKey: Key("type"))
            try c.encode(kind, forKey: Key("kind"))
        case let .sink_error(kind, message):
            try c.encode("sink_error", forKey: Key("type"))
            try c.encode(kind,    forKey: Key("kind"))
            try c.encode(message, forKey: Key("message"))
        case let .mode_changed(from, to):
            try c.encode("mode_changed", forKey: Key("type"))
            try c.encode(from, forKey: Key("from"))
            try c.encode(to,   forKey: Key("to"))
        case let .mode_clock_required(mode, clockRunning):
            try c.encode("mode_clock_required", forKey: Key("type"))
            try c.encode(mode,         forKey: Key("mode"))
            try c.encode(clockRunning, forKey: Key("clockRunning"))
        case let .chord_button_pressed(degree, key, color, resultingNotes):
            try c.encode("chord_button_pressed", forKey: Key("type"))
            try c.encode(degree,        forKey: Key("degree"))
            try c.encode(key,           forKey: Key("key"))
            try c.encode(color,         forKey: Key("color"))
            try c.encode(resultingNotes,forKey: Key("resultingNotes"))
        case let .chord_played(notes, source):
            try c.encode("chord_played", forKey: Key("type"))
            try c.encode(notes,  forKey: Key("notes"))
            try c.encode(source, forKey: Key("source"))
        case let .chord_stopped(notes, source):
            try c.encode("chord_stopped", forKey: Key("type"))
            try c.encode(notes,  forKey: Key("notes"))
            try c.encode(source, forKey: Key("source"))
        case let .sequencer_bars_changed(barCount):
            try c.encode("sequencer_bars_changed", forKey: Key("type"))
            try c.encode(barCount, forKey: Key("barCount"))
        case let .sequencer_signature_changed(signature):
            try c.encode("sequencer_signature_changed", forKey: Key("type"))
            try c.encode(signature, forKey: Key("signature"))
        case let .sequencer_loop_changed(stepCount):
            try c.encode("sequencer_loop_changed", forKey: Key("type"))
            try c.encode(stepCount, forKey: Key("stepCount"))
        case .sample_record_started:
            try c.encode("sample_record_started", forKey: Key("type"))
        case let .sample_recorded(seconds):
            try c.encode("sample_recorded", forKey: Key("type"))
            try c.encode(seconds, forKey: Key("seconds"))
        case let .sound_changed(preset):
            try c.encode("sound_changed", forKey: Key("type"))
            try c.encode(preset, forKey: Key("preset"))
        case let .effect_switched(effect, isOn):
            try c.encode("effect_switched", forKey: Key("type"))
            try c.encode(effect, forKey: Key("effect"))
            try c.encode(isOn,   forKey: Key("isOn"))
        case let .key_zones_switched(isOn):
            try c.encode("key_zones_switched", forKey: Key("type"))
            try c.encode(isOn, forKey: Key("isOn"))
        case let .slide_brightness_switched(isOn):
            try c.encode("slide_brightness_switched", forKey: Key("type"))
            try c.encode(isOn, forKey: Key("isOn"))
        case let .slide_inversion_switched(isOn):
            try c.encode("slide_inversion_switched", forKey: Key("type"))
            try c.encode(isOn, forKey: Key("isOn"))
        case let .inversion_changed(steps):
            try c.encode("inversion_changed", forKey: Key("type"))
            try c.encode(steps, forKey: Key("steps"))
        case let .voicing_keep_switched(isOn):
            try c.encode("voicing_keep_switched", forKey: Key("type"))
            try c.encode(isOn, forKey: Key("isOn"))
        case let .voicing_bent(octaves, steps):
            try c.encode("voicing_bent", forKey: Key("type"))
            try c.encode(octaves, forKey: Key("octaves"))
            try c.encode(steps, forKey: Key("steps"))
        case let .compass_color_changed(places, color):
            try c.encode("compass_color_changed", forKey: Key("type"))
            try c.encode(places, forKey: Key("places"))
            try c.encode(color, forKey: Key("color"))
        case let .compass_keep_switched(isOn):
            try c.encode("compass_keep_switched", forKey: Key("type"))
            try c.encode(isOn, forKey: Key("isOn"))
        case let .compass_ranking_switched(ranking):
            try c.encode("compass_ranking_switched", forKey: Key("type"))
            try c.encode(ranking, forKey: Key("ranking"))
        case let .table_color_changed(quality, color):
            try c.encode("table_color_changed", forKey: Key("type"))
            try c.encode(quality, forKey: Key("quality"))
            try c.encode(color, forKey: Key("color"))
        case let .center_surface_switched(surface):
            try c.encode("center_surface_switched", forKey: Key("type"))
            try c.encode(surface, forKey: Key("surface"))
        case let .key_assistance_switched(assistance):
            try c.encode("key_assistance_switched", forKey: Key("type"))
            try c.encode(assistance, forKey: Key("assistance"))
        case let .handedness_switched(hand):
            try c.encode("handedness_switched", forKey: Key("type"))
            try c.encode(hand, forKey: Key("hand"))
        case let .play_surface_switched(surface):
            try c.encode("play_surface_switched", forKey: Key("type"))
            try c.encode(surface, forKey: Key("surface"))
        case let .steel_tuned(tuning):
            try c.encode("steel_tuned", forKey: Key("type"))
            try c.encode(tuning, forKey: Key("tuning"))
        case let .steel_strings_flipped(isOn):
            try c.encode("steel_strings_flipped", forKey: Key("type"))
            try c.encode(isOn, forKey: Key("isOn"))
        case let .steel_notes_shown(isOn):
            try c.encode("steel_notes_shown", forKey: Key("type"))
            try c.encode(isOn, forKey: Key("isOn"))
        case let .steel_string_struck(string, note):
            try c.encode("steel_string_struck", forKey: Key("type"))
            try c.encode(string, forKey: Key("string"))
            try c.encode(note, forKey: Key("note"))
        case let .key_changed(key):
            try c.encode("key_changed", forKey: Key("type"))
            try c.encode(key, forKey: Key("key"))
        case let .octave_changed(octave):
            try c.encode("octave_changed", forKey: Key("type"))
            try c.encode(octave, forKey: Key("octave"))
        case let .key_own_zones_switched(degree, isOn):
            try c.encode("key_own_zones_switched", forKey: Key("type"))
            try c.encode(degree, forKey: Key("degree"))
            try c.encode(isOn,   forKey: Key("isOn"))
        case let .piano_switched(isOn):
            try c.encode("piano_switched", forKey: Key("type"))
            try c.encode(isOn, forKey: Key("isOn"))
        case let .piano_expanded(isExpanded):
            try c.encode("piano_expanded", forKey: Key("type"))
            try c.encode(isExpanded, forKey: Key("isExpanded"))
        case let .practice_piece_opened(title, notes):
            try c.encode("practice_piece_opened", forKey: Key("type"))
            try c.encode(title, forKey: Key("title"))
            try c.encode(notes, forKey: Key("notes"))
        case .practice_piece_closed:
            try c.encode("practice_piece_closed", forKey: Key("type"))
        case let .practice_import_failed(reason):
            try c.encode("practice_import_failed", forKey: Key("type"))
            try c.encode(reason, forKey: Key("reason"))
        case let .practice_run_added(hands, steps, isSubRun):
            try c.encode("practice_run_added", forKey: Key("type"))
            try c.encode(hands, forKey: Key("hands"))
            try c.encode(steps, forKey: Key("steps"))
            try c.encode(isSubRun, forKey: Key("isSubRun"))
        case let .practice_run_edited(steps):
            try c.encode("practice_run_edited", forKey: Key("type"))
            try c.encode(steps, forKey: Key("steps"))
        case .practice_run_removed:
            try c.encode("practice_run_removed", forKey: Key("type"))
        case let .practice_runs_undone(isRedo):
            try c.encode("practice_runs_undone", forKey: Key("type"))
            try c.encode(isRedo, forKey: Key("isRedo"))
        case let .practice_playback_started(segments, repeats):
            try c.encode("practice_playback_started", forKey: Key("type"))
            try c.encode(segments, forKey: Key("segments"))
            try c.encode(repeats, forKey: Key("repeats"))
        case .practice_playback_stopped:
            try c.encode("practice_playback_stopped", forKey: Key("type"))
        case let .practice_run_named(isNamed):
            try c.encode("practice_run_named", forKey: Key("type"))
            try c.encode(isNamed, forKey: Key("isNamed"))
        case let .practice_tapping_switched(isOn):
            try c.encode("practice_tapping_switched", forKey: Key("type"))
            try c.encode(isOn, forKey: Key("isOn"))
        case let .practice_tap_hint_switched(isOn):
            try c.encode("practice_tap_hint_switched", forKey: Key("type"))
            try c.encode(isOn, forKey: Key("isOn"))
        case let .practice_tapped(pitch, isRight):
            try c.encode("practice_tapped", forKey: Key("type"))
            try c.encode(pitch, forKey: Key("pitch"))
            try c.encode(isRight, forKey: Key("isRight"))
        case let .practice_tap_pass_finished(steps, mistakes):
            try c.encode("practice_tap_pass_finished", forKey: Key("type"))
            try c.encode(steps, forKey: Key("steps"))
            try c.encode(mistakes, forKey: Key("mistakes"))
        case let .practice_stepped(isForward):
            try c.encode("practice_stepped", forKey: Key("type"))
            try c.encode(isForward, forKey: Key("isForward"))
        case let .practice_flag_added(hands, hasNote):
            try c.encode("practice_flag_added", forKey: Key("type"))
            try c.encode(hands, forKey: Key("hands"))
            try c.encode(hasNote, forKey: Key("hasNote"))
        case let .practice_flag_noted(hasNote):
            try c.encode("practice_flag_noted", forKey: Key("type"))
            try c.encode(hasNote, forKey: Key("hasNote"))
        case .practice_flag_removed:
            try c.encode("practice_flag_removed", forKey: Key("type"))
        case let .keyboard_key_chosen(action, key):
            try c.encode("keyboard_key_chosen", forKey: Key("type"))
            try c.encode(action, forKey: Key("action"))
            try c.encode(key, forKey: Key("key"))
        case .keyboard_map_reset:
            try c.encode("keyboard_map_reset", forKey: Key("type"))
        case let .gamepad_connected(name):
            try c.encode("gamepad_connected", forKey: Key("type"))
            try c.encode(name, forKey: Key("name"))
        case let .loop_count_in_started(track, bars):
            try c.encode("loop_count_in_started", forKey: Key("type"))
            try c.encode(track, forKey: Key("track"))
            try c.encode(bars,  forKey: Key("bars"))
        case let .loop_record_started(track):
            try c.encode("loop_record_started", forKey: Key("type"))
            try c.encode(track, forKey: Key("track"))
        case let .loop_recorded(track, seconds, setsLength):
            try c.encode("loop_recorded", forKey: Key("type"))
            try c.encode(track,      forKey: Key("track"))
            try c.encode(seconds,    forKey: Key("seconds"))
            try c.encode(setsLength, forKey: Key("setsLength"))
        case let .loop_take_discarded(track, reason):
            try c.encode("loop_take_discarded", forKey: Key("type"))
            try c.encode(track,  forKey: Key("track"))
            try c.encode(reason, forKey: Key("reason"))
        case let .loop_cleared(track):
            try c.encode("loop_cleared", forKey: Key("type"))
            try c.encode(track, forKey: Key("track"))
        case let .loop_effects_edited(track):
            try c.encode("loop_effects_edited", forKey: Key("type"))
            try c.encode(track, forKey: Key("track"))
        case let .timeline_audio_exported(seconds, layerCount):
            try c.encode("timeline_audio_exported", forKey: Key("type"))
            try c.encode(seconds, forKey: Key("seconds"))
            try c.encode(layerCount, forKey: Key("layerCount"))
        case let .sequencer_midi_exported(stepCount, noteCount, byteCount):
            try c.encode("sequencer_midi_exported", forKey: Key("type"))
            try c.encode(stepCount, forKey: Key("stepCount"))
            try c.encode(noteCount, forKey: Key("noteCount"))
            try c.encode(byteCount, forKey: Key("byteCount"))
        case let .permission_state_observed(permission, state):
            try c.encode("permission_state_observed", forKey: Key("type"))
            try c.encode(permission, forKey: Key("permission"))
            try c.encode(state,      forKey: Key("state"))
        case let .permission_pre_prompt_shown(permission, feature):
            try c.encode("permission_pre_prompt_shown", forKey: Key("type"))
            try c.encode(permission, forKey: Key("permission"))
            try c.encode(feature,    forKey: Key("feature"))
        case let .permission_pre_prompt_response(permission, choice):
            try c.encode("permission_pre_prompt_response", forKey: Key("type"))
            try c.encode(permission, forKey: Key("permission"))
            try c.encode(choice,     forKey: Key("choice"))
        case let .permission_system_prompt_requested(permission):
            try c.encode("permission_system_prompt_requested", forKey: Key("type"))
            try c.encode(permission, forKey: Key("permission"))
        case let .permission_system_prompt_response(permission, granted):
            try c.encode("permission_system_prompt_response", forKey: Key("type"))
            try c.encode(permission, forKey: Key("permission"))
            try c.encode(granted,    forKey: Key("granted"))
        case let .permission_settings_redirect_shown(permission):
            try c.encode("permission_settings_redirect_shown", forKey: Key("type"))
            try c.encode(permission, forKey: Key("permission"))
        case let .permission_settings_redirect_taken(permission):
            try c.encode("permission_settings_redirect_taken", forKey: Key("type"))
            try c.encode(permission, forKey: Key("permission"))
        case let .theory_unexpected_voicing(degree, key, notes):
            try c.encode("theory_unexpected_voicing", forKey: Key("type"))
            try c.encode(degree, forKey: Key("degree"))
            try c.encode(key,    forKey: Key("key"))
            try c.encode(notes,  forKey: Key("notes"))
        }
    }
}
