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
| Home | The whole table at once. On the Mac one element is in the gap above the transition metals: the one pointed at, or the one opened last |
| Element page | The picture and the overview beside the cards |
| Tables, tools, search | Cards in two or three columns |
| Reader | The contents beside the page |
| Flashcards | The level and the next game beside the games |

On an iPad the tabs are iPadOS's bar at the top, where Android has a rail at the side.

## Learn

The layout and rules are those of Android's redesigned Learn, which was not committed when this was written. What it
adds to Android's texts is therefore in `ios-strings.json`, and its gift and water icons in `tools/port/drawable`. Both can go once
Android has them and the scripts have been run with `--sync`.

The guides and articles are posts on the homepage. `WordPressPosts` turns them into blocks and drops everything that
could run or load something. The drawings in them are SVG, which `EntryBlocks` shows in a web view that has scripts off
and a policy that forbids loading anything.

How far each has been read syncs as `learn.entries`. Opening one writes nothing: `EntryPage` writes the place once the
reader has scrolled, and until then goes along with what a sync brings, so that an old place here cannot win over a newer
one from another device. This is the same on all platforms; Android's `persistence-and-sync.md` has the rule.

## Ask Atomic

The answers come from the app's own data, on the device. There is no language model in it and nothing is sent.

- **The engine is the web version's JavaScript**, itself a port of Android's. `tools/port/ai.mjs` bundles it into one file
  with `ask-atomic.js`, the adapter, and `Assistant` runs that in JavaScriptCore. A Swift port would be some 10,000 lines
  to keep the same as three other copies in twelve languages.
- **Everything seen is native.** The engine gives an answer as data (text, tile, quiz, chart, things to open), and
  `Atomic/Chat` draws it.
- **The tests** hold what the engine answers in Node to what it answers in JavaScriptCore. Run `ai.mjs` again after a
  change in the web repository, and it writes both.
- **Place.** A sheet on a phone. On an iPad and a Mac it is a column beside the app, so the table can be used while asking.
- **What costs.** 16 messages a day are free, 64 with PRO, and there is no limit with PRO+. History comes with PRO and
  charts with PRO+, as on Android.

## Widgets

`AtomicWidgets` has Android's six, with its rules for the day's element and fact (`DailyContent`), so a phone and a tablet of
either kind show the same.

| Android | Here |
| --- | --- |
| Element of the Day, in four layouts by size | Small, medium and large, and the Lock Screen's three. On the colour of the element's group, where Android has the wallpaper's |
| Science Daily | Small, medium and large |
| Learn: the streak, its week and the next games, with guides below when it is tall | Small has the streak alone, medium the week and two games, large the guides too |
| Flashcards: a card to play, with its answers in a row, two by two or stacked | Medium and large, in a row or two by two: a small one has no room for four answers |
| Ask Atomic, a search field one row high | Small, and a circle on the Lock Screen: iOS has no size that is one row high |
| Shortcuts | Medium: a small widget can only open one thing |

- **The gallery** shows today's element and fact, because it asks the provider for a snapshot.
- **What they show** is in `AtomicWidgets/Daily`, written by `tools/port/widgets.mjs`. A widget may use about 30 MB of memory,
  too little for all the element data and Ask Atomic's engine.
- **A flashcard** is answered by an `AppIntent` in the widget's own process. `FlashcardDeck` has the rules, which are Android's:
  XP with the bonus, no lives lost, and a day with an answer counts for the streak. The cards are made from the texts in
  `AtomicWidgets/Daily`, so they are about names, symbols, numbers, families and places in the table.
- **What they share with the app** is in the app group (`WidgetStore`). The app writes a `WidgetSnapshot` when it is left,
  and the widgets their deck with the answers given. The app counts those when it is next open, each by its card's number,
  so none counts twice. An answer therefore reaches the account's sync only after the app has been opened.
- **A tap** elsewhere hands the app a `WidgetLink`. Its scheme is not registered, so other apps cannot send one.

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
- **D12. Sending an unanswered question** to the developer opens it in the user's mail app. Android sends it by itself.
- **D13. Account.** Signing in and Firestore are plain web requests, as on Windows, so there is no Firebase library.
  Apple is another way to sign in, which its App Store asks for beside Google's. Somebody who hides their address from
  it gets an account of its own. Microsoft goes through Firebase's own page, `__/auth/handler`, the way Firebase's library
  does it, because Firebase does not take Microsoft's tokens from an app. The account can be deleted in the app, which the App Store asks for too.
- **D14. Chat history** is kept on the device and needs PRO but no account. With an account it is in the cloud as well.
- **D15. Charts in the chat** can be touched for the value at a point. The rarer kinds of decay share one sign.
- **D16. Sync.** The document, its limits and the rules for merging are Windows' (`AtomicCore/Sources/AtomicCore/Sync`).
  It writes only the fields that have changed, and only if nobody else has written since it read them; else it reads and
  merges again. What was earned here since the last sync is added to the cloud's, also when the answer to a write
  was lost. What is bought in this app goes in `entitlements.ios`, which the other apps do not show yet, and PRO+ Ultimate
  also in `entitlements.ultimate`, in a write of its own that the database may refuse.
- **D17. Purchases.** The products and who is offered what are Android's (`PaidProduct`), the store is StoreKit 2
  (`PurchaseStore`). What was bought is kept on the device. The App Store's silence takes nothing away, only a refund does,
  or its answer after Restore Purchases, which its review asks for. PRO+ Ultimate counts for one account: the one it was
  bought with, or else the first one that is signed in to. A refund ends it on this device, but not in the account, because
  another app may have sold it too.

## The simulator sometimes freezes

About one in forty runs of the chat's screen tests ends with a simulator that no longer draws, right after a question is
sent. It is the simulator's fault and not the app's, found on 2026-12-29 with iOS 26.2 in Xcode 26.6 by sampling the
processes during a freeze:

- The app and SpringBoard both wait in `CA::Context::commit_transaction` for `backboardd` to take their next frame.
- In `backboardd` the display's thread draws a `BackdropLayer` (glass) and waits in `waitUntilScheduled` for Metal.
- Metal's answer comes on one serial queue of `MTLSimDriver`, which is busy in `update_backdrop_luma` with letting go of
  another `BackdropLayer`, and waits there for a lock. The server's own thread waits for a lock too.

`MTLSimDriver` exists only in the simulator, so a device should not get into this. It has not been tried on one. If a
device ever stops drawing when a question is sent, start here. A screen test that ends this way is to be run again;
`screenshots.yml` stops such a run and keeps the samples in its screenshots.

## Before a release

- `Atomic/Assets.xcassets/AppIcon` is the Windows app's 512-pixel icon enlarged, and the Mac's sizes are cut from it. It
  needs a 1024-pixel original.
- Purchases need their products in App Store Connect, see the README. They have not met the real App Store yet.
- Signing in needs the steps in the README, and has not met the real servers yet.
- App Review asks for a link to the privacy policy in the app and in App Store Connect. The app has none yet.
- `backend/firestore.rules` in the Windows repository, which is not deployed, would refuse to delete an account's
  document. It needs `allow delete: if isOwner(uid);` for `users/{uid}`.
- The introduction's pictures are screenshots of this app on an iPhone, an iPad and a Mac, from the Screenshots workflow,
  put on Android's backgrounds by hand. They go out of date with the app.
- The licence is GPLv3, copied from Android. Its terms are widely held to conflict with the App Store's, so either
  every copyright holder has to agree to an exception, translators included, or the licence has to change.

## Offline Mode

While it is on the app makes no request at all, as on Android. `OfflineMode.swift` is the only file that reaches the network,
and `OfflineModeTests` holds the others to that. Use `WebPicture` where `AsyncImage` would do: it keeps to the mode, and
then shows what `URLCache` still has. The app makes that cache large enough for the elements' pictures, which the system's
own turns away. The emission spectra come with the app, in `Resources/emission_lines`, a folder reference.
