#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
xcrun swiftc -module-cache-path .build/module-cache Sources/UpdatePackage.swift Tools/Release.swift -o .build/verify-release
.build/verify-release "${1:-verify}"
