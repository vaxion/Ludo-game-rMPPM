#!/bin/sh
# Rebuild ludo/resources.rcc from src/main.qml using Qt 6's rcc.
# Needs Qt 6's rcc (e.g. `sudo apt install qt6-base-dev-tools`).
set -e
cd "$(dirname "$0")"
if command -v rcc >/dev/null 2>&1; then
    RCC=rcc
elif command -v rcc-qt6 >/dev/null 2>&1; then
    RCC=rcc-qt6
elif [ -x /usr/lib/qt6/libexec/rcc ]; then
    RCC=/usr/lib/qt6/libexec/rcc
else
    echo "Could not find Qt's rcc. Install Qt 6 development tools first." >&2
    exit 1
fi
"$RCC" --binary -o ../ludo/resources.rcc application.qrc
echo "Wrote ../ludo/resources.rcc"
