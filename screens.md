# Screens

How you move through Mending. A generic back is one pop, so these diagrams leave it out. Previous and Next move between the steps of a workout, and each step's clock pauses when you leave it.

The Home, Exercises, and History bar stays on every signed-in screen. It hides only while Session is the top page. Login has no bar. The liability waiver is the first screen until I agree, and it has no bar. I decline asks, then Exit closes the app.

Profile is a placeholder, not accounts. Login is one button labeled Melissa. The menu opens a page that shows that name and days logged. Saved rows use a hardcoded user id, `me`. There is no profile list, edit, or switch.

`AreaMovementsPanel` is unused. The photo library opened from Add exercise is the system picker, not an app screen.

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
  profile["Profile placeholder"]
  notifications[Notifications]
  animations[Animations]
  colorEditor[Color editor]
  disclaimer[Disclaimer]
  trash[Trash]
  tab -->|Profile| profile
  tab -->|Notifications| notifications
  tab -->|Animations| animations
  tab -->|Legal| disclaimer
  animations -->|Tap a color| colorEditor
  colorEditor -->|Cancel or Apply| animations
  tab -->|Advanced then Trash| trash
```

```mermaid
flowchart TD
  home[Home]
  review[Review]
  starred[Starred exercises]
  addExercise[Add exercise]
  movement[Movement]
  markDone[Mark done sheet]
  session[Session]
  endDialog[End exercise dialog]
  celebration[Celebration]
  routine[Routine edit]
  home -->|Pending review on open| review
  review -->|Skip or Save| home
  home -->|Starred single exercises| starred
  starred -->|Add exercise| addExercise
  addExercise -->|Save| starred
  starred -->|Tap an exercise| movement
  movement -->|Start exercise| session
  movement -->|Mark done| markDone
  markDone -->|Save| celebration
  session -->|Back| endDialog
  endDialog -->|Stay| session
  endDialog -->|End without saving| movement
  endDialog -->|Save| celebration
  celebration -->|Back to list| starred
  home -->|Tap a routine| routine
```

The Session Back arrow is the end-exercise dialog, not a one-page pop. It asks on a set and on a rest. Previous and Next are the step controls. The first step shows only Next. Next on the last step finishes the run. Celebration's Back to list jumps to Starred, or to Home when Starred is not underneath.

Rest is a step inside Session. Its large number counts up only while that rest is on screen, and the ring fills against the prescribed length. Next moves on. Coming back resumes each clock from the time already spent there.

Home and Exercises open the same routine editor. Play opens one session for the slots, repeated for the routine's set count. Previous and Next move through those steps, including rest. The tab bar stays hidden for the whole run.

```mermaid
flowchart TD
  home[Home]
  exercises[Exercises]
  routine[Routine edit]
  pick[Pick exercise]
  filterSheet[Filter sheet]
  bodyFold[Body fold]
  slotLength[Slot length]
  session[Session]
  celebration[Celebration]
  home -->|Tap a routine| routine
  exercises -->|Tap a routine or Make new routine| routine
  routine -->|Add then Exercise| pick
  pick -->|Tap a row| routine
  pick -->|Filter| filterSheet
  filterSheet -->|Body fold| bodyFold
  bodyFold -->|Done| pick
  routine -->|Tap a slot length| slotLength
  slotLength -->|Apply| routine
  routine -->|Play| session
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
  history -->|Day with one session| editor
  history -->|Day with several sessions| day
  day -->|Tap a session| editor
```

The editor closes onto the calendar or the day page that opened it.
