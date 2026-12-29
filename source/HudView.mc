import Toybox.Attention;
import Toybox.Graphics;
import Toybox.Lang;
import Toybox.Math;
import Toybox.Timer;
import Toybox.WatchUi;

//! Koordinaten gelten für 260 x 260 und werden mit _s skaliert.
//! Alle Farben stammen aus der 64-Farben-Palette des MIP-Displays.
class HudView extends WatchUi.View {
    // Icons
    private const HUNGER = 0xAA5500;
    private const THIRST = 0x0055FF;
    private const HEART = 0xFF0000;
    private const HEALTH = 0x55FF55;
    // Alle Füllstände im Ring
    private const LEVEL = 0x55AAFF;
    private const SEARCH = 0xFFAA00;
    private const CAUTION = 0xFFFF00;
    private const WARN = 0xFF0000;
    private const ACCENT = 0x55FFFF;
    private const FRAME = 0x00AAAA;
    private const TRACK = 0x555555;
    private const MUTED = 0xAAAAAA;

    // Hunger, Durst, Gesundheit: ab hier abwärts gelb bzw. rot
    private const CAUTION_AT = 50;
    private const WARN_AT = 30;
    private const HR_MIN = 40;
    private const HR_MAX = 230;

    // Helligkeit des Displays bei LIVE, 0.0 bis 1.0
    private const LIVE_LIGHT = 0.3;

    private const RING_R = 121;
    private const RING_W = 11;
    private const SPAN = 80;      // Grad pro Ringteil
    private const SEGMENTS = 10;  // Segmente pro Ringteil

    private var _data as TelemetryData;
    private var _receiver as BleReceiver;
    private var _timer as Timer.Timer = new Timer.Timer();
    private var _s as Float = 1.0;
    private var _lightOn as Boolean = false;
    private var _fontName as FontType = Graphics.FONT_TINY;
    private var _fontNameSmall as FontType = Graphics.FONT_XTINY;
    private var _fontValue as FontType = Graphics.FONT_TINY;
    private var _fontText as FontType = Graphics.FONT_XTINY;

    function initialize(data as TelemetryData, receiver as BleReceiver) {
        View.initialize();
        _data = data;
        _receiver = receiver;
    }

    function onLayout(dc as Dc) as Void {
        _s = dc.getWidth() / 260.0;
        _fontName = font(25, Graphics.FONT_TINY);
        _fontNameSmall = font(19, Graphics.FONT_XTINY);
        _fontValue = font(24, Graphics.FONT_TINY);
        _fontText = font(17, Graphics.FONT_XTINY);
    }

    private function font(size as Number, fallback as FontType) as FontType {
        var f = Graphics.getVectorFont({:face => "RobotoCondensedBold", :size => px(size)});
        return f == null ? fallback : f;
    }

    private function px(v as Numeric) as Number {
        return Math.round(v * _s).toNumber();
    }

    function onShow() as Void {
        _timer.start(method(:onTick), 1000, true);
    }

    function onHide() as Void {
        _timer.stop();
    }

    function onTick() as Void {
        _receiver.keepAlive();
        updateLight();
        WatchUi.requestUpdate();
    }

    //! Hält das Display beleuchtet, solange Spielwerte ankommen. Die Uhr schaltet
    //! das Licht nach ihrer eigenen Zeit ab, deshalb jede Sekunde neu.
    private function updateLight() as Void {
        var live = _data.isLive() && _data.inGame;
        if (live) {
            Attention.backlight(LIVE_LIGHT);
        } else if (_lightOn) {
            Attention.backlight(false);
        }
        _lightOn = live;
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        dc.setAntiAlias(true);

        // Winkel: 0 = rechts, gegen den Uhrzeigersinn. Jeder Teil füllt sich nach oben.
        var on = _data.isLive() && _data.inGame;
        var hunger = _data.hunger();
        var thirst = _data.thirst();
        var health = _data.health();
        var hr = _data.heartRate();

        drawQuarter(dc, 175, -1, hunger, vitalColor(hunger, LEVEL, on));
        drawQuarter(dc, 265, -1, thirst, vitalColor(thirst, LEVEL, on));
        drawQuarter(dc, 5, 1, heartPercent(hr), on ? LEVEL : MUTED);
        drawQuarter(dc, 275, 1, health, vitalColor(health, LEVEL, on));

        drawHeader(dc, on);
        drawBadges(dc);

        drawVital(dc, 50, 112, :hunger, hunger, on ? HUNGER : MUTED, vitalColor(hunger, Graphics.COLOR_WHITE, on));
        drawVital(dc, 50, 164, :thirst, thirst, on ? THIRST : MUTED, vitalColor(thirst, Graphics.COLOR_WHITE, on));
        drawVital(dc, 210, 112, :heart, hr, on ? HEART : MUTED, on ? Graphics.COLOR_WHITE : MUTED);
        drawVital(dc, 210, 164, :health, health, on ? HEALTH : MUTED, vitalColor(health, Graphics.COLOR_WHITE, on));

        drawStatus(dc);
    }

    //! Farbe für Zahl und Füllstand: normal, gelb, rot oder ohne Signal grau
    private function vitalColor(value as Number?, normal as Number, on as Boolean) as Number {
        if (!on) {
            return MUTED;
        }
        if (value == null || value > CAUTION_AT) {
            return normal;
        }
        return value > WARN_AT ? CAUTION : WARN;
    }

    private function heartPercent(hr as Number?) as Number? {
        if (hr == null) {
            return null;
        }
        var p = (hr - HR_MIN) * 100 / (HR_MAX - HR_MIN);
        return p < 0 ? 0 : (p > 100 ? 100 : p);
    }

    //! Ein Viertel des Rings. dir = 1 gegen, -1 im Uhrzeigersinn.
    private function drawQuarter(dc as Dc, start as Number, dir as Number, percent as Number?, color as Number) as Void {
        var c = px(130);
        var r = px(RING_R);
        var way = dir > 0 ? Graphics.ARC_COUNTER_CLOCKWISE : Graphics.ARC_CLOCKWISE;
        dc.setPenWidth(px(RING_W));
        dc.setColor(TRACK, Graphics.COLOR_TRANSPARENT);
        dc.drawArc(c, c, r, way, start, start + dir * SPAN);
        if (percent != null && percent > 0) {
            dc.setColor(color, Graphics.COLOR_TRANSPARENT);
            dc.drawArc(c, c, r, way, start, start + dir * SPAN * percent / 100.0);
        }

        // Trennfugen
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(px(2));
        for (var i = 1; i < SEGMENTS; i++) {
            var a = Math.toRadians(start + dir * SPAN * i / SEGMENTS);
            var cos = Math.cos(a);
            var sin = Math.sin(a);
            dc.drawLine(c + px(113) * cos, c - px(113) * sin, c + px(129) * cos, c - px(129) * sin);
        }

        // Feine Innenlinie in der Farbe des Füllstands
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawArc(c, c, px(111), way, start, start + dir * SPAN);
    }

    private function drawHeader(dc as Dc, on as Boolean) as Void {
        var cx = px(130);
        var name = _data.playerName();
        var location = _data.location();
        name = name == null ? "---" : name.toUpper();
        location = location == null ? "---" : location.toUpper();

        var f = _fontName;
        if (dc.getTextWidthInPixels(name, f) > px(150)) {
            f = _fontNameSmall;
        }
        dc.setColor(on ? Graphics.COLOR_WHITE : MUTED, Graphics.COLOR_TRANSPARENT);
        centered(dc, cx, px(46), f, fit(dc, name, f, px(150)));

        dc.setColor(on ? ACCENT : MUTED, Graphics.COLOR_TRANSPARENT);
        centered(dc, cx, px(69), _fontText, fit(dc, location, _fontText, px(168)));

        // Trennlinie mit Raute
        dc.setColor(FRAME, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(1);
        dc.drawLine(px(70), px(84), px(122), px(84));
        dc.drawLine(px(138), px(84), px(190), px(84));
        polygon(dc, 130, 84, [[0, -4], [4, 0], [0, 4], [-4, 0]]);
    }

    private function fit(dc as Dc, text as String, f as FontType, width as Number) as String {
        if (dc.getTextWidthInPixels(text, f) <= width) {
            return text;
        }
        var n = text.length();
        while (n > 1 && dc.getTextWidthInPixels(text.substring(0, n) + "...", f) > width) {
            n--;
        }
        return text.substring(0, n) + "...";
    }

    private function centered(dc as Dc, x as Number, y as Number, f as FontType, text as String) as Void {
        dc.drawText(x, y, f, text, Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
    }

    //! Vier leere Badges. Inhalte später in drawBadgeContent() zeichnen.
    private function drawBadges(dc as Dc) as Void {
        for (var i = 0; i < 4; i++) {
            var x = 106 + (i % 2) * 48;
            var y = 117 + (i / 2) * 48;
            drawBadgeFrame(dc, x, y);
            drawBadgeContent(dc, i, x, y);
        }
    }

    private function drawBadgeFrame(dc as Dc, x as Number, y as Number) as Void {
        var h = 20;
        var k = 7;
        var pts = [[-h + k, -h], [h, -h], [h, h - k], [h - k, h], [-h, h], [-h, -h + k]];
        dc.setColor(0x005555, Graphics.COLOR_TRANSPARENT);
        polygon(dc, x, y, pts);
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        polygon(dc, x, y, [[-h + k + 1, -h + 2], [h - 2, -h + 2], [h - 2, h - k - 1], [h - k - 1, h - 2], [-h + 2, h - 2], [-h + 2, -h + k + 1]]);

        // Helle Ecken
        dc.setColor(ACCENT, Graphics.COLOR_TRANSPARENT);
        dc.setPenWidth(px(2));
        line(dc, x + h - 10, y - h, x + h, y - h);
        line(dc, x + h, y - h, x + h, y - h + 10);
        line(dc, x - h, y + h - 10, x - h, y + h);
        line(dc, x - h, y + h, x - h + 10, y + h);
    }

    //! Platzhalter: index 0-3 = oben links, oben rechts, unten links, unten rechts.
    private function drawBadgeContent(dc as Dc, index as Number, x as Number, y as Number) as Void {
    }

    private function drawVital(dc as Dc, x as Number, y as Number, icon as Symbol, value as Number?, iconColor as Number, textColor as Number) as Void {
        dc.setColor(iconColor, Graphics.COLOR_TRANSPARENT);
        drawIcon(dc, x, y - 11, icon);
        dc.setColor(textColor, Graphics.COLOR_TRANSPARENT);
        centered(dc, px(x), px(y + 10), _fontValue, value == null ? "--" : value.toString());
    }

    private function drawIcon(dc as Dc, x as Number, y as Number, icon as Symbol) as Void {
        if (icon == :hunger) {
            // Gabel und Messer
            dc.setPenWidth(px(2));
            line(dc, x - 4, y - 7, x - 4, y + 7);
            line(dc, x - 7, y - 7, x - 7, y - 2);
            line(dc, x - 1, y - 7, x - 1, y - 2);
            line(dc, x - 7, y - 2, x - 1, y - 2);
            line(dc, x + 5, y, x + 5, y + 7);
            polygon(dc, x, y, [[4, -8], [8, -4], [8, 2], [4, 2]]);
        } else if (icon == :thirst) {
            polygon(dc, x, y, [[0, -9], [5, 0], [-5, 0]]);
            dc.fillCircle(px(x), px(y + 2), px(5));
        } else if (icon == :heart) {
            dc.fillCircle(px(x - 4), px(y - 3), px(4));
            dc.fillCircle(px(x + 4), px(y - 3), px(4));
            polygon(dc, x, y, [[-8, -1], [0, -4], [8, -1], [0, 8]]);
        } else {
            dc.fillRectangle(px(x - 2), px(y - 7), px(5), px(15));
            dc.fillRectangle(px(x - 7), px(y - 2), px(15), px(5));
        }
    }

    private function line(dc as Dc, x1 as Number, y1 as Number, x2 as Number, y2 as Number) as Void {
        dc.drawLine(px(x1), px(y1), px(x2), px(y2));
    }

    private function polygon(dc as Dc, x as Number, y as Number, pts as Array<Array<Number> >) as Void {
        var out = [] as Array<Point2D>;
        for (var i = 0; i < pts.size(); i++) {
            out.add([px(x + pts[i][0]), px(y + pts[i][1])] as Point2D);
        }
        dc.fillPolygon(out);
    }

    private function drawStatus(dc as Dc) as Void {
        var text;
        var color = SEARCH;
        var v1 = _data.v1Counter;
        if (!_receiver.available) {
            text = "BLE AUS";
            color = WARN;
        } else if (!_data.isLive()) {
            text = _data.age() == null ? "SUCHE PC" : "KEIN SIGNAL";
        } else if (!_data.inGame) {
            text = "NICHT IM SPIEL";
        } else if (v1 != null) {
            text = "V1 #" + v1;
        } else {
            text = "LIVE";
            color = HEALTH;
        }
        var w = dc.getTextWidthInPixels(text, _fontText);
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(px(130) - w / 2 - px(4), px(211), px(3));
        centered(dc, px(134), px(211), _fontText, text);
    }
}
