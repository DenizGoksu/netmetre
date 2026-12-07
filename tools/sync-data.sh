#!/bin/sh
# data/exams.json tek kaynaktır. Swift paketi kendi klasöründeki kopyayı kullanır;
# bu betik kopyayı günceller. Testler ikisinin aynı olduğunu da denetler.
set -eu
cd "$(dirname "$0")/.."
cp data/exams.json Sources/NetmetreCore/Resources/exams.json
echo "exams.json eşitlendi."
