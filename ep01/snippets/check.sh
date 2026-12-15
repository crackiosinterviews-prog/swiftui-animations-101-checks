#!/bin/bash
# Legacy stub check (Linux CI optional). Real SDK verification: .github/workflows/ep01-ios-verify.yml
set -e
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
echo "Ep01 snippets are verified on macOS via Ep01Verify + xcodebuild (see GitHub Actions)."
if [[ -x /workspace/swift-toolchain/swift-6.4.3-RELEASE-debian13/usr/bin/swiftc ]]; then
  SWIFTC=/workspace/swift-toolchain/swift-6.4.3-RELEASE-debian13/usr/bin/swiftc
  echo "== parse (syntax only)"
  $SWIFTC -parse "$SCRIPT_DIR/Ep01Snippets.swift" && echo PARSE OK
else
  echo "No local Swift toolchain; skip parse."
fi