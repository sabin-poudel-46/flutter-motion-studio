# Contributing

Thank you for helping. You need Flutter 3.47 or later.

## Report a problem

Open an issue with the component, the platform, `flutter --version`, and the
smallest sample that shows it. A screen recording helps with anything that moves.

## Change something

1. Read [Architecture](doc/guides/architecture.md), above all the rules for
   components.
2. Keep public names and defaults as they are, unless the change is about them.
3. Add a test that fails without your change.
4. Run what CI runs:

```bash
dart format .
flutter analyze
flutter test
dart run tool/check_docs.dart
cd example && flutter test   # every component, about ten minutes
```

Documentation pages are generated. After changing parameters or a catalog entry,
run from `example/`:

```bash
dart run tool/generate_properties.dart
flutter test tool/generate_snippets.dart
flutter test tool/generate_docs.dart
```

## Release

1. Choose the version. Before 1.0, a breaking change raises the minor version and
   anything else the patch version.
2. Set it in `pubspec.yaml` and describe it at the top of `CHANGELOG.md`.
3. Merge to `main` first: the page on pub.dev loads its pictures from there.
4. Check with `dart pub publish --dry-run`, then run `dart pub publish`.
5. Tag it: `git tag v0.5.0 && git push --tags`.

A published version cannot be replaced, only retracted within seven days.
