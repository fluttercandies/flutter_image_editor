# Change Log

All notable changes to this project will be documented in this file.
See [Conventional Commits](https://conventionalcommits.org) for commit guidelines.

## 2026-12-29

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`image_editor` - `v1.7.0`](#image_editor---v170)
 - [`image_editor_common` - `v1.3.0`](#image_editor_common---v130)
 - [`image_editor_platform_interface` - `v1.1.1`](#image_editor_platform_interface---v111)

---

#### `image_editor` - `v1.7.0`

 - **FEAT**(iOS/macOS): Support Swift Package Manager via `image_editor_common ^1.3.0` and migrate example app ([#158](https://github.com/fluttercandies/flutter_image_editor/pull/158), [#160](https://github.com/fluttercandies/flutter_image_editor/pull/160)).
 - **FIX**(Android): Support AGP 9 built-in Kotlin without KGP warnings via `image_editor_common ^1.3.0` ([#164](https://github.com/fluttercandies/flutter_image_editor/pull/164)).
 - **FIX**: Compatibility with Flutter 3.50+ analyzer deprecations via `image_editor_platform_interface ^1.1.1` ([#165](https://github.com/fluttercandies/flutter_image_editor/pull/165)).
 - **DOCS**: Align Runnable workflow badge event filter in README ([#148](https://github.com/fluttercandies/flutter_image_editor/pull/148)).
 - **DEPS**: Bump `image_editor_platform_interface` to `^1.1.1` and `image_editor_common` to `^1.3.0`.

#### `image_editor_common` - `v1.3.0`

 - **FEAT**(iOS/macOS): Migrate iOS and macOS native sources to Swift Package Manager while preserving CocoaPods compatibility ([#158](https://github.com/fluttercandies/flutter_image_editor/pull/158)). ([b0403da2](https://github.com/fluttercandies/flutter_image_editor/commit/b0403da260e813b571144548d734da14707f630d))
 - **FIX**(macOS): Add missing AppKit import in `FIImport.h` ([#160](https://github.com/fluttercandies/flutter_image_editor/pull/160)). ([3ae6107f](https://github.com/fluttercandies/flutter_image_editor/commit/3ae6107f8a947da4f1b251035bb3b034faacd48b))
 - **FIX**(Android): Support AGP 9 built-in Kotlin with safe mode detection and avoid Flutter's false KGP warning ([#164](https://github.com/fluttercandies/flutter_image_editor/pull/164)). ([ee888182](https://github.com/fluttercandies/flutter_image_editor/commit/ee888182a168eff7e2c6aec1a53f22595a238897))
 - **DEPS**: Bump `image_editor_platform_interface` to `^1.1.1`.

#### `image_editor_platform_interface` - `v1.1.1`

 - **FIX**: Replace `package:flutter/material.dart` imports with `dart:ui` (and `const Color(0xFF000000)` default colors) for Flutter 3.50+ compatibility ([#165](https://github.com/fluttercandies/flutter_image_editor/pull/165)). ([c6e4be4c](https://github.com/fluttercandies/flutter_image_editor/commit/c6e4be4c9ac85cf0946d48b1fb47c209e2f2b395))
 - **FIX**: Silence deprecated `Color` channel getter warnings in `EditorText` and `ConvertUtils` ([#159](https://github.com/fluttercandies/flutter_image_editor/pull/159)). ([95b1f14e](https://github.com/fluttercandies/flutter_image_editor/commit/95b1f14e686be57eed9185476d423357aedd8787))


## 2024-11-22

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`image_editor` - `v1.6.0`](#image_editor---v160)
 - [`image_editor_common` - `v1.2.0`](#image_editor_common---v120)

---

#### `image_editor` - `v1.6.0`

 - **FIX**: error for new sdk.
 - **FEAT**: upgrade android sdk to 35.
 - **DOCS**(README): external link BlendMode (#137).

#### `image_editor_common` - `v1.2.0`

 - **FIX**: error for new sdk.
 - **FEAT**: upgrade android sdk to 35.


## 2024-05-14

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`image_editor_common` - `v1.1.2`](#image_editor_common---v112)
 - [`image_editor_ohos` - `v0.0.9`](#image_editor_ohos---v009)
 - [`image_editor` - `v1.5.1`](#image_editor---v151)

Packages with dependency updates only:

> Packages listed below depend on other packages in this workspace that have had changes. Their versions have been incremented to bump the minimum dependency versions of the packages they depend upon in this project.

 - `image_editor` - `v1.5.1`

---

#### `image_editor_common` - `v1.1.2`

 - **FIX**: add android.compileOptions.compatibility, upgrade kotlin version.

#### `image_editor_ohos` - `v0.0.9`

 - **FIX**: mergeToFile return parameter type error.
 - **FIX**: * Fix merge image rendering error on Openharmony.
 - **FIX**: Fix text drawing coordinate system on OpenHarmony.
 - **FIX**: Add system font for add_text on OpenHarmony.
 - **FEAT**: Update harmony plugin structure (#134).
 - **FEAT**: Support draw, merge, mix image for OpenHarmony.
 - **FEAT**: update readme about OpenHarmony example.
 - **FEAT**: Create an ohos example to ohos/example.
 - **FEAT**: Keep sdk limition the same as image_editor.
 - **FEAT**: support flip, crop, rotate, scale for OpenHarmony.
 - **FEAT**: support openharmony.

