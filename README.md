<p align="center">
  <img src="docs/images/banner.png" alt="KeyZonee: a private, open-source keyboard for iPhone and iPad" width="100%">
</p>

<p align="center">
  <a href="https://github.com/HaMaD-Know/keyZonee/actions/workflows/build-ios.yml"><img src="https://github.com/HaMaD-Know/keyZonee/actions/workflows/build-ios.yml/badge.svg" alt="Build status"></a>
  <a href="https://github.com/HaMaD-Know/keyZonee/releases/latest"><img src="https://img.shields.io/github/v/release/HaMaD-Know/keyZonee?color=5B4CF5" alt="Latest release"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-3882FA" alt="MIT License"></a>
  <img src="https://img.shields.io/badge/iOS%20%7C%20iPadOS-17%2B-7D45F2" alt="iOS and iPadOS 17 or later">
</p>

KeyZonee is a native Swift keyboard with a complete emoji keyboard, eight themes and offline corrections. It never stores or sends what you type, and it works without Full Access.

<p align="center">
  <img src="docs/images/themes.png" alt="The eight themes: System, Light, Dark, Midnight, Glass, Ocean, Purple and AMOLED" width="100%">
</p>

## Features

- **Typing:** autocorrection with one-press undo, word and next-word suggestions, automatic capitals, double-space full stop, accents on touch and hold, and cursor movement by holding the space bar.
- **Emoji:** the full Unicode 18.0 set, searchable offline by name, alias or keyword. Skin tones (including mixed-tone couples), recents, favourites and saved combinations such as three emoji in one tap.
- **Themes:** System, Light, Dark, Midnight, Glass, Ocean, Purple and AMOLED. Change colours, corner radius, spacing and font size with a live preview.
- **iPad:** its own layouts instead of a stretched phone keyboard. Flick a key down for its second character; full-width layouts add a number row, Tab and Caps Lock.
- **App:** setup guide, theme editor, emoji and keyboard settings, and a typing speed test.

## Installing

> [!IMPORTANT]
> `KeyZonee.ipa` is **not signed** by Apple or any developer, so it cannot be installed as it is. iOS requires every app to be signed. For KeyZonee that means the app **and** the keyboard extension inside it, both by the same team.

You need one of these:

| Option | Needs | Good to know |
| --- | --- | --- |
| A sideloading tool that re-signs apps, such as AltStore or Sideloadly | A computer and an Apple Account | With a free account the app stops working after 7 days unless it is signed again. Keep app extensions when the tool asks, or there will be no keyboard. |
| [Your own certificate on GitHub Actions](#signing-with-github-actions) | A paid Apple Developer Program membership | No Mac needed. |
| Xcode | A Mac | Open the project, choose your team for both targets and run. |

These tools are independent of KeyZonee, and installing through them has not been tested by this project.

Signing should keep the App Group `group.com.keyzonee.app` (or a renamed version of it). Without it the keyboard still works, but it cannot see changes made in the app; use the settings button on the keyboard instead. The app tells you if this is the case.

Download the IPA from the [latest release](https://github.com/HaMaD-Know/keyZonee/releases/latest) and compare its SHA-256 checksum with the one published beside it.

## Turning on the keyboard

1. Open **Settings → General → Keyboard → Keyboards → Add New Keyboard** and choose **KeyZonee**.
2. In any text field, touch and hold the globe key and pick **KeyZonee**.
3. Optional: in **Keyboards → KeyZonee**, turn on **Allow Full Access**. This only adds haptic feedback and lets the app show your recent emoji.

## Privacy

There is no networking code, no analytics and no stored typing, and the build fails if networking is added. Read the [privacy policy](PRIVACY.md).

## Known limitations

- Corrections and suggestions are English only. Accented letters are available for typing other Latin-script languages.
- iOS uses its own keyboard for password fields and phone number pads, and some apps block third-party keyboards.
- Without Full Access, iOS blocks haptics, and changes made on the keyboard do not appear in the app. Changes made in the app do reach the keyboard.
- Dictation is not possible from a third-party keyboard.
- iOS gives keyboards no way to move the cursor up or down, only sideways.
- Floating and split iPad keyboards have not been tested, so support is not claimed.
- Emoji newer than your iOS version are hidden, because the system font cannot draw them.

## Testing status

| Check | Where it runs |
| --- | --- |
| Compiles for physical iPhones and iPads (arm64, iOS 17+) | Every push to `main`, pull request and release, on GitHub Actions |
| Unit tests for typing, corrections, emoji, themes, layouts and settings | The same, on iPhone and iPad simulators |
| Keyboard added in Settings and used in real text fields | The same, on iPhone and iPad simulators |
| Physical devices | **Not yet tested** |

The simulators run the newest iOS on the build machine. iOS 17 is supported by the compiler settings but has not been run.

## Building

No Mac is needed. Fork the repository, open the **Actions** tab, choose **Build iOS** and press **Run workflow**. The finished run has `KeyZonee-ipa` attached, with a checksum, and separate artifacts with build logs, test results and screenshots. Pushing a tag such as `v1.0.1` also publishes a release.

On a Mac with Xcode 26 or later, open `KeyZonee.xcodeproj`. There are no packages to install.

### Signing with GitHub Actions

The optional **Sign iOS** workflow produces an installable IPA from credentials you supply. It has not been run, because this project has no signing credentials.

1. In your Apple Developer account, create two App IDs, for example `com.example.keyzonee` and `com.example.keyzonee.keyboard`. The second must start with the first. Enable the same App Group for both.
2. Create a certificate, and one provisioning profile for each App ID. For ad hoc or development profiles, include your devices.
3. In **your own private fork or copy**, open **Settings → Secrets and variables → Actions** and add:

| Secret | Value |
| --- | --- |
| `SIGNING_CERTIFICATE_P12_BASE64` | The certificate and private key as a `.p12`, base64-encoded |
| `SIGNING_CERTIFICATE_PASSWORD` | The password of the `.p12` |
| `APP_PROVISIONING_PROFILE_BASE64` | The app's profile, base64-encoded |
| `KEYBOARD_PROVISIONING_PROFILE_BASE64` | The keyboard's profile, base64-encoded |

4. Run **Sign iOS** and download `KeyZonee-signed`. The artifact is deleted after one day. In a public repository anyone signed in to GitHub could download it in that time, which is why a private copy is recommended.

## How it is organised

```
KeyZonee/            SwiftUI app: home, themes, settings, about
KeyboardExtension/   The keyboard
  KeyboardEngine/    Typing, shift, corrections and suggestions (no UI)
  Layouts/           Key arrangements and geometry for each screen class
  Components/        Key grid, pop-ups, suggestion bar, quick settings
  EmojiKeyboard/     Categories, skin tones, favourites
  EmojiSearch/       Offline search
  Resources/         Generated word list and emoji data
Shared/              Models, themes and settings used by both
Tests/               Unit tests and UI tests
Scripts/             Data, asset, project and packaging tools
```

The app compiles the keyboard's own source files, so its live preview is the real keyboard and not an imitation.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Pull requests are compiled and tested automatically.

## Licence

KeyZonee is released under the [MIT License](LICENSE). Data from Unicode, gemoji and SymSpell is credited in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md). Apple, iPhone, iPad, iOS and Xcode are trademarks of Apple Inc. KeyZonee is not affiliated with Apple.
