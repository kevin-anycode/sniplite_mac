#!/bin/sh
set -e
cd "$(dirname "$0")/.."
mkdir -p build/tests
swiftc -o build/tests/sniplite-tests \
    Tests/main.swift \
    Sniplite/Models/Config.swift \
    Sniplite/Hotkeys/HotkeyManager.swift \
    Sniplite/Support/L10nTable.swift \
    Sniplite/Support/L10n.swift \
    Sniplite/Support/DesignSystem.swift \
    Sniplite/Support/ImageUtils.swift \
    Sniplite/Editor/Annotation.swift \
    Sniplite/Editor/AnnotationRenderer.swift \
    Sniplite/LongCapture/ScrollingStitcher.swift
./build/tests/sniplite-tests
