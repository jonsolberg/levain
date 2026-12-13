// Levain for Garmin - the bread timers from Levain on the watch
// Copyright (C) 2026 Jon Solberg
//
// This program is free software: you can redistribute it and/or modify
// it under the terms of the GNU General Public License as published by
// the Free Software Foundation, either version 3 of the License, or
// (at your option) any later version.
//
// This program is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
// GNU General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with this program. If not, see <https://www.gnu.org/licenses/>.

import Toybox.Application;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.WatchUi;

class LevainApp extends Application.AppBase {

    function initialize() {
        AppBase.initialize();
    }

    function onStart(state) {
        Steps.load();
        Theme.apply();
        seedDemo();
        if (Communications has :registerForPhoneAppMessages) {
            Communications.registerForPhoneAppMessages(method(:onPhone));
        }
        Steps.hello();
    }

    (:debug)
    function seedDemo() as Void {
        Demo.seed();
    }

    (:release)
    function seedDemo() as Void {
    }

    function onStop(state) {
        Steps.save();
    }

    function getInitialView() {
        var v = new TimersView();
        return [v, new TimersDelegate(v)];
    }

    function onPhone(msg as Communications.PhoneAppMessage) as Void {
        if (msg != null) {
            Steps.receive(msg.data);
        }
    }
}
