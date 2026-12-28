# Porting notes

Android is the reference. Where this app does something else, it is listed here with the reason.

## Kotlin to Swift

- **Overflow.** Kotlin's integers wrap around; Swift's stop the program. Arithmetic on numbers somebody typed is
  checked and returns nil.
- **Regular expressions.** Kotlin's `\d` and `\w` match ASCII; `NSRegularExpression`'s match every script. Write
  `[0-9]` and `[A-Za-z]`.
- **Texts.** `L("key")` takes the key of Android's `strings.xml` and `label("key")` drops a trailing colon. Write the
  key as a literal, because `tools/port/strings.mjs` finds the texts to include by reading the source. Texts only this
  app needs go in `tools/port/ios-strings.json`.
- **Missing translations.** Android looks in the language, then its parent, then English. iOS does not, so the
  generated catalog holds the text that Android would have found.

## Layout

Everything stands where Android has it, drawn with iOS's own components:

| Android | Here |
| --- | --- |
| Bottom bar: Home, Tables, Tools, Learn, Get PRO | `TabView`, which floats as glass on iOS 26. Hidden on pushed screens, as Android's is |
| Top bar: logo and tier, search, account, settings | `mainScreen(title:)` |
| Filter and Ask Atomic buttons over the lower corner | `floatingButtons` |
| Hover menu, bottom sheets | `panel(title:)`, a sheet with two heights |
| Search button that opens a field; category chips | `tableSearch`, `CategoryFilter` |
| Most used chips, pencil, drag to reorder | `DirectoryList` |
| Learn: All, Flashcards, Guides, Articles as chips; Practice's games; the reader with its contents | `LearnView`, `PracticeSection`, `EntryView` |
| Element page: compare, Wikipedia and isotopes above; arrows on the picture; favourite bar under it | `ElementDetailView` |

Glass that is not part of a bar, menu or sheet goes through `Glass.swift`, which has the look for iOS 17 and 18 too.

## iPad and Mac

One target builds both. Screens are written once; these files hold what differs:

- `Wide.swift` has the rules for wide pages, with the limits of Android's `WideScreen.kt`. A screen reads
  `\.pageWidth`, the width of the page and not of the device, so it also suits a split iPad and a small Mac window.
  `RowList` shows rows as a list or as cards in columns, and `textPage()` keeps forms to 840 points.
- `Platform.swift` gives the Mac what SwiftUI only has on iOS, by the same names, and `GroupedList` and `SheetPage`.
- `MacRootView.swift` is the Mac's window: a sidebar with every table and tool instead of tabs, and the menus. The
  settings are a window of their own.

| Where there is room | |
| --- | --- |
| Home | The whole table at once, with one element in the gap above the transition metals: the one pointed at, or the one opened last |
| Element page | The picture and the overview beside the cards |
| Tables, tools, search | Cards in two or three columns |
| Reader | The contents beside the page |
| Flashcards | The level and the next game beside the games |

On an iPad the tabs are iPadOS's bar at the top, where Android has a rail at the side.

## Learn

The layout and rules are those of Android's redesigned Learn, which was not committed when this was written. What it
adds to Android's texts is therefore in `ios-strings.json`, and its gift icon in `tools/port/drawable`. Both can go once
Android has them and the scripts have been run with `--sync`.

The guides and articles are posts on the homepage. `WordPressPosts` turns them into blocks and drops everything that
could run or load something. The drawings in them are SVG, which `EntryBlocks` shows in a web view that has scripts off
and a policy that forbids loading anything.

## Differences

- **D1. Numbers too large.** A formula or equation whose counts overflow is refused. On Android they wrap.
- **D2. Formulas that start with a group.** `(NH4)2SO4` is read. Android refuses it.
- **D3. Exponents.** Several digits and signs are raised: `4f^14` is 4f¹⁴. Android raises one digit.
- **D4. Ionization energies.** All that the data has are listed. Android has a count per element in its code, which
  disagrees with the data for 15 elements.
- **D5. Constants.** Android lists one constant twice; here it is once.
- **D6. Previous and next.** The arrows on the element page step through the table without adding to the back stack.
- **D7. Speed of sound.** All the phases that were measured are shown, marked (s), (l) and (g).
- **D8. Unit formulas.** Written with signs, "1 Meter = 0.001 Kilometer". Android's sentences say to divide where the
  value is multiplied, for Fahrenheit to Celsius and for every unit but temperature.
- **D9. Comparing.** Each property shows both elements' values under its name. Android puts two whole pages side by
  side.
- **D10. Sorting by electronegativity** in the search sorts by it, highest first. On Android it keeps the order.

- **D11. After an answer** the right one is marked for a moment before the effect covers it. Android starts the effect at
  once, so the right answer is only seen in the results.
- **D12. Questions a guide suggests for Ask Atomic** are a plain list until there is an Ask Atomic to send them to.
- **D13. Account.** There is no signing in, so what is owned on other platforms is shown as not synced.

## Before a release

- `Atomic/Assets.xcassets/AppIcon` is the Windows app's 512-pixel icon enlarged, and the Mac's sizes are cut from it. It
  needs a 1024-pixel original.
- Purchases: `Entitlements` always says free.
- Sign-in and sync need an iOS app in Atomic's Firebase project, and Sign in with Apple beside Google's.
- The introduction's pictures are screenshots of this app, and go out of date with it.
- The licence is GPLv3, copied from Android. Its terms are widely held to conflict with the App Store's, so either
  every copyright holder has to agree to an exception, translators included, or the licence has to change.
- `EquationBalancer.span`, which finds an equation inside a sentence, is not ported. Only Ask Atomic uses it.
