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

## Differences

- **D1. Numbers too large.** A formula or equation whose counts overflow is refused. On Android they wrap.
- **D2. Formulas that start with a group.** `(NH4)2SO4` is read. Android refuses it.
- **D3. Exponents.** Several digits and signs are raised: `4f^14` is 4f¹⁴. Android raises one digit.
- **D4. Ionization energies.** All that the data has are listed. Android has a count per element in its code, which
  disagrees with the data for 15 elements.
- **D5. Constants.** Android lists one constant twice; here it is once.
- **D6. Previous and next.** Buttons on the element page step through the table without adding to the back stack.
- **D7. Speed of sound.** All the phases that were measured are shown, marked (s), (l) and (g).

## Before a release

- `Atomic/Assets.xcassets/AppIcon` is the Windows app's 512-pixel icon enlarged. It needs a 1024-pixel original.
- The PRO page and some descriptions are Android's texts and mention things that are not here yet: the nuclide table
  and saved calculations.
- Purchases: `Entitlements` always says free.
- The licence is GPLv3, copied from Android. Its terms are widely held to conflict with the App Store's, so either
  every copyright holder has to agree to an exception, translators included, or the licence has to change.
- `EquationBalancer.span`, which finds an equation inside a sentence, is not ported. Only Ask Atomic uses it.
