# CHANGE LOG

## Unreleased

- Return a descriptive `HandleError` for unexpected null native edit and cache-path results instead of an implicit type error. Existing platform exceptions and public method signatures are unchanged.

## 1.1.1

 - **FIX**: Replace `package:flutter/material.dart` imports with `dart:ui` (and `const Color(0xFF000000)` default colors) for Flutter 3.50+ compatibility ([#165](https://github.com/fluttercandies/flutter_image_editor/pull/165)). ([c6e4be4c](https://github.com/fluttercandies/flutter_image_editor/commit/c6e4be4c9ac85cf0946d48b1fb47c209e2f2b395))
 - **FIX**: Silence deprecated `Color` channel getter warnings in `EditorText` and `ConvertUtils` ([#159](https://github.com/fluttercandies/flutter_image_editor/pull/159)). ([95b1f14e](https://github.com/fluttercandies/flutter_image_editor/commit/95b1f14e686be57eed9185476d423357aedd8787))

## 1.1.0

Feat:

- Support `TextAlign` for `EditorText`.

## 1.0.1

- Fix invalid matrix with `ColorOption.contrast`.

## 1.0.0

Initial version, The platform interface API of [image_editor][].

Much of the version code was copied by 1.2.0 of [image_editor][]

[image_editor]: https://pub.dev/packages/image_editor
