// Levain for Garmin - the bread timers from Levain on the watch
// Copyright (C) 2026 Jon Solberg
// GNU General Public License v3.0 or later. See LICENSE.

import Toybox.Attention;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Timer;
import Toybox.WatchUi;

// All running step timers, soonest first. UP/DOWN pick one; START stops it
// (on the phone too) or, when it has rung, clears it. A timer that runs out
// buzzes and beeps.
class TimersView extends WatchUi.View {

    var index = 0;
    var stopAsked = false;   // set by the "Stop this timer?" confirmation
    hidden var _timer = null;

    function initialize() {
        View.initialize();
    }

    function onShow() {
        if (stopAsked) {
            stopAsked = false;
            var t = selected();
            if (t != null) {
                Steps.cancel(t[0]);
            }
        }
        _timer = new Timer.Timer();
        _timer.start(method(:tick), 1000, true);
    }

    function onHide() {
        if (_timer != null) {
            _timer.stop();
            _timer = null;
        }
    }

    function selected() {
        var l = Steps.list;
        if (l.size() == 0) {
            return null;
        }
        if (index >= l.size()) {
            index = l.size() - 1;
        }
        return l[index];
    }

    function move(step) {
        var n = Steps.list.size();
        if (n > 0) {
            index = (index + step + n) % n;
            WatchUi.requestUpdate();
        }
    }

    function tick() as Void {
        var now = Steps.now();
        var l = Steps.list;
        for (var i = 0; i < l.size(); i++) {
            if (l[i][2] <= now && !l[i][3]) {
                l[i][3] = true;
                index = i;
                ring();
                Steps.save();
            }
        }
        WatchUi.requestUpdate();
    }

    hidden function ring() {
        if (Attention has :vibrate) {
            Attention.vibrate([new Attention.VibeProfile(100, 500), new Attention.VibeProfile(0, 200),
                new Attention.VibeProfile(100, 500), new Attention.VibeProfile(0, 200),
                new Attention.VibeProfile(100, 500)]);
        }
        if (Attention has :playTone) {
            Attention.playTone(Attention.TONE_ALARM);
        }
        if (Attention has :backlight) {
            try {
                Attention.backlight(true);
            } catch (e) {
            }
        }
    }

    function onUpdate(dc) {
        var w = dc.getWidth();
        var h = dc.getHeight();
        dc.setColor(Theme.bg, Theme.bg);
        dc.clear();
        var t = Theme.top(h);
        var cv = Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER;

        dc.setColor(Theme.accent, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, (t > 0) ? h * t : h * 0.12, Graphics.FONT_XTINY,
            WatchUi.loadResource(Rez.Strings.AppName), Graphics.TEXT_JUSTIFY_CENTER);

        var l = Steps.list;
        if (l.size() == 0) {
            dc.setColor(Theme.fg, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w / 2, h * 0.45, Graphics.FONT_SMALL, WatchUi.loadResource(Rez.Strings.NoTimers), cv);
            dc.setColor(Theme.dim, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w / 2, h * 0.6, Graphics.FONT_XTINY,
                WatchUi.loadResource(Steps.heard ? Rez.Strings.NoTimersHint : Rez.Strings.Waiting), cv);
            return;
        }
        var sel = selected();
        var now = Steps.now();

        // the selected timer, big
        var top = (t > 0) ? h * (t + 0.08) : h * 0.24;
        dc.setColor(Theme.fg, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, top + h * 0.04, Graphics.FONT_SMALL, sel[1], cv);
        var left = sel[2] - now;
        if (left <= 0) {
            dc.setColor(Theme.accent, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w / 2, top + h * 0.21, Graphics.FONT_LARGE, WatchUi.loadResource(Rez.Strings.Done), cv);
        } else {
            dc.drawText(w / 2, top + h * 0.21, Graphics.FONT_NUMBER_MEDIUM, Steps.clock(left), cv);
        }

        // the others, small
        var y = top + h * 0.38;
        for (var k = 1; k < l.size() && k <= 2; k++) {
            var o = l[(index + k) % l.size()];
            var ol = o[2] - now;
            var txt = o[1] + "  " + (ol <= 0 ? WatchUi.loadResource(Rez.Strings.Done) : Steps.clock(ol));
            dc.setColor(Theme.dim, Graphics.COLOR_TRANSPARENT);
            dc.drawText(w / 2, y, Graphics.FONT_XTINY, txt, cv);
            y += h * 0.09;
        }

        dc.setColor(Theme.green, Graphics.COLOR_TRANSPARENT);
        dc.drawText(w / 2, h * 0.88, Graphics.FONT_XTINY,
            WatchUi.loadResource(left <= 0 ? Rez.Strings.HintDismiss : Rez.Strings.HintStop), cv);
    }
}

class TimersDelegate extends WatchUi.BehaviorDelegate {

    hidden var _view;

    function initialize(view) {
        BehaviorDelegate.initialize();
        _view = view;
    }

    function onNextPage() {
        _view.move(1);
        return true;
    }

    function onPreviousPage() {
        _view.move(-1);
        return true;
    }

    function onSelect() {
        var t = _view.selected();
        if (t == null) {
            Steps.hello();
            return true;
        }
        if (t[2] <= Steps.now()) {
            Steps.remove(t[0]);     // rung: just clear it
            WatchUi.requestUpdate();
        } else {
            WatchUi.pushView(new WatchUi.Confirmation(WatchUi.loadResource(Rez.Strings.StopAsk)),
                new StopDelegate(_view), WatchUi.SLIDE_IMMEDIATE);
        }
        return true;
    }
}

class StopDelegate extends WatchUi.ConfirmationDelegate {

    hidden var _view;

    function initialize(view) {
        ConfirmationDelegate.initialize();
        _view = view;
    }

    function onResponse(response) {
        _view.stopAsked = (response == WatchUi.CONFIRM_YES);
        return true;
    }
}
