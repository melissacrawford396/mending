# Mending

Flutter app for routines. Home shows the open profile's routines. Play walks that routine's slots, and Minimize keeps that run in a corner rectangle. Pause and X on that rectangle hide after 5 seconds. The active routine greys finished rows and borders the current row. Android first, and it also runs in Chrome.

`main` loads the catalog and the store, then shows the waiver, login, or Home. Home keeps a playing routine above the tabs, so Minimize can leave the clock running. `AppModel` is the one object pages call. `load` reads the saved phone settings and profiles, repairs the log, merges added exercises, and arms reminders. `domain/` is the rules: routines, the play plan, readiness, and reviews. Pages lay those results out. `data/` talks to prefs, the catalog files, and the phone timer. Pages do not call it. `ui/` is one file per screen story. A page file's `build` is the sequence. A sibling file is one step of that sequence. Shared pages live in `ui/types/`, each with a page and Dart configs. Colors live in `ui/palette.dart`.

`MovementType` is the catalog definition. `MyExercise` is this person's row. `Frequency` is how often a routine is due. Home tabs are named lists. A routine's `kind` is the tab id. An old save starts with Main, Warmup, and Cooldown. `RoutineSlot.count` is reps or hold seconds. `RoutineSlot.weight` is kilograms. `RoutineSlot.sets` is how many times Play repeats that exercise. Two or more sets also store `restSeconds` for the rest between those repeats. `idleTimeout` asks if a session step runs too long, and it stays on the phone. `activeProfileId` is the open profile. `melissaProfileId` is the original profile.

Clips and thumbnails come from the repo's `visuals/` folder through the `assets/visuals` link. A new clip also needs a line under `assets:` in `pubspec.yaml`, an entry in `assets/catalog/visuals.json`, and a thumbnail from `visuals/make-thumbnails.sh`.

Movement records, including descriptions, live in `assets/catalog/movements.json`. Only `lib/data/catalog_source.dart` knows that format.

```
cd flutter
flutter run            # Android device or emulator
flutter run -d chrome  # Chrome
```
