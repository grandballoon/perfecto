# Dev log

Rolling notes on what was built, day by day.

## 2026-12-10 — Restore the Features gate

The `release/0.1.0` branch had a `Features` struct — a compile-time gate that listed exactly which parts of the app a release ships.
After that branch, development continued on `face-chords-timeline-mode` and the gate was stripped out.
The TestFlight build shipped from this branch with the full app exposed.

Today we brought `Features` back, adapted to the current code.

**What was done:**

- Created `ViewModels/Features.swift`: a plain struct with a field for each gated area (chord layouts, center surfaces, sound categories, effects, key slide, loops, piano, score practice, keyboard, gamepad, ChordLink, sampled sounds).
  Computed properties derive the menu pages, the sound list, and whether score practice is offered.
  Three configurations: `.everything` (debug), `.v0_1` (the first release), `.shipping` (points at `v0_1`).
  `Features.build` returns `.everything` in Debug and `.shipping` in Release, via `#if SHIPPING`.
- Created `Tests/ViewModelTests/FeaturesTests.swift`: 10 tests covering the configurations and their integration with `PerformanceState`.
- Added `let features: Features` to `PerformanceState`, with a `features:` init parameter (defaults to `.everything` so all existing tests are unaffected).
  `startWithin(_:)` clamps the starting layout and sound to what features offers.
  `tap(.loop)` and `tap(.playStop)` are guarded by `features.loops`.
- Wired features into every view that needs it:
  - `PerfectoApp`: passes `Features.build`, gates ChordLink announcer and gamepad input.
  - `PerformanceView`: gates `LoopBar`, `EffectStrip`, `KeyboardInput` in all four layouts (portrait, landscape, ring-landscape, edge-landscape).
  - `SidePanel`: uses `state.features.menuPages` for the tab bar.
  - `SetupPanel`: gates key slide, piano, keyboard editor, gamepad editor sections.
  - `SoundPanel`: uses `state.features.soundCategories`, gates the Samples section.
  - `SoundField`: uses `state.features.sounds` instead of static `allCases`.
  - `PianoView`: gates the expand button and `toggleExpanded` on `offersScorePractice`.
  - `HotkeyTip`: gates the tip on `features.keyboard`.
- Added `SHIPPING` to the Perfecto target's Release `SWIFT_ACTIVE_COMPILATION_CONDITIONS` in the pbxproj.
- Added `Features.swift` and `FeaturesTests.swift` to the Xcode project (file references, groups, build phases).

**What v0.1 holds back:** the mic sample (the `.recorded` sound category and the Samples section on the Sound page).
Everything else — all layouts, effects, loops, piano, score practice, keyboard, gamepad, ChordLink — ships.

**Verification:** 717 tests in 58 suites pass, including the 10 new FeaturesTests.
