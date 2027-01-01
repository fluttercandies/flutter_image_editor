// swift-tools-version: 5.9

import Foundation
import PackageDescription

let packageName = "image_editor_common"

let package = Package(
  name: packageName,
  platforms: [
    .macOS("10.15"),
  ],
  products: [
    .library(name: "image-editor-common", targets: [packageName]),
  ],
  dependencies: [],
  targets: [
    .target(
      // SwiftPM edits target declarations by their literal name during native export.
      name: "image_editor_common",
      dependencies: [],
      cSettings: [
        .headerSearchPath("include/\(packageName)"),
      ]
    ),
  ]
)

// Older Flutter SDKs do not generate the sibling FlutterFramework package.
// Flutter's native add-to-app export can also inject these dependencies.
let parent = (Context.packageDirectory as NSString).deletingLastPathComponent
if FileManager.default.fileExists(atPath: parent + "/FlutterFramework/Package.swift") {
  if !package.dependencies.contains(where: { dependency in
    if case .fileSystem(_, let path) = dependency.kind {
      return (path as NSString).lastPathComponent.lowercased() == "flutterframework"
    }
    return false
  }) {
    package.dependencies.append(.package(name: "FlutterFramework", path: "../FlutterFramework"))
  }

  // Check the product separately so a partially injected manifest is repaired.
  if !package.targets[0].dependencies.contains(where: { dependency in
    if case .productItem(let name, let packageName, _, _) = dependency {
      return name == "FlutterFramework" && packageName?.lowercased() == "flutterframework"
    }
    return false
  }) {
    package.targets[0].dependencies.append(.product(name: "FlutterFramework", package: "FlutterFramework"))
  }
}
