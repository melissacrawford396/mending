# High-level plan

Working document. Decisions are marked **Decided**, **Proposed**, or **Open**.

This sits next to [readme.md](readme.md). The readme is the problem. This file is what to build first.

## Product bet

The app is called **Mending**.

A Flutter app. You keep routines on this phone and play them. Each routine has a frequency. After you finish it, a countdown runs until it is ready again.

**Decided:** Flutter. Android first. The same project can build for iPhone later. The project is [flutter/](flutter/).

The library covers the whole body. New movements are added the same way as the first.

## Body map

Reference: [assets/body-map.jpg](assets/body-map.jpg). The picture is the style and the area split. The figure to build is the jointed cartoon in [planning-unity.md](planning-unity.md). Joints come first. Hover comes after they move.

A cartoon figure made of flat colors and thick outlines. Front and back. No realistic people. The back figure only colors the regions that are unique to the back: upper back and lower back. The rest of that outline stays blank.

The file uses color so the split is easy to read. In the app every shape starts white and turns blue on hover. Paired sides share one area, so both arms, both wrists, both hands, both ankles, and both feet highlight together.

Hover fills a panel on the right with that area's movements, starred first. The list is greyed out and does not take clicks yet. Click selects the area: the figure shrinks to a faded outline, the selected area stays blue, and the panel becomes clickable. Click the area again, or close the panel, to go back. On a narrow screen the panel opens under the figure. A finger press uses the same blue state, then the tap selects.

`BodyArea` is a fixed enum.

On the figure:

- head
- neck
- shoulders
- chest (front)
- upperBack (back)
- arms
- wrists (front)
- hands (front)
- core (front)
- lowerBack (back)
- hips
- thighs
- knees
- calves
- ankles (front)
- feet (front)

Not drawn as anatomy. Shown as their own controls under the figure:

- wholeBody
- other

## Data types

Five separate types. The catalog, your list, the pictures, the completion log, and the review log do not share one object. A profile is a name and an id on this phone. Routines, exercises, the log, and reviews follow the open profile. Theme, text size, the clock, the weight unit, the idle timeout, and reminders stay on the phone.

### Movement type

The shared setup for a movement.

The records live in [flutter/assets/catalog/movements.json](flutter/assets/catalog/movements.json).

| Field | Meaning |
| --- | --- |
| Id | Identity, like `toe-flex`. Visuals, your list, the log, and reviews join on this. Never changes |
| Name | Display text. Can change without touching saved rows |
| Area | One `BodyArea` |
| Equipment | Gear the movement needs. A list of `Equipment`. Empty means none |
| Default sets | Stored leftover. Play does not read it |
| Default reps | Reps, or hold seconds when the movement is timed |
| Default cooldown | Stored leftover. The JSON key stays so old saves load. Frequency lives on the routine |
| Default per day | Stored leftover |
| Default rest seconds | Stored leftover. A rest slot on the routine has its own seconds |
| Description | How to do the movement |
| Steps | Stored leftover. Play does not walk these |
| Both sides | Stored leftover. Play does not read it |

Changing a default does not rewrite your overrides or past log rows.

### Visuals

Keyed by the movement type id. Holds how that movement is drawn. Swapping the picture replaces this object only. The records live in [flutter/assets/catalog/visuals.json](flutter/assets/catalog/visuals.json).

| Field | Meaning |
| --- | --- |
| Movement id | Key. The movement type id |
| Representation | The clip. The movement page has a player: play, pause, and a seek bar. It loops and has no sound |
| Thumbnail | A still from the clip. Shown in lists so you can see what you are picking |

A movement with no clip shows a placeholder. Each body area also has an outline icon in [body-icons/](body-icons/). The starred list shows that icon, and the movement page shows it in the title bar.

### My exercises

This person's row for one movement. It stores the star, a pass, a hide, and an optional body area. It belongs to `activeProfileId`. A missing user on an old row loads as `melissaProfileId`.

Set, rep, frequency, per-day, gap, and rest overrides still load. They are stored leftovers. Play does not read them. The JSON keys stay so an old save still loads.

Frequency lives on the routine. Every day and every N days wait a gap measured from the last time that routine was played. Every day is 18 hours. Every N days is (N − 1) × 24 hours plus 18. Two and three times a day use a day that runs from 4 AM to 4 AM local time. History groups by calendar day, not by that 4 AM boundary.

No log row means ready. The routine editor's frequency control runs from 3x a day to every 7 days. Home tabs are named lists, not that frequency. A routine's `kind` is the tab id. An old save starts with Main, Warmup, and Cooldown.

### Logging

One row each time a routine step is finished. The history editor can change a row's time, sets, count, and weight. User and movement id are both columns. User is the profile id.

| Column | Meaning |
| --- | --- |
| User | |
| Movement id | Movement type id |
| Completed at | Datetime you finished it |
| Sets | Sets you did |
| Reps | Kept for older rows |
| Set reps | Reps in each finished set. An older row without this repeats Reps once per set |
| Weight | Kilograms from the slot. Empty means none |

A routine slot can also store that weight. The editor types it in the current unit. The menu swaps lb and kg, and the shown numbers convert.

A routine slot can store sets. One set is the default and is not written. Two or more sets store `sets` and `restSeconds`. Play repeats that exercise and rests after a set when another step still follows. A custom rest slot replaces the trailing rest of the exercise before it. The last set of the run has no extra rest.

A review of these rows, grouped by area, shows which parts you actually practice and which you skip. Whole-body and other are included. Area comes from the movement type.

### Review

Optional. When you come back to exercise, the app can ask whether a body part hurts from last time, and which exercise you think did it. Skipping the prompt writes nothing.

The app presents the exercises from the last time you exercised. A saved answer is keyed by movement id and the datetime you are answering now. It also stores the datetime of that earlier completion, so the answer stays tied to the session being reviewed.

Append-only columnar rows, same as the log.

| Column | Meaning |
| --- | --- |
| User | |
| Movement id | The exercise you think is involved |
| Area | The body part you are answering about |
| Reviewed at | Datetime you are in the app now. Part of the key |
| Exercised at | Datetime of the completion being reviewed |
| Sensation | How it feels |

`Sensation`:

- muscleSoreness
- hurt
- stingingPain
- fine
- tight
- tingling

More can be added to this enum later. Old rows keep the value they were saved with.

## Later

Parked on purpose.

**Exercise pictures.** The Unity project starts with the jointed cartoon figure. Clips come after it can hold a pose. Hover on that same figure is the body map. See [planning-unity.md](planning-unity.md).

**Session notes.** The review row above is the start. Richer follow-up, and warnings based on it, stay later.

**Overlap.** Other workouts changing a cooldown.

**iPhone.** After the Android app is in use.

**Anyone else.** Profiles are names and ids on this phone. An account backend is still later. A shared catalog is still later.

## Open

None. Sets, reps, and cooldowns in [movements.json](flutter/assets/catalog/movements.json) are decided.
