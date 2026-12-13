// Levain for Garmin - the bread timers from Levain on the watch
// Copyright (C) 2026 Jon Solberg
// GNU General Public License v3.0 or later. See LICENSE.

import Toybox.Application;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.Time;
import Toybox.WatchUi;

// The running step timers, as Levain on the phone last sent them:
//   [[id, label, endAt (seconds since 1970), rung (Boolean)], ...]
// The watch counts down from the end times itself, so the timers keep
// going (and buzz) even when the phone is away.
//
// Phone -> watch: { "t" => "timers", "timers" => [[id, label, endAt], ...] }
// Watch -> phone: { "t" => "hello" } and { "t" => "cancel", "id" => id }
module Steps {

    var list = [];
    var heard = false;   // got the timers from the phone in this run

    function load() {
        var v = Application.Storage.getValue("timers");
        list = (v instanceof Lang.Array) ? v : [];
    }

    function save() {
        Application.Storage.setValue("timers", list);
    }

    function now() {
        return Time.now().value();
    }

    function hello() {
        send({ "t" => "hello" });
    }

    // Debug builds (simulator screenshots) never talk to a phone: the
    // simulator would stop on a "no data connection" dialog.
    (:debug)
    function send(msg) {
    }

    (:release)
    function send(msg) {
        if (Communications has :transmit) {
            Communications.transmit(msg, null, new PhoneListener());
        }
    }

    // Stops a timer here and on the phone.
    function cancel(id) {
        remove(id);
        send({ "t" => "cancel", "id" => id });
    }

    function remove(id) {
        var keep = [];
        for (var i = 0; i < list.size(); i++) {
            if (list[i][0] != id) {
                keep.add(list[i]);
            }
        }
        list = keep;
        save();
    }

    function receive(data) {
        if (!(data instanceof Lang.Dictionary)) {
            return;
        }
        var t = data["t"];
        var timers = data["timers"];
        if (t == null || !t.equals("timers") || !(timers instanceof Lang.Array)) {
            return;
        }
        var t0 = now();
        var next = [];
        for (var i = 0; i < timers.size(); i++) {
            var x = timers[i];
            if (x instanceof Lang.Array && x.size() >= 3) {
                var old = find(x[0]);
                next.add([x[0], x[1].toString(), x[2], old != null && old[2] == x[2] && old[3]]);
            }
        }
        // The phone forgets a timer once it has rung; keep finished ones here
        // until they are dismissed on the watch.
        for (var i = 0; i < list.size(); i++) {
            var o = list[i];
            if (o[2] <= t0 && !inList(next, o[0])) {
                next.add(o);
            }
        }
        list = sorted(next);
        heard = true;
        save();
        WatchUi.requestUpdate();
    }

    function find(id) {
        for (var i = 0; i < list.size(); i++) {
            if (list[i][0] == id) {
                return list[i];
            }
        }
        return null;
    }

    function inList(l, id) {
        for (var i = 0; i < l.size(); i++) {
            if (l[i][0] == id) {
                return true;
            }
        }
        return false;
    }

    // soonest first
    function sorted(l) {
        for (var i = 1; i < l.size(); i++) {
            var k = l[i];
            var j = i - 1;
            while (j >= 0 && l[j][2] > k[2]) {
                l[j + 1] = l[j];
                j--;
            }
            l[j + 1] = k;
        }
        return l;
    }

    // "4:05" or "1:02:30"
    function clock(s) {
        if (s < 0) {
            s = 0;
        }
        var h = s / 3600;
        var m = (s / 60) % 60;
        var ss = s % 60;
        if (h > 0) {
            return h.toString() + ":" + m.format("%02d") + ":" + ss.format("%02d");
        }
        return m.toString() + ":" + ss.format("%02d");
    }
}

class PhoneListener extends Communications.ConnectionListener {

    function initialize() {
        ConnectionListener.initialize();
    }

    function onComplete() {
    }

    function onError() {
    }
}
