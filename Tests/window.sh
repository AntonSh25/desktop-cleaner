#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
xcrun swiftc -D WINDOW_TESTS -module-cache-path .build/module-cache Sources/*.swift Tests/WindowTests.swift -o .build/WindowTests
.build/WindowTests
