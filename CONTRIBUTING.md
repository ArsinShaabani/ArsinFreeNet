# Contributing to ArsinFreeNet

Thank you for helping keep the internet free and open!

## Development Guidelines
1. Fork `ArsinShaabani/ArsinFreeNet` and create a feature branch (`git checkout -b feat/your-feature`).
2. Keep every user-facing string bilingual in `lib/l10n/app_strings.dart` (both natural Persian `fa` and English `en`).
3. Ensure every interactive widget supports Android TV D-Pad navigation (`TvFocusCard` or standard focusable Material controls).
4. Run `flutter analyze` and `flutter test` before opening a Pull Request.
5. Bump version in `pubspec.yaml` and `lib/core/constants/app_constants.dart` when preparing a new release tag (`vX.Y.Z`).
