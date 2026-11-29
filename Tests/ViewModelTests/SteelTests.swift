import CoreGraphics
import Testing
@testable import Perfecto

@Suite("SteelNeck")
struct SteelNeckTests {

    @Test func frets_run_from_the_nut_to_the_end_of_the_neck() {
        #expect(SteelNeck.wires.count == SteelNeck.fretCount + 1)
        #expect(SteelNeck.wires.first == 0)
        #expect(abs(SteelNeck.wires.last! - 1) < 1e-12)
    }

    @Test func each_fret_is_nearer_the_last_than_the_one_before() {
        let gaps = zip(SteelNeck.wires.dropFirst(), SteelNeck.wires).map { $0 - $1 }
        for (gap, next) in zip(gaps, gaps.dropFirst()) {
            #expect(next < gap)
            // A twelfth root of two nearer, as a real neck's are.
            #expect(abs(gap / next - 1.059_463_094_359_295_3) < 1e-9)
        }
    }

    @Test func a_wire_is_its_own_fret_and_between_two_the_way_from_one_to_the_other() {
        for fret in 0...SteelNeck.fretCount {
            #expect(abs(SteelNeck.fret(at: SteelNeck.wires[fret]) - Double(fret)) < 1e-9)
        }
        let halfway = (SteelNeck.wires[4] + SteelNeck.wires[5]) / 2
        #expect(abs(SteelNeck.fret(at: halfway) - 4.5) < 1e-9)
    }

    @Test func along_is_the_inverse_of_fret() {
        for fret in stride(from: 0.0, through: Double(SteelNeck.fretCount), by: 0.25) {
            #expect(abs(SteelNeck.fret(at: SteelNeck.along(ofFret: fret)) - fret) < 1e-9)
        }
    }

    @Test func off_the_neck_is_the_open_string_or_the_last_fret() {
        #expect(SteelNeck.fret(at: -0.2) == 0)
        #expect(SteelNeck.fret(at: 1.3) == Double(SteelNeck.fretCount))
    }

    @Test func each_string_has_a_lane_of_its_own() {
        for string in 0..<SteelNeck.stringCount {
            #expect(SteelNeck.string(at: SteelNeck.across(ofString: string)) == string)
        }
        #expect(SteelNeck.string(at: -0.5) == 0)
        #expect(SteelNeck.string(at: 1.5) == SteelNeck.stringCount - 1)
    }

    @Test func a_marked_fret_is_dotted_between_its_wire_and_the_one_before() {
        let dot = SteelNeck.marker(of: 12)
        #expect(dot > SteelNeck.wires[11] && dot < SteelNeck.wires[12])
    }

    @Test func every_tuning_has_a_note_for_each_string_highest_first() {
        for tuning in SteelTuning.allCases {
            #expect(tuning.strings.count == SteelNeck.stringCount)
            #expect(tuning.strings == tuning.strings.sorted(by: >))
        }
    }
}

@Suite("Steel")
struct SteelTests {

    @Test func a_finger_on_a_fret_strikes_its_note_in_tune() {
        var steel = Steel(tuning: .openD)
        #expect(steel.down(1, on: 3, at: 5) == [.strike(string: 3, note: 55, bend: 0)])  // D3 + 5 = G3
        #expect(steel.pitch(of: 3) == 55)
    }

    @Test func between_frets_is_struck_at_the_nearest_and_bent_to_the_finger() {
        var steel = Steel(tuning: .openD)
        #expect(steel.down(1, on: 0, at: 2.25) == [.strike(string: 0, note: 64, bend: 0.25)])
        var other = Steel(tuning: .openD)
        #expect(other.down(1, on: 0, at: 2.75) == [.strike(string: 0, note: 65, bend: -0.25)])
    }

    @Test func a_finger_that_moves_slides_its_note_without_striking_it_again() {
        var steel = Steel(tuning: .openD)
        _ = steel.down(1, on: 5, at: 0)
        #expect(steel.move(1, to: 7) == [.slide(string: 5, bend: 7)])
        #expect(steel.move(1, to: 3.5) == [.slide(string: 5, bend: 3.5)])
        #expect(steel.pitch(of: 5) == 38 + 3.5)
    }

    @Test func a_finger_that_has_not_moved_sounds_nothing_new() {
        var steel = Steel(tuning: .openD)
        _ = steel.down(1, on: 5, at: 4)
        #expect(steel.move(1, to: 4).isEmpty)
    }

    @Test func a_finger_stays_on_its_string_past_the_ends_of_the_neck() {
        var steel = Steel(tuning: .openD)
        _ = steel.down(1, on: 2, at: 20)
        #expect(steel.move(1, to: 40) == [.slide(string: 2, bend: 2)])
        #expect(steel.move(1, to: -3) == [.slide(string: 2, bend: -20)])
    }

    @Test func lifting_the_only_finger_mutes_its_string() {
        var steel = Steel(tuning: .openD)
        _ = steel.down(1, on: 4, at: 3)
        #expect(steel.lift(1) == [.mute(string: 4)])
        #expect(steel.pitch(of: 4) == nil)
        #expect(steel.fingers.isEmpty)
    }

    @Test func strings_sound_together_each_its_own_note() {
        var steel = Steel(tuning: .openE)
        _ = steel.down(1, on: 0, at: 3)
        _ = steel.down(2, on: 1, at: 3)
        #expect(steel.move(2, to: 5) == [.slide(string: 1, bend: 2)])
        #expect(steel.pitch(of: 0) == 67)
        #expect(steel.pitch(of: 1) == 64)
    }

    @Test func a_second_finger_on_a_string_strikes_it_again_where_it_is() {
        var steel = Steel(tuning: .openD)
        _ = steel.down(1, on: 3, at: 2)
        #expect(steel.down(2, on: 3, at: 7) == [.strike(string: 3, note: 57, bend: 0)])
        // The finger beneath no longer plays the string.
        #expect(steel.move(1, to: 4).isEmpty)
        #expect(steel.pitch(of: 3) == 57)
    }

    @Test func lifting_the_finger_playing_a_string_hands_it_to_the_finger_beneath() {
        var steel = Steel(tuning: .openD)
        _ = steel.down(1, on: 3, at: 2)
        _ = steel.down(2, on: 3, at: 7)
        // The string was struck at 7, and slides back down to 2.
        #expect(steel.lift(2) == [.slide(string: 3, bend: -5)])
        #expect(steel.move(1, to: 3) == [.slide(string: 3, bend: -4)])
        #expect(steel.lift(1) == [.mute(string: 3)])
    }

    @Test func lifting_a_finger_beneath_changes_nothing_that_sounds() {
        var steel = Steel(tuning: .openD)
        _ = steel.down(1, on: 3, at: 2)
        _ = steel.down(2, on: 3, at: 7)
        #expect(steel.lift(1).isEmpty)
        #expect(steel.lift(2) == [.mute(string: 3)])
    }

    @Test func a_finger_unknown_does_nothing() {
        var steel = Steel(tuning: .openD)
        #expect(steel.move(9, to: 3).isEmpty)
        #expect(steel.lift(9).isEmpty)
        #expect(steel.down(1, on: 6, at: 3).isEmpty)
    }

    @Test func lifting_everything_mutes_every_string_sounding() {
        var steel = Steel(tuning: .openD)
        _ = steel.down(1, on: 4, at: 3)
        _ = steel.down(2, on: 1, at: 3)
        #expect(steel.liftAll() == [.mute(string: 1), .mute(string: 4)])
        #expect(steel.sounding.isEmpty)
        #expect(steel.fingers.isEmpty)
    }

    @Test func retuning_mutes_what_sounds_and_tunes_what_is_struck_next() {
        var steel = Steel(tuning: .openD)
        _ = steel.down(1, on: 0, at: 0)
        #expect(steel.tune(to: .c6) == [.mute(string: 0)])
        #expect(steel.down(2, on: 0, at: 0) == [.strike(string: 0, note: 64, bend: 0)])
        #expect(steel.tune(to: .c6).isEmpty)
    }
}

@Suite("SteelTuning")
struct SteelTuningTests {

    @Test func standard_tuning_is_a_guitars() {
        #expect(SteelTuning.standard.strings == [64, 59, 55, 50, 45, 40])  // E B G D A E
        #expect(SteelTuning.dropD.strings.last == 38)
    }

    @Test func every_tuning_is_in_one_family_and_the_families_list_them_in_order() {
        let listed = SteelTuning.Family.allCases.flatMap(\.tunings)
        #expect(listed == SteelTuning.allCases)
    }
}

@Suite("SteelBoard")
struct SteelBoardTests {

    private static let places: [(along: Double, across: Double)] = [(0, 0), (0.3, 0.2), (1, 1), (0.7, 0.9)]

    @Test(arguments: [CGSize(width: 800, height: 300), CGSize(width: 300, height: 800)], [false, true])
    func a_place_drawn_is_read_back_as_itself(size: CGSize, flips: Bool) {
        let board = SteelBoard(size: size, flipsStrings: flips)
        for place in Self.places {
            let read = board.place(of: board.point(along: place.along, across: place.across))
            #expect(abs(read.along - place.along) < 1e-9)
            #expect(abs(read.across - place.across) < 1e-9)
        }
    }

    @Test func on_its_side_the_highest_string_is_at_the_top_or_flipped_the_bottom() {
        let size = CGSize(width: 800, height: 300)
        #expect(SteelBoard(size: size).point(along: 0, across: 0) == CGPoint(x: 0, y: 0))
        #expect(SteelBoard(size: size, flipsStrings: true).point(along: 0, across: 0) == CGPoint(x: 0, y: 300))
    }

    @Test func upright_the_nut_is_at_the_top_and_the_highest_string_at_the_right_or_flipped_the_left() {
        let size = CGSize(width: 300, height: 800)
        #expect(SteelBoard(size: size).point(along: 0, across: 0) == CGPoint(x: 300, y: 0))
        #expect(SteelBoard(size: size, flipsStrings: true).point(along: 0, across: 0) == CGPoint(x: 0, y: 0))
        #expect(SteelBoard(size: size).point(along: 1, across: 1).y == 800)
    }
}

@Suite("SteelNoteMark")
struct SteelNoteMarkTests {

    @Test func a_note_is_the_keys_tonic_another_of_its_notes_or_outside_it() {
        let key = Key(root: .G, scale: .major)
        #expect(SteelNoteMark(note: 43, in: key) == .tonic)    // G2
        #expect(SteelNoteMark(note: 67, in: key) == .tonic)    // G4
        #expect(SteelNoteMark(note: 54, in: key) == .inKey)    // F#3
        #expect(SteelNoteMark(note: 53, in: key) == .outside)  // F3
    }
}
