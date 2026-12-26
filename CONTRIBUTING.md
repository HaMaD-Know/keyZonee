# Contributing to KeyZonee

Bug reports, ideas and pull requests are welcome.

## Reporting a problem

Open an issue with your device, iOS version, the app you were typing in, what you expected and what happened. Never include private text or passwords in a report.

## Making a change

1. Fork the repository and create a branch.
2. Make the change. Keep the keyboard fast: it has a small memory allowance and runs on the main thread of someone's typing.
3. Add or update tests in `Tests/KeyZoneeTests`.
4. Push to your fork and open a pull request. GitHub Actions compiles the app and runs every test, so you do not need a Mac.

If you do have a Mac, open `KeyZonee.xcodeproj` in Xcode 26 or later, choose the KeyZonee scheme and run it on a simulator.

## Rules that protect users

A pull request will not be accepted if it:

- adds networking, analytics, advertising or tracking;
- stores or logs typed text;
- makes a feature depend on Full Access when iOS does not require it;
- includes proprietary artwork, such as emoji images from Apple.

New stored data needs an update to `SettingsStore.Document`, its test and `PRIVACY.md`.

## Generated files

- `KeyZonee.xcodeproj`: after adding, moving or deleting files, run `gem install xcodeproj -v 1.28.1` and `ruby Scripts/generate_project.rb`.
- `KeyboardExtension/Resources`: change the lists in `Scripts/data`, then run `python3 Scripts/build_data.py`.
- App icon and banner: run `node Scripts/generate_assets.mjs`, which needs Playwright.

## Releasing

1. Set `VERSION` in `Scripts/generate_project.rb`, regenerate the project, and add a matching section to `CHANGELOG.md`.
2. Merge to `main`, then push a tag such as `v1.0.1`, or create a release with that tag on GitHub. GitHub Actions tests, packages and publishes the release.

By contributing you agree that your work is released under the [MIT License](LICENSE).
