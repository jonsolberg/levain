// Levain for Garmin - the bread timers from Levain on the watch
// Copyright (C) 2026 Jon Solberg
// GNU General Public License v3.0 or later. See LICENSE.

import Toybox.Lang;

// Demo timers for the simulator screenshots (tools/screenshots.sh). Only in
// debug builds: release builds (-r) use the empty (:release) seedDemo().
(:debug)
module Demo {
    function seed() {
        var now = Steps.now();
        Steps.list = [
            [1, "Stretch and fold 3", now + 754, false],
            [2, "Bulk fermentation", now + 6150, false],
            [3, "Preheat the oven", now + 9900, false]
        ];
        Steps.heard = true;
    }
}
