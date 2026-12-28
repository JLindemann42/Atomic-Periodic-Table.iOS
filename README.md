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
| `AtomicCore/` | A Swift package with everything that is not a screen: element data, reference tables, chemistry, guides, games |
| `AtomicUITests/` | Opens every screen and takes screenshots |
| `shared/` | The Atomic-Shared-Data submodule |
| `tools/port/` | Node scripts that generate texts, reference tables and formula pictures from the Android repository |
| `docs/porting-notes.md` | How the port differs from Android |

## What is ported

| Done | Not yet |
| --- | --- |
| Periodic table: zoom, search, display modes, random element | Ask Atomic |
| Element pages: isotopes, notes, hazards, favourite bar, order of the sections, comparing two elements | Crystal structure in 3D |
| Every table | Signing in and sync |
| Tools: molar mass, unit converter, equation balancer, ideal gas, dictionary, favourites | Purchases |
| Learn: guides, articles, progress, flashcards, exams | The study coach, which asks again what was answered wrong |
| Account: statistics and achievements, kept on the device | Widgets and reminders |
| Settings, and the introduction | |
| Android's texts in 14 languages | |

Ask Atomic has its place on the screen, where the app says that it is not here yet.
What needs PRO on Android is locked here too, but there is no store yet. A debug build can change the tier in
Settings.

## Updating from Android

```sh
node tools/port/models.mjs --sync    # reference tables and formula pictures
node tools/port/strings.mjs --sync   # texts, for every key the Swift code names
node tools/port/icons.mjs --sync     # icons, for every "ic_…" the Swift code names
```

The scripts read the Android repository next to this one, at the commit in `tools/port/android-ref`. `--sync` moves
that to Android's current commit; uncommitted changes there are never read.
