# Atomic – Periodic Table for iPhone, iPad and Mac

The version of Atomic for Apple's systems, written in Swift and SwiftUI. It follows the
[Android app](https://github.com/JLindemann42/Atomic-Periodic-Table.Android), which is where features start, and
reads the same element data from
[Atomic-Shared-Data](https://github.com/JLindemann42/Atomic-Shared-Data).

**Status: the first part of the port.** Nothing has been released.

## Building

Needs a Mac with Xcode 26 or later. The app runs on iOS 17, iPadOS 17 and macOS 14 and up, and has
Liquid Glass from version 26 of each.

```sh
git submodule update --init
brew install xcodegen
xcodegen generate
open Atomic.xcodeproj
```

The Xcode project is generated from `project.yml` and not committed. Run `xcodegen generate` again after adding or
removing files.

The core has no screens and needs no simulator:

```sh
swift test --package-path AtomicCore
```

The UI tests open every screen on an iPhone, an iPad and a Mac and keep a screenshot of each. On GitHub they run when started by hand:

```sh
gh workflow run screenshots.yml
```

## Layout

| Folder | What it holds |
| --- | --- |
| `Atomic/` | The app: screens, assets and texts |
| `AtomicCore/` | A Swift package with everything that is not a screen: element data, reference tables, chemistry, guides, games, Ask Atomic, sync |
| `AtomicWidgets/` | The widgets for the Home Screen, the Lock Screen and the Mac |
| `AtomicUITests/` | Opens every screen and takes screenshots |
| `shared/` | The Atomic-Shared-Data submodule |
| `tools/port/` | Node scripts that generate texts, reference tables and formula pictures from the Android repository, and Ask Atomic's engine from the web version |
| `docs/porting-notes.md` | How the port differs from Android |

## What is ported

| Done | Not yet |
| --- | --- |
| Periodic table: zoom, search, display modes, random element | Crystal structure in 3D on the element page |
| Element pages: isotopes, notes, hazards, favourite bar, order of the sections, comparing two elements | Purchases |
| Every table | Reminders |
| Tools: molar mass, unit converter, equation balancer, ideal gas, dictionary, favourites | |
| Learn: guides, articles, progress, flashcards, exams | |
| Ask Atomic: answers with charts, quizzes, the study coach, history | |
| Account: signing in with Google or Apple, sync with the other platforms, statistics, achievements | |
| Settings, and the introduction | |
| Widgets: element of the day, daily fact, the streak, flashcards to play, Ask Atomic, shortcuts | |
| Android's texts in 14 languages | |

What needs PRO on Android is locked here too, but there is no store yet. A debug build can change the tier in
Settings.

## Signing in

The app signs in to the same Firebase project as the other versions of Atomic, whose account it then shares. Without the
project's file for this app everything else works, and the account page says that signing in is not set up.

1. In the Firebase console, add an Apple app with the bundle ID `com.jlindemann.science` to Atomic's project. It covers
   iPhone, iPad and Mac.
2. Put the `GoogleService-Info.plist` that it gives in `Atomic/`, and run `xcodegen generate` again.
3. For Sign in with Apple, turn it on for the app ID in Apple's developer account and as a provider in Firebase, there
   with the service ID, team ID and key. The key is what lets Firebase end the connection when an account is deleted.

## The app group

The Learn and Flashcards widgets show the streak and give XP, for which they share the app group
`group.com.jlindemann.science` with the app. Register it in Apple's developer account and turn it on for both app IDs,
`com.jlindemann.science` and `com.jlindemann.science.widgets`. In a build that is signed without it the flashcards can
be played, but what they give does not reach the app, and the streak on the widgets is only their own.

## Updating from Android

```sh
node tools/port/models.mjs --sync    # reference tables and formula pictures
node tools/port/strings.mjs --sync   # texts, for every key the Swift code names
node tools/port/icons.mjs --sync     # icons, for every "ic_…" the Swift code names
node tools/port/ai.mjs               # Ask Atomic's engine and data, from the web repository
```

The scripts read the Android repository next to this one, at the commit in `tools/port/android-ref`. `--sync` moves
that to Android's current commit; uncommitted changes there are never read.
`widgets.mjs` writes what the daily widgets show, from the shared data and the web repository; run it after `ai.mjs`.
`ai.mjs` reads the web repository next to this one as it stands, and also writes the answers that the tests expect.
