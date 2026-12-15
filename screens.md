# Screens

How you move through Mending. A generic back is one pop, so these diagrams leave it out. Previous and Next move between the steps of a workout, and each step's clock pauses when you leave it.

The Home, Exercises, and History bar stays on every signed-in screen. It hides only while Session is the top page. Login has no bar. The liability waiver is the first screen until I agree, and it has no bar. I decline asks, then Exit closes the app.

Login lists each profile on this phone. Choosing one calls `signInAs` and opens Home. The menu opens that profile's page, which switches profiles or pushes New profile. Log out only sets `signedIn` to false and returns to the list.

Routines, exercises, history, reviews, and days logged follow the open profile. Theme, text size, the 24-hour clock, reminders, and hold colors stay on the phone and do not change when the profile changes. A new profile starts with only the starter routines that were checked. An old row with no user belongs to Melissa, `melissaProfileId` (`me`).

The exercise list is Pick exercise. `AreaMovementsPanel` is gone. The photo library opened from Add exercise is the system picker, not an app screen.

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

Home can open Review when a feeling is still pending. Skip or Save returns to Home.

Play walks a routine. Home or Exercises opens the routine editor. Play walks that routine's slots, including rest. Previous and Next move between those steps, and each step's clock pauses when you leave it. The first step shows only Next. Next on the last step finishes the run and opens celebration. Celebration's Back to list returns to the routine editor. The tab bar stays hidden for the whole run. The Session Back arrow asks whether to keep the steps already reached. Duration stays on the routine editor. There is no separate slot-length screen, and the movement page does not start a session.

```mermaid
flowchart TD
  home[Home]
  exercises[Exercises]
  review[Review]
  routine[Routine edit]
  pick[Pick exercise]
  filterSheet[Filter sheet]
  bodyFold[Body fold]
  session[Session]
  endDialog[End session dialog]
  celebration[Celebration]
  home -->|Pending review on open| review
  review -->|Skip or Save| home
  home -->|Tap a routine| routine
  exercises -->|Tap a routine or Make new routine| routine
  routine -->|Add then Exercise| pick
  pick -->|Tap a row| routine
  pick -->|Filter| filterSheet
  filterSheet -->|Body fold| bodyFold
  bodyFold -->|Done| pick
  routine -->|Play| session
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

The editor closes onto the day page. History, the history editor, and Trash print the time with the menu's 24-hour switch. The history editor date keeps the year. History groups by calendar day. Readiness still starts a day at 4 AM.
