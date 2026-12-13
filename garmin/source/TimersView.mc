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
        var small = [Graphics.FONT_SMALL, Graphics.FONT_TINY, Graphics.FONT_XTINY];
        var big = [Graphics.FONT_MEDIUM, Graphics.FONT_SMALL, Graphics.FONT_TINY];

        var l = Steps.list;
        if (l.size() == 0) {
            if (t == 0) {
                Theme.fitText(dc, h * 0.2, WatchUi.loadResource(Rez.Strings.AppName), small, Theme.accent);
            }
            Theme.fitText(dc, h * 0.48, WatchUi.loadResource(Rez.Strings.NoTimers), big, Theme.fg);
            Theme.fitText(dc, h * 0.64,
                WatchUi.loadResource(Steps.heard ? Rez.Strings.NoTimersHint : Rez.Strings.Waiting), small, Theme.dim);
            return;
        }
        var sel = selected();
        var now = Steps.now();
        var left = sel[2] - now;
        var nums = [Graphics.FONT_NUMBER_HOT, Graphics.FONT_NUMBER_MEDIUM, Graphics.FONT_NUMBER_MILD];

        if (t > 0) {
            // Instinct: below the sub-screen there is room for the chosen timer only
            Theme.fitText(dc, h * (t + 0.05), sel[1], small, Theme.fg);
            if (left <= 0) {
                Theme.fitText(dc, h * (t + 0.27), WatchUi.loadResource(Rez.Strings.Done), big, Theme.accent);
            } else {
                Theme.fitText(dc, h * (t + 0.27), Steps.clock(left), [Graphics.FONT_NUMBER_MEDIUM, Graphics.FONT_NUMBER_MILD], Theme.fg);
            }
            if (l.size() > 1) {
                Theme.fitText(dc, h * 0.88, (index + 1).toString() + "/" + l.size().toString(), [Graphics.FONT_XTINY], Theme.dim);
            }
            return;
        }

        Theme.fitText(dc, h * 0.13, WatchUi.loadResource(Rez.Strings.AppName), small, Theme.accent);
        Theme.fitText(dc, h * 0.28, sel[1], big, Theme.fg);
        if (left <= 0) {
            Theme.fitText(dc, h * 0.45, WatchUi.loadResource(Rez.Strings.Done), [Graphics.FONT_LARGE, Graphics.FONT_MEDIUM], Theme.accent);
        } else {
            Theme.fitText(dc, h * 0.45, Steps.clock(left), nums, Theme.fg);
        }

        // the next one or two, smaller
        var y = h * 0.63;
        for (var k = 1; k < l.size() && k <= 2; k++) {
            var o = l[(index + k) % l.size()];
            var ol = o[2] - now;
            var txt = o[1] + "  " + (ol <= 0 ? WatchUi.loadResource(Rez.Strings.Done) : Steps.clock(ol));
            Theme.fitText(dc, y, txt, small, Theme.dim);
            y += h * 0.1;
        }

        Theme.fitText(dc, h * 0.87,
            WatchUi.loadResource(left <= 0 ? Rez.Strings.HintDismiss : Rez.Strings.HintStop), small, Theme.green);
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
