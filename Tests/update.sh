#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
xcrun swiftc -module-cache-path .build/module-cache Sources/LegacySchedule.swift Sources/CleanupScheduler.swift Sources/CharacterPack.swift Sources/UpdatePackage.swift Sources/AppUpdate.swift Tests/UpdateTests.swift -o .build/UpdateTests
.build/UpdateTests "$@"
