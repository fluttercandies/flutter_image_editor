## 1.3.0

 - **FEAT**(iOS/macOS): Migrate iOS and macOS native sources to Swift Package Manager while preserving CocoaPods compatibility ([#158](https://github.com/fluttercandies/flutter_image_editor/pull/158)). ([b0403da2](https://github.com/fluttercandies/flutter_image_editor/commit/b0403da260e813b571144548d734da14707f630d))
 - **FIX**(macOS): Add missing AppKit import in `FIImport.h` ([#160](https://github.com/fluttercandies/flutter_image_editor/pull/160)). ([3ae6107f](https://github.com/fluttercandies/flutter_image_editor/commit/3ae6107f8a947da4f1b251035bb3b034faacd48b))
 - **FIX**(Android): Support AGP 9 built-in Kotlin with safe mode detection and avoid Flutter's false KGP warning ([#164](https://github.com/fluttercandies/flutter_image_editor/pull/164)). ([ee888182](https://github.com/fluttercandies/flutter_image_editor/commit/ee888182a168eff7e2c6aec1a53f22595a238897))
 - **DEPS**: Bump `image_editor_platform_interface` to `^1.1.1`.

## 1.2.0

 - **FIX**: error for new sdk.
 - **FEAT**: upgrade android sdk to 35.

## 1.1.2

 - **FIX**: add android.compileOptions.compatibility, upgrade kotlin version.

# CHANGELOG

## 1.1.1

- Upgrade `image_editor_platform_interface` to `1.1.0`.

## 1.1.0

Feat:

- Support `TextAlign` for `EditorText`.
- Added AGP 8 Support by @jgrubesa-most in [#117](https://github.com/fluttercandies/flutter_image_editor/pull/117)

## 1.0.1

Fix:

- macOS
  - The problem of `DrawOption`.

## 1.0.0

- Initial release.
The version code was copied from 1.2.0 of the [image_editor][] plugin.

[image_editor]: https://pub.dev/packages/image_editor
