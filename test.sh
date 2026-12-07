#!/bin/bash
set -euo pipefail
cd -- "$(dirname -- "$0")"

build_dir="$PWD/.build"
test_dir="$build_dir/tests"
mkdir -p -- "$test_dir"

run_test() {
    local suite="$1"
    shift
    local executable="$test_dir/$suite"
    xcrun swiftc -module-cache-path "$build_dir/module-cache" \
        "$@" "Tests/$suite.swift" -o "$executable"
    "$executable"
}

run_test DesktopPNGTests Sources/DesktopPNG.swift
run_test DesktopMotionTests Sources/WizardSpell.swift Sources/FishingMotion.swift Sources/FinderDesktop.swift
run_test SessionTests Sources/AppLanguage.swift Sources/LegacySchedule.swift
run_test CharacterPackTests Sources/CharacterPack.swift
run_test CleanupScheduleTests Sources/CleanupScheduler.swift Sources/LegacySchedule.swift
