#!/usr/bin/env bash
# Run with an existing network-isolated Swift Linux image and local dependency clones.
set -euo pipefail
repo="$(cd "$(dirname "$0")/../../.." && pwd)"
cache="$(cd "${1:?Pass a directory containing JavaScriptKit, swift-argument-parser and swift-syntax clones}" && pwd)"
image="${RAVEN_LINUX_IMAGE:-swift:6.2.3-jammy}"
scratch="$(mktemp -d "$(dirname "$repo")/linux-probe.XXXXXX")"
mkdir -p "$scratch/deps"
for dependency in JavaScriptKit swift-argument-parser swift-syntax; do
  git clone --quiet --mirror --no-hardlinks --dissociate "$cache/$dependency" "$scratch/deps/$dependency"
done
mkdir -p "$scratch/Raven"
git -C "$repo" archive HEAD | tar -xf - -C "$scratch/Raven"
cp "$repo/Examples/UniversalTodo/Sources/UniversalTodo/UniversalTodoApp.swift" "$scratch/shared.swift"
mkdir -p "$scratch/Probe/Sources/Probe"
python3 - "$scratch" <<'PY'
from pathlib import Path
import sys
p = Path(sys.argv[1])
shared = (p / 'shared.swift').read_text()
start, end = shared.index('@main '), shared.index('private struct Todo:')
# Swap only the application entry point. The views remain byte-for-byte unchanged.
(p / 'Probe/Sources/Probe/Probe.swift').write_text(shared[:start] + shared[end:])
PY
cat >> "$scratch/Probe/Sources/Probe/Probe.swift" <<'SWIFT'

@main struct HeadlessProbe {
    @MainActor static func main() {
        let renderer = TestRenderer()
        renderer.mountTree(AnyView(TodoBoard()).render())
        func text(_ node: VNode) -> String {
            ([node.textContent ?? ""] + node.children.map(text)).joined(separator: " ")
        }
        guard let tree = renderer.mountedTree else { fatalError("Headless tree was not mounted") }
        let output = text(tree)
        for expected in ["Universal Todo", "Sketch the layout", "Test the interaction", "Ship the demo"] {
            guard output.contains(expected) else { fatalError("Missing \(expected): \(output)") }
        }
        print("Linux headless renderer mounted the unmodified shared Todo view (no browser): \(output)")
    }
}
SWIFT
cat > "$scratch/Probe/Package.swift" <<'SWIFT'
// swift-tools-version: 6.0
import PackageDescription
let package = Package(
    name: "Probe",
    dependencies: [.package(path: "../Raven")],
    targets: [.executableTarget(name: "Probe", dependencies: [.product(name: "Raven", package: "Raven")])]
)
SWIFT
echo "Linux probe workspace: $scratch"
docker run --pull never --rm --network none -v "$scratch:/work" -v "$scratch/deps:/deps:ro" -w /work/Probe "$image" bash -euc '
  swift package config set-mirror --original https://github.com/swiftwasm/JavaScriptKit.git --mirror file:///deps/JavaScriptKit
  swift package config set-mirror --original https://github.com/apple/swift-argument-parser.git --mirror file:///deps/swift-argument-parser
  swift package config set-mirror --original https://github.com/swiftlang/swift-syntax.git --mirror file:///deps/swift-syntax
  swift run --disable-sandbox --jobs 8 Probe
'
