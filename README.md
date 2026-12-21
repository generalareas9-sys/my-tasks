# My Tasks

An offline-first personal task manager built with Flutter Material 3.

The interface uses a coordinated violet visual identity with light, dark, and
system themes. The dark theme uses deep charcoal/navy surfaces and restrained
violet accents.

## Features

- Dashboard with task counts and daily completion progress.
- Create, edit, complete, restore, inspect, and delete tasks.
- Search, pin, archive, sort, and organize notes with private local storage.
- Note folders, tags, colors, date stamps, autosave, formatting preview, and
  editable tables.
- Categories, priorities, descriptions, due dates, and due times.
- All, today, upcoming, completed, and overdue task views.
- Pending and in-progress task states, custom colors, tags, search,
  category/priority/status filters, and sorting.
- Responsive task list and card layouts with configurable section backgrounds.
- Rich-text-style formatting controls for notes and task descriptions, with
  persistent lightweight markup.
- Monthly calendar with due-date indicators and selected-day tasks.
- Optional local reminders with per-task dates/times and Settings permission
  controls.
- Daily, weekly, monthly, and custom-weekday recurrence with optional end dates.
- Parent task checklists with editable, reorderable subtasks and completion
  progress.
- Pomodoro focus timer with task association, adjustable focus/break lengths,
  local completion alerts, focus statistics, and a persistent session history.
- Productivity analytics with today/week/month/custom ranges, task completion
  charts, focus trends, category breakdowns, and focus history.
- Offline JSON backup and restore, including validation and reminder refresh.
- Light, dark, and system theme preferences.
- Adaptive phone navigation and tablet navigation rail.
- Tasks, notes, and preferences saved privately on the device.

Android asks for notification permission when task reminders are enabled in
Settings or when timer alerts are allowed on the Focus screen. Reminders use
inexact alarms, so Android may deliver them a little after their selected time.
Focus alerts use the same Android permission and inexact scheduling,
independently of the task-reminder switch. A focus timer
continues against its saved end time while the app is backgrounded or closed;
after a restart, an expired session is reconciled once. Sessions advance to
the next break or focus mode paused, so the next period starts only when the
user chooses. A reset records a started focus period as interrupted, and a
skip records it as skipped; neither counts toward focus totals or the
four-session long-break interval. Recurring tasks create the next future
occurrence when the current occurrence is completed; missed occurrences are
skipped.
Completing or restoring a parent task does not change subtask completion. A
recurring occurrence carries the same checklist in order, reset to incomplete;
deleting the parent deletes its embedded checklist with it.

The focus timer defaults to 25-minute focus, 5-minute short breaks, and
15-minute long breaks after every four completed focus sessions. Durations can
be customized from 1 to 180 minutes. Focus history and statistics are stored
locally on the device.

Backups are versioned JSON files stored in the app's local documents directory.
They include notes and note folders along with tasks, focus history, and
preferences.
Use **Share** or **Export a copy** on the Backup & restore screen to keep a
copy outside the app (recommended before reinstalling or changing phones).
Restore checks the app identifier, format, settings, tasks, and focus history
before replacing saved data. Invalid backups leave current app data untouched.
Android notification permission is controlled by the device and is not included
in the backup; reminders are re-scheduled only if permission is available
after restoration.

## Run

```shell
flutter pub get
flutter run
```

The Android build uses the SDK platform selected by `flutter.compileSdkVersion`.

## Android release signing

Release builds do not use the debug key. Without a local signing configuration,
Flutter can build unsigned release artifacts for verification, but they are
not ready for distribution or installation as upgrades.

Before distribution, create an owner-controlled upload keystore and keep a
secure backup outside the project. Put its configuration in the ignored file
`android/key.properties`:

```properties
storeFile=app/my-tasks-upload-key.jks
storePassword=<your-store-password>
keyAlias=<your-key-alias>
keyPassword=<your-key-password>
```

Keep the keystore and passwords private; neither belongs in source control.
Choose the permanent Android application ID before the first public release.
The current `com.example.my_first_app` identifier is a development placeholder,
and changing it later prevents normal in-place upgrades.

The macOS project is configured for macOS 12 or later and uses the My Tasks
product name. Building, signing, and validating macOS notifications and file
sharing requires a Mac with Xcode and an owner-controlled bundle identifier.

## Brand assets

- `assets/brand/my_tasks_logo.svg` is the scalable check-list logo source.
- `tool/generate_brand_assets.dart` regenerates its PNG logo, launcher, adaptive
  icon, and splash variants.
- `dart run flutter_launcher_icons` regenerates Android launcher and adaptive
  icons, including Android 13 monochrome support.
- `dart run flutter_native_splash:create` regenerates the native Android splash
  resources. Android 12+ uses its dedicated splash-screen resources.

## Verify

```shell
dart run tool/generate_brand_assets.dart
dart run flutter_launcher_icons
dart run flutter_native_splash:create
flutter analyze
flutter test
```
