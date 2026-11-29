import SwiftUI

/// The sound field: the keys' sound beside the note display, changed by
/// swiping along it (`SwipeField`) through the sounds in the order the Sound
/// page lists them. It is the Sound page's choice, within reach while
/// playing, and like it is heard on the next chord played. Its list has
/// the sounds under their categories, as the Sound page has them.
struct SoundField: View {
    @Environment(PerformanceState.self) private var state

    static let width: CGFloat = 124

    var body: some View {
        let sounds = state.features.sounds
        SwipeField(name: "SOUND", value: sounds.firstIndex(of: state.synthPreset) ?? 0,
                   range: 0...(sounds.count - 1), textSize: 12,
                   sections: Self.sections(of: state.features.soundCategories),
                   label: { sounds[$0].name }) {
            state.setSynthPreset(sounds[$0])
        }
        .frame(width: Self.width)
    }

    /// Each of `categories` that has sounds, over its run of the sounds.
    private static func sections(of categories: [SynthPreset.Category]) -> [SwipeSection] {
        var first = 0
        return categories.compactMap { category in
            let count = category.presets.count
            guard count > 0 else { return nil }
            defer { first += count }
            return SwipeSection(title: category.displayName, values: first...(first + count - 1))
        }
    }
}
