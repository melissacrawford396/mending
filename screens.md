# Screens

How you move through Mending. A generic back is one pop, so these diagrams leave it out. Previous and Next move between the steps of a workout, and each step's clock pauses when you leave it.

The Home, Exercises, and History bar stays on every signed-in screen. It hides only while a session is full screen. A minimized run keeps the bar. Login has no bar. The liability waiver is the first screen until I agree, and it has no bar. I decline asks, then Exit closes the app.

Login lists each profile on this phone. Choosing one calls `signInAs` and opens Home. The menu opens that profile's page, which switches profiles or pushes New profile. Log out and a profile switch ask End exercise first if a run is open. Cancel keeps the run. Log out then only sets `signedIn` to false and returns to the list.

Routines, exercises, history, reviews, and days logged follow the open profile. Theme, text size, the 24-hour clock, the weight unit, the idle timeout, reminders, and hold colors stay on the phone and do not change when the profile changes. A new profile starts with only the starter routines that were checked. An old row with no user belongs to Melissa, `melissaProfileId` (`me`).

Reminders start as one row, every day at 3:00 PM. That row can be edited, and more rows can be added. A reminder is skipped on a calendar day the open profile already logged an exercise. Switching profiles checks that person's log again. An expanded MiMi alert shows Snooze and Open. Snooze opens the snooze screen, which can wait 20 minutes, 60 minutes, or a clock time later today. Open opens Home.

The exercise list is one screen type. The Exercises tab and Pick exercise fill that list from two configs. `AreaMovementsPanel` is gone. The photo library opened from Add exercise is the system picker, not an app screen.

Add exercise takes a name, a body area, a description, Time or Reps, and a thumbnail, a video, or both. Time starts at 30s and Reps at 10. The first switch to the other type uses that default, then each type keeps its last value until Save. Save stars the new exercise. A thumbnail alone is the list picture and the exercise page picture. A video alone plays on the exercise page, and lists show its first frame.

Shared pages live in `ui/types/`. Each type has a page and Dart configs. The look of each fill stays the same.

- Exercise list: Exercises tab, and Add exercise from a routine
- Routine edit: edit, and place after Add
- Session: an exercise step, and a rest step
- History calendar: month, week, and last 3 days
- Disclaimer: the first-open waiver, and Legal
- Feelings: Last time, and Track on a history day
- Color editor: one page, one config per animation swatch

Delete confirmations are dialogs, not screens. Movement can delete an added exercise or revert its defaults. Routine edit can delete a slot. The history editor can delete a logged session. Each one asks first, and cancel leaves you where you were.

```mermaid
flowchart TD
  waiver[Liability waiver]
  login[Login]
  home[Home]
  exercises[Exercises]
  history[History]
  exitApp[App closes]
  waiver -->|I agree, signed in| home
  waiver -->|I agree, signed out| login
  waiver -->|I decline then Exit| exitApp
  login -->|Sign in| home
  home -->|Log out| login
  exercises -->|Log out| login
  history -->|Log out| login
  home <-->|tab| exercises
  exercises <-->|tab| history
  history <-->|tab| home
```

Log out swaps back to Login. It does not pop. The menu sits on whichever tab is showing. Legal opens Disclaimer, which says you have agreed.

```mermaid
flowchart TD
  tab[Current tab]
  profile[Profile]
  notifications[Notifications]
  colors[Colors]
  colorEditor[Color editor]
  disclaimer[Disclaimer]
  trash[Trash]
  snooze[Snooze]
  home[Home]
  tab -->|Profile| profile
  tab -->|Notifications| notifications
  tab -->|Colors| colors
  tab -->|Legal| disclaimer
  colors -->|Tap an animation color| colorEditor
  colorEditor -->|Cancel or Apply| colors
  tab -->|Advanced then Trash| trash
  snoozeAlert[MiMi alert] -->|Snooze| snooze
  snoozeAlert -->|Open| home
```

Home can open Review when a feeling is still pending. Skip or Save returns to Home.

Home lists the open profile's routines on named tabs. An old save starts with Main, Warmup, and Cooldown. The strip scrolls. The last chip is +, which adds a tab. The gear edits tab names, order, and deletion. A waiting routine stays on its tab, greyed, with a check. A finished routine shows up to 5 stars in the upper right, from how often it has been finished. The stars sit in a small pill outline. Four stars sit as one over three. Five stars sit as two over three. Drag a routine to reorder it, drop it on another tab, or hold a tab to switch and drop in that list. A hold that does not move opens Move to, Move up, and Move down.

Play walks a routine. Home or Exercises opens the routine editor. Add exercise opens Pick exercise. Add returns to the editor in placement mode: the page and the exercise rows grey out, insert boxes sit in every gap, and At the bottom appends at once. A gap highlights on one tap, then Apply writes the pending rows there. A double tap writes them at once. Cancel leaves the routine as it was. Play walks that routine's slots, including rest. A timed hold buzzes when it ends. After a timed hold or rest ends, the phone timer keeps counting, and the status bar chip shows a check. A rep set keeps the counting clock and never shows that check. If Mending is not fully open, the phone lights the lock screen and shows Exercise complete there. Opening Mending clears that notice. While Mending is open, the hold ends with the in-app buzz and no Exercise complete alert. Rest still ends with no buzz. The session title stays one line unless a tap opens a long name. Play does not scroll until that tap, and then only the body scrolls. The set line's space stays on every step, and the alert button sits on that line. Rest shows Rest in the clip space, with no box outline. Previous and Next move between those steps, and each step's clock pauses when you leave it. The icon bar at the bottom stays put while the current mark is on screen, and centers that mark only when it is not. Rest between sets of the same exercise shows a small R outside that set's circle. A rest between different exercises lights the |. The first step shows only Next. Next on the last step finishes the run and opens celebration. Celebration's Back to list returns to the routine editor. The tab bar hides while the session is full screen. Back sits on the left of the session app bar and asks End exercise. Minimize sits on the right of the session app bar. Its mark is an open box, an arrow in the upper left, and a smaller box in the lower right. Minimize shrinks the run to a rectangle in the bottom right, and the tab bar returns so you can edit routines or open another tab. Drag that rectangle anywhere it stays fully on screen. The clip fills that rectangle under an opaque bar with the step clock in the middle. One tap shows pause or play on the left and X on the right. Those buttons hide after 5 seconds if neither is pressed. A second tap opens the full session again. X asks the same End exercise question as Back. A timed hold that finishes while minimized flashes and buzzes on the rectangle, and the clip draws a success background border at about 10% of the clip's shorter side. The clock bar stays outside that border. The active routine greys a row only after every set and round of that row is done, and borders the row you are on. A later edit applies when the run reaches that step. History keeps the values already used. The Session Back arrow asks whether to keep the steps already reached. A step that runs too long expands a minimized run, then asks if you are still exercising, counts down from 60, then ends and saves the steps already reached. The menu switch turns that check off. Duration stays on the routine editor. A type switch uses 10 reps or 30s the first time, then keeps each type’s last value until Apply or Cancel. Duration, Reps, Weight, and Rest sit on the same line as the label. A hold or a rest uses minutes and seconds dropdowns in one pill, with a line between them, and a pencil types a custom length. Reps shows the count centered in a pill, and a tap on the pill or the pencil types a new count. Weight sits under Side. The weight pill is half the row, like reps, with the same pencil and no dropdown. Sets sits under Weight and starts at 1. Sets is a pill with minus on the left, the count in the center, and plus on the right. Two or more sets opens Rest, which uses the same minutes and seconds pill. Play repeats that exercise, with that rest after a set when another step still follows. A custom rest slot replaces the trailing rest of the exercise before it. The last set of the run has no extra rest. There is no separate slot-length screen, and the movement page does not start a session.

```mermaid
flowchart TD
  home[Home]
  exercises[Exercises]
  review[Review]
  routine[Routine edit]
  pick[Pick exercise]
  place[Place exercise]
  filterSheet[Filter sheet]
  bodyFold[Body fold]
  session[Session]
  endDialog[End session dialog]
  celebration[Celebration]
  home -->|Pending review on open| review
  review -->|Skip or Save| home
  home -->|Tap a routine| routine
  exercises -->|Tap a routine or Make new routine| routine
  routine -->|Add exercise| pick
  pick -->|Add| place
  place -->|Gap, Apply, double tap, or At the bottom| routine
  place -->|Cancel| routine
  pick -->|Filter| filterSheet
  filterSheet -->|Body fold| bodyFold
  bodyFold -->|Done| pick
  routine -->|Play| session
  session -->|Minimize| pip[Minimized run]
  pip -->|Second tap| session
  pip -->|X| endDialog
  session -->|Back| endDialog
  endDialog -->|Stay| session
  endDialog -->|End without saving| routine
  session -->|Next on the last step| celebration
  celebration -->|Back to list| routine
```

```mermaid
flowchart TD
  history[History]
  choice[Exercise filter sheet]
  day[History day]
  editor[History editor]
  history -->|Exercise menu| choice
  choice -->|All or one exercise| history
  history -->|Day with sessions| day
  day -->|Tap a time| editor
```

The menu opens Colors. Animations is the first section: hold blink colors stay editable, and Other colors lists the rest of the palette as read-only swatches. Tap an animation color to open the color editor. Fades use five steps: wash 12%, quiet 28%, faint line 35%, outline 45%, and muted text 72%. Paper at 94% is the floating pill.

The editor closes onto the day page. History, the history editor, and Trash print the time with the menu's 24-hour switch. History shows a logged weight in the menu's lb or kg unit. The history editor can change that weight. The history editor date keeps the year. History groups by calendar day. Readiness still starts a day at 4 AM.
