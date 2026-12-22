#!/usr/bin/env bash
# Dual N-Back's Linux checks in one command:
#   1. security scan (secrets, machine paths),
#   2. every Swift file parses,
#   3. the score-history tests run against the portable core files.
# Needs: ripgrep, and Swift 6.3.2 in ~/.local/share/swift/toolchains/6.3.2
# (or set SWIFT_TOOLCHAIN_ROOT). See dev-handbook ios/docs/linux-swift.md.
# Not covered on Linux: the game engine, audio timing and the app UIs
# (they need Apple frameworks); run `swift test --package-path DualNBackCore`
# on a Mac for the full suite.
set -euo pipefail
cd "$(dirname "$0")/.."
repo="$(pwd)"

swift_version="6.3.2"
toolchain="${SWIFT_TOOLCHAIN_ROOT:-$HOME/.local/share/swift/toolchains/$swift_version}"
if [[ ! -x "$toolchain/usr/bin/swift" ]]; then
  echo "Swift $swift_version not found at $toolchain (set SWIFT_TOOLCHAIN_ROOT)." >&2
  exit 2
fi
export PATH="$toolchain/usr/bin:$PATH"
if [[ -d "$toolchain/compat" ]]; then
  export LD_LIBRARY_PATH="$toolchain/compat${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
fi

# From here on a throwaway home and work folder, so nothing touches real data.
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
export HOME="$work/home" XDG_CONFIG_HOME="$work/home/.config" XDG_DATA_HOME="$work/home/.local/share"
mkdir -p "$HOME"

echo "== Security scan"
./scripts/security_scan.sh

echo "== Swift files parse"
count=0
while IFS= read -r -d '' file; do
  swiftc -frontend -parse "$file"
  count=$((count + 1))
done < <(git ls-files -z -- '*.swift')
echo "$count files parsed."
[[ $count -gt 0 ]] || { echo "No Swift files found." >&2; exit 1; }

echo "== Score-history tests (portable core)"
pkg="$work/LinuxCore"
src="$pkg/Sources/DualNBackCore"
mkdir -p "$src" "$pkg/Tests/DualNBackCoreTests"
for f in Models/GameLimits.swift Models/SessionScore.swift Models/StatsTransferPayload.swift \
         Storage/StatisticsStore.swift; do
  cp "$repo/DualNBackCore/Sources/DualNBackCore/$f" "$src/"
done
cp "$repo/DualNBackCore/Tests/DualNBackCoreTests/ScoreHistoryTests.swift" "$pkg/Tests/DualNBackCoreTests/"
cat > "$pkg/Package.swift" <<'EOF'
// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DualNBackCore",
    targets: [
        .target(name: "DualNBackCore"),
        .testTarget(name: "DualNBackCoreTests", dependencies: ["DualNBackCore"]),
    ]
)
EOF
output="$(swift test --package-path "$pkg" --disable-automatic-resolution 2>&1)" || { echo "$output"; exit 1; }
echo "$output" | tail -n 5
# Guard against a run that silently found no tests.
echo "$output" | grep -Eq 'Executed [1-9][0-9]* tests?, with 0 failures' \
  || { echo "No tests ran." >&2; exit 1; }

echo "All checks passed."
