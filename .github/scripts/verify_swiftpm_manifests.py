"""Check the plugin's SwiftPM manifests without building with an Apple SDK."""

import json
from pathlib import Path
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[2]
FRAMEWORK = "FlutterFramework"
TARGET = "image_editor_common"


def run(package, *args):
    return subprocess.check_output(["swift", "package", *args], cwd=package, text=True)


def check_graph(package, expected):
    # A manifest may cache a previous evaluation that saw a different sibling directory.
    manifest = json.loads(run(package, "--manifest-cache", "none", "dump-package"))
    packages = [
        item
        for dependency in manifest["dependencies"]
        for item in dependency.get("fileSystem", [])
        if item["identity"].lower() == FRAMEWORK.lower()
    ]
    targets = [target for target in manifest["targets"] if target["name"] == TARGET]
    assert len(targets) == 1, targets
    products = [
        dependency["product"]
        for dependency in targets[0]["dependencies"]
        if "product" in dependency and dependency["product"][0] == FRAMEWORK
    ]
    assert len(packages) == len(products) == expected, (packages, products)
    if expected:
        assert products[0][1].lower() == FRAMEWORK.lower(), products


def write_case(root, platform, name, sibling):
    folder = root / platform / name
    plugin = folder / TARGET
    plugin.mkdir(parents=True)
    source = ROOT / "image_editor_common" / platform / TARGET / "Package.swift"
    (plugin / "Package.swift").write_bytes(source.read_bytes())
    if sibling:
        framework = folder / FRAMEWORK
        sources = framework / "Sources" / FRAMEWORK
        sources.mkdir(parents=True)
        (framework / "Package.swift").write_text(
            '// swift-tools-version: 5.9\n'
            'import PackageDescription\n'
            'let package = Package(name: "FlutterFramework", '
            'products: [.library(name: "FlutterFramework", targets: ["FlutterFramework"])], '
            'targets: [.target(name: "FlutterFramework")])\n',
            encoding="utf-8",
        )
        (sources / "Fixture.swift").write_text("public func fixture() {}\n", encoding="utf-8")
    return plugin


def main():
    subprocess.run(["swift", "--version"], check=True)
    with tempfile.TemporaryDirectory(prefix="image-editor-swiftpm-") as temp:
        root = Path(temp)
        for platform in ("ios", "macos"):
            old = write_case(root, platform, "absent", sibling=False)
            check_graph(old, 0)

            modern = write_case(root, platform, "present", sibling=True)
            check_graph(modern, 1)

            # Exercise the exact manifest edits used by flutter build swift-package.
            # They must also work if a previous manifest evaluation used an old SDK.
            injected = write_case(root, platform, "injected", sibling=True)
            run(injected, "add-dependency", "../FlutterFramework", "--type", "path")
            check_graph(injected, 1)  # Package injected, product still added conditionally.
            run(injected, "add-target-dependency", FRAMEWORK, TARGET, "--package", FRAMEWORK)
            check_graph(injected, 1)  # No duplicate package or product edge.

            product_only = write_case(root, platform, "product-only", sibling=True)
            run(product_only, "add-target-dependency", FRAMEWORK, TARGET, "--package", FRAMEWORK)
            check_graph(product_only, 1)
            print(f"{platform}: 5 manifest graph checks passed")


if __name__ == "__main__":
    main()
