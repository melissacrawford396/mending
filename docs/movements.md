# Movements

The catalog lives in JSON under [flutter/assets/catalog/](../flutter/assets/catalog/). The app reads it at startup. Edit the files there, not this page. Shapes match [planning/README.md](planning/README.md).

- [movements.json](../flutter/assets/catalog/movements.json): one record per movement type. Play reads `id`, `name`, area, `defaultReps`, `timed`, and the description. `defaultSets`, `defaultCooldown`, `defaultPerDay`, `defaultRestSeconds`, steps, and `bothSides` still load and do not drive Play. They stay so old saves and the catalog file keep their shape. Frequency lives on the routine. The full rule is in [planning/README.md](planning/README.md).
- [visuals.json](../flutter/assets/catalog/visuals.json): the clip and thumbnail for each movement. How the clips get made is in [figure.md](figure.md).

Each movement has an `id`, like `toe-flex`. Visuals, your exercises, the log, and reviews point at that id. The `name` is display text and can change freely. Never change an `id` once it ships.

A missing optional field falls back to a default. A field the app does not know is ignored. `flutter test` checks that ids are unique and every reference points at a real movement.

The first five movements are starred on first launch. That list is `starterMovementIds` in `flutter/lib/data/catalog.dart`.

Exercises added on the phone stay on the device. An added exercise can keep a thumbnail, a video, or both. A video with no thumbnail shows its first frame in lists. Advanced, then Export added exercises, shares `mending-exercises.zip`. From the repo root:

```bash
python3 scripts/import-exercises.py ~/Downloads/mending-exercises.zip
```

That writes the new movements into the catalog files above, copies the thumbnail, the video, or both into `visuals/`, and lists a new video in `flutter/pubspec.yaml`. Run it instead of editing the JSON by hand. It does not star the movement for a fresh install.
