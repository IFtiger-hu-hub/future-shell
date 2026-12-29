pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// Shared low-overhead data service for Dock widgets (Clock, Weather, Calendar):
//   - Unified clock tick (1s only while popup/seconds/timer active; minute-aligned when idle!)
//   - Persistent countdown timer & 100ms stopwatch
//   - Zero-key Open-Meteo weather + IP auto-location + geocoding city search + disk JSON cache
//   - Offline 1900-2100 Chinese Lunar Calendar (农历干支、月份、初一~三十、24节气、常见节日)
//   - Mainland China statutory holidays & makeup workdays (内置 2025–2027 国务院安排 + 远年自动缓存拉取)
Singleton {
    id: root

    // ─────────────── 1. Unified Clock, Countdown & Stopwatch ───────────────
    property var now: new Date()
    property bool detailClockOpen: false

    // Countdown timer state
    property int timerTotalSec: 25 * 60
    property int timerRemainSec: 25 * 60
    property bool timerRunning: false
    property bool timerFinishedPulse: false

    // Stopwatch state (milliseconds)
    property bool stopwatchRunning: false
    property int stopwatchElapsedMs: 0
    property double _swLastEpoch: 0
    property var stopwatchLaps: []

    readonly property bool monoAvailable: Qt.fontFamilies().indexOf("JetBrainsMonoNL NFM") >= 0
    readonly property string monoFont: monoAvailable ? "JetBrainsMonoNL NFM" : Theme.uiFont
    readonly property var weekdayNames: ["周日", "周一", "周二", "周三", "周四", "周五", "周六"]

    readonly property string hhmm: Qt.formatTime(now, "HH:mm")
    readonly property string hh: Qt.formatTime(now, "HH")
    readonly property string mm: Qt.formatTime(now, "mm")
    readonly property string ss: Qt.formatTime(now, "ss")
    readonly property string weekdayText: weekdayNames[now.getDay()] || ""
    readonly property string periodText: {
        const h = now.getHours();
        if (h < 6) return "凌晨";
        if (h < 12) return "上午";
        if (h < 14) return "中午";
        if (h < 18) return "下午";
        return "晚上";
    }

    // Only tick every 1s when seconds/countdown are needed; otherwise sleep until exact minute boundary!
    readonly property bool needSecondTick: detailClockOpen || timerRunning

    Timer {
        id: secondTimer
        interval: 1000
        running: root.needSecondTick
        repeat: true
        onTriggered: {
            root.now = new Date();
            if (root.timerRunning) {
                if (root.timerRemainSec > 1) {
                    root.timerRemainSec -= 1;
                } else {
                    root.timerRemainSec = 0;
                    root.timerRunning = false;
                    root.timerFinishedPulse = true;
                    Config.toast("倒计时结束");
                }
            }
        }
    }

    Timer {
        id: minuteTimer
        running: !root.needSecondTick
        repeat: false
        interval: Math.max(250, 60000 - (root.now.getSeconds() * 1000 + root.now.getMilliseconds()) + 40)
        onTriggered: {
            root.now = new Date();
            minuteTimer.interval = Math.max(250, 60000 - (root.now.getSeconds() * 1000 + root.now.getMilliseconds()) + 40);
            minuteTimer.restart();
        }
    }

    Timer {
        id: stopwatchTimer
        interval: 90
        running: root.stopwatchRunning
        repeat: true
        onTriggered: {
            const cur = Date.now();
            if (root._swLastEpoch > 0)
                root.stopwatchElapsedMs += Math.max(0, cur - root._swLastEpoch);
            root._swLastEpoch = cur;
        }
    }

    function setTimerPreset(minutes) {
        const sec = Math.max(60, Math.round(minutes * 60));
        timerRunning = false;
        timerFinishedPulse = false;
        timerTotalSec = sec;
        timerRemainSec = sec;
    }

    function adjustTimerMinutes(deltaMin) {
        const next = Math.max(60, Math.min(180 * 60, timerTotalSec + Math.round(deltaMin * 60)));
        timerTotalSec = next;
        if (!timerRunning)
            timerRemainSec = next;
        else
            timerRemainSec = Math.max(1, Math.min(next, timerRemainSec + Math.round(deltaMin * 60)));
        timerFinishedPulse = false;
    }

    function toggleTimer() {
        timerFinishedPulse = false;
        if (timerRemainSec <= 0)
            timerRemainSec = timerTotalSec;
        timerRunning = !timerRunning;
    }

    function resetTimer() {
        timerRunning = false;
        timerFinishedPulse = false;
        timerRemainSec = timerTotalSec;
    }

    function toggleStopwatch() {
        if (stopwatchRunning) {
            const cur = Date.now();
            if (_swLastEpoch > 0)
                stopwatchElapsedMs += Math.max(0, cur - _swLastEpoch);
            stopwatchRunning = false;
            _swLastEpoch = 0;
        } else {
            _swLastEpoch = Date.now();
            stopwatchRunning = true;
        }
    }

    function lapStopwatch() {
        if (stopwatchElapsedMs <= 0)
            return;
        const next = stopwatchLaps.slice(0, 19);
        next.unshift(stopwatchElapsedMs);
        stopwatchLaps = next;
    }

    function resetStopwatch() {
        stopwatchRunning = false;
        _swLastEpoch = 0;
        stopwatchElapsedMs = 0;
        stopwatchLaps = [];
    }

    function formatDurationSec(sec) {
        const s = Math.max(0, Math.floor(sec));
        const h = Math.floor(s / 3600);
        const m = Math.floor((s % 3600) / 60);
        const r = s % 60;
        const pad = n => (n < 10 ? "0" + n : String(n));
        return h > 0 ? (pad(h) + ":" + pad(m) + ":" + pad(r)) : (pad(m) + ":" + pad(r));
    }

    function formatStopwatch(ms) {
        const total = Math.max(0, Math.floor(ms));
        const m = Math.floor(total / 60000);
        const s = Math.floor((total % 60000) / 1000);
        const d = Math.floor((total % 1000) / 100);
        const pad = n => (n < 10 ? "0" + n : String(n));
        return pad(m) + ":" + pad(s) + "." + d;
    }

    function worldTimeText(utcOffsetHours) {
        const utcMs = now.getTime() + now.getTimezoneOffset() * 60000;
        const target = new Date(utcMs + utcOffsetHours * 3600000);
        return Qt.formatTime(target, "HH:mm");
    }

    // ─────────────── 2. Chinese Lunar Calendar & 24 Solar Terms (1900–2100) ───────────────
    readonly property var _lunarTable: [
        0x04bd8,0x04ae0,0x0a570,0x054d5,0x0d260,0x0d950,0x16554,0x056a0,0x09ad0,0x055d2,
        0x04ae0,0x0a5b6,0x0a4d0,0x0d250,0x1d255,0x0b540,0x0d6a0,0x0ada2,0x095b0,0x14977,
        0x04970,0x0a4b0,0x0b4b5,0x06a50,0x06d40,0x1ab54,0x02b60,0x09570,0x052f2,0x04970,
        0x06566,0x0d4a0,0x0ea50,0x06e95,0x05ad0,0x02b60,0x186e3,0x092e0,0x1c8d7,0x0c950,
        0x0d4a0,0x1d8a6,0x0b550,0x056a0,0x1a5b4,0x025d0,0x092d0,0x0d2b2,0x0a950,0x0b557,
        0x06ca0,0x0b550,0x15355,0x04da0,0x0a5b0,0x14573,0x052b0,0x0a9a8,0x0e950,0x06aa0,
        0x0aea6,0x0ab50,0x04b60,0x0aae4,0x0a570,0x05260,0x0f263,0x0d950,0x05b57,0x056a0,
        0x096d0,0x04dd5,0x04ad0,0x0a4d0,0x0d4d4,0x0d250,0x0d558,0x0b540,0x0b6a0,0x195a6,
        0x095b0,0x049b0,0x0a974,0x0a4b0,0x0b27a,0x06a50,0x06d40,0x0af46,0x0ab60,0x09570,
        0x04af5,0x04970,0x064b0,0x074a3,0x0ea50,0x06b58,0x05ac0,0x0ab60,0x096d5,0x092e0,
        0x0c960,0x0d954,0x0d4a0,0x0da50,0x07552,0x056a0,0x0abb7,0x025d0,0x092d0,0x0cab5,
        0x0a950,0x0b4a0,0x0baa4,0x0ad50,0x055d9,0x04ba0,0x0a5b0,0x15176,0x052b0,0x0a930,
        0x07954,0x06aa0,0x0ad50,0x05b52,0x04b60,0x0a6e6,0x0a4e0,0x0d260,0x0ea65,0x0d530,
        0x05aa0,0x076a3,0x096d0,0x04afb,0x04ad0,0x0a4d0,0x1d0b6,0x0d250,0x0d520,0x0dd45,
        0x0b5a0,0x056d0,0x055b2,0x049b0,0x0a577,0x0a4b0,0x0aa50,0x1b255,0x06d20,0x0ada0,
        0x14b63,0x09370,0x049f8,0x04970,0x064b0,0x168a6,0x0ea50,0x06b20,0x1a6c4,0x0aae0,
        0x092e0,0x0d2e3,0x0c960,0x0d557,0x0d4a0,0x0da50,0x05d55,0x056a0,0x0a6d0,0x055d4,
        0x052d0,0x0a9b8,0x0a950,0x0b4a0,0x0b6a6,0x0ad50,0x055a0,0x0aba4,0x0a5b0,0x052b0,
        0x0b273,0x06930,0x07337,0x06aa0,0x0ad50,0x14b55,0x04b60,0x0a570,0x054e4,0x0d160,
        0x0e968,0x0d520,0x0daa0,0x16aa6,0x056d0,0x04ae0,0x0a9d4,0x0a2d0,0x0d150,0x0f252,
        0x0d520
    ]
    readonly property var _gan: ["甲", "乙", "丙", "丁", "戊", "己", "庚", "辛", "壬", "癸"]
    readonly property var _zhi: ["子", "丑", "寅", "卯", "辰", "巳", "午", "未", "申", "酉", "戌", "亥"]
    readonly property var _zodiac: ["鼠", "牛", "虎", "兔", "龙", "蛇", "马", "羊", "猴", "鸡", "狗", "猪"]
    readonly property var _lunarMonths: ["正", "二", "三", "四", "五", "六", "七", "八", "九", "十", "冬", "腊"]
    readonly property var _lunarDays: [
        "初一","初二","初三","初四","初五","初六","初七","初八","初九","初十",
        "十一","十二","十三","十四","十五","十六","十七","十八","十九","二十",
        "廿一","廿二","廿三","廿四","廿五","廿六","廿七","廿八","廿九","三十"
    ]
    readonly property var _solarTerms: [
        "小寒","大寒","立春","雨水","惊蛰","春分","清明","谷雨","立夏","小满","芒种","夏至",
        "小暑","大暑","立秋","处暑","白露","秋分","寒露","霜降","立冬","小雪","大雪","冬至"
    ]
    readonly property var _termInfo: [
        0,21208,42467,63836,85337,107014,128867,150921,173149,195551,218072,240693,
        263343,285989,308563,331033,353350,375494,397447,419210,440795,462224,483532,504758
    ]

    function _lYearDays(y) {
        let sum = 348;
        const info = root._lunarTable[y - 1900];
        for (let i = 0x8000; i > 0x8; i >>= 1)
            sum += (info & i) ? 1 : 0;
        return sum + root._leapDays(y);
    }
    function _leapMonth(y) { return root._lunarTable[y - 1900] & 0xf; }
    function _leapDays(y) {
        if (root._leapMonth(y))
            return (root._lunarTable[y - 1900] & 0x10000) ? 30 : 29;
        return 0;
    }
    function _monthDays(y, m) {
        return (root._lunarTable[y - 1900] & (0x10000 >> m)) ? 30 : 29;
    }
    function _solarTermOn(y, m, d) {
        if (y < 1901 || y > 2099)
            return "";
        for (let k = 0; k < 2; k++) {
            const idx = (m - 1) * 2 + k;
            const ms = 31556925974.7 * (y - 1900) + root._termInfo[idx] * 60000 + Date.UTC(1900, 0, 6, 2, 5);
            const dt = new Date(ms);
            if (dt.getUTCFullYear() === y && (dt.getUTCMonth() + 1) === m && dt.getUTCDate() === d)
                return root._solarTerms[idx];
        }
        return "";
    }

    // ─────────────── 2b. Mainland China Statutory Holidays & Workday Adjustments ───────────────
    property var remoteHolidays: ({})
    property int holidayDataRevision: 0
    property var _holidayFetchingYears: ({})
    property var _holidayFailedYears: ({})

    readonly property string holidayCachePath: stateDir + "/holidays.json"

    // Official State Council schedules (国务院办公厅关于部分节假日安排的通知)
    // Entry format: "YYYY-MM-DD": { n: "节日名", o: true (休) | false (班) }
    readonly property var _builtinHolidays: ({
        // 2025 (国办发明电〔2024〕12号)
        "2025-01-01": { n: "元旦", o: true },
        "2025-01-26": { n: "春节", o: false },
        "2025-01-28": { n: "除夕", o: true },
        "2025-01-29": { n: "春节", o: true },
        "2025-01-30": { n: "春节", o: true },
        "2025-01-31": { n: "春节", o: true },
        "2025-02-01": { n: "春节", o: true },
        "2025-02-02": { n: "春节", o: true },
        "2025-02-03": { n: "春节", o: true },
        "2025-02-04": { n: "春节", o: true },
        "2025-02-08": { n: "春节", o: false },
        "2025-04-04": { n: "清明节", o: true },
        "2025-04-05": { n: "清明节", o: true },
        "2025-04-06": { n: "清明节", o: true },
        "2025-04-27": { n: "劳动节", o: false },
        "2025-05-01": { n: "劳动节", o: true },
        "2025-05-02": { n: "劳动节", o: true },
        "2025-05-03": { n: "劳动节", o: true },
        "2025-05-04": { n: "劳动节", o: true },
        "2025-05-05": { n: "劳动节", o: true },
        "2025-05-31": { n: "端午节", o: true },
        "2025-06-01": { n: "端午节", o: true },
        "2025-06-02": { n: "端午节", o: true },
        "2025-09-28": { n: "国庆节", o: false },
        "2025-10-01": { n: "国庆节", o: true },
        "2025-10-02": { n: "国庆节", o: true },
        "2025-10-03": { n: "国庆节", o: true },
        "2025-10-04": { n: "国庆节", o: true },
        "2025-10-05": { n: "国庆节", o: true },
        "2025-10-06": { n: "中秋节", o: true },
        "2025-10-07": { n: "国庆节", o: true },
        "2025-10-08": { n: "国庆节", o: true },
        "2025-10-11": { n: "国庆节", o: false },

        // 2026 (国办发明电〔2025〕7号)
        "2026-01-01": { n: "元旦", o: true },
        "2026-01-02": { n: "元旦", o: true },
        "2026-01-03": { n: "元旦", o: true },
        "2026-01-04": { n: "元旦", o: false },
        "2026-02-14": { n: "春节", o: false },
        "2026-02-15": { n: "春节", o: true },
        "2026-02-16": { n: "除夕", o: true },
        "2026-02-17": { n: "春节", o: true },
        "2026-02-18": { n: "春节", o: true },
        "2026-02-19": { n: "春节", o: true },
        "2026-02-20": { n: "春节", o: true },
        "2026-02-21": { n: "春节", o: true },
        "2026-02-22": { n: "春节", o: true },
        "2026-02-23": { n: "春节", o: true },
        "2026-02-28": { n: "春节", o: false },
        "2026-04-04": { n: "清明节", o: true },
        "2026-04-05": { n: "清明节", o: true },
        "2026-04-06": { n: "清明节", o: true },
        "2026-05-01": { n: "劳动节", o: true },
        "2026-05-02": { n: "劳动节", o: true },
        "2026-05-03": { n: "劳动节", o: true },
        "2026-05-04": { n: "劳动节", o: true },
        "2026-05-05": { n: "劳动节", o: true },
        "2026-05-09": { n: "劳动节", o: false },
        "2026-06-19": { n: "端午节", o: true },
        "2026-06-20": { n: "端午节", o: true },
        "2026-06-21": { n: "端午节", o: true },
        "2026-09-20": { n: "国庆节", o: false },
        "2026-09-25": { n: "中秋节", o: true },
        "2026-09-26": { n: "中秋节", o: true },
        "2026-09-27": { n: "中秋节", o: true },
        "2026-10-01": { n: "国庆节", o: true },
        "2026-10-02": { n: "国庆节", o: true },
        "2026-10-03": { n: "国庆节", o: true },
        "2026-10-04": { n: "国庆节", o: true },
        "2026-10-05": { n: "国庆节", o: true },
        "2026-10-06": { n: "国庆节", o: true },
        "2026-10-07": { n: "国庆节", o: true },
        "2026-10-10": { n: "国庆节", o: false },

        // 2027 (国务院办公厅 2027 年部分节假日安排)
        "2027-01-01": { n: "元旦", o: true },
        "2027-01-02": { n: "元旦", o: true },
        "2027-01-03": { n: "元旦", o: true },
        "2027-01-31": { n: "春节", o: false },
        "2027-02-05": { n: "除夕", o: true },
        "2027-02-06": { n: "春节", o: true },
        "2027-02-07": { n: "春节", o: true },
        "2027-02-08": { n: "春节", o: true },
        "2027-02-09": { n: "春节", o: true },
        "2027-02-10": { n: "春节", o: true },
        "2027-02-11": { n: "春节", o: true },
        "2027-02-12": { n: "春节", o: true },
        "2027-02-13": { n: "春节", o: true },
        "2027-02-14": { n: "春节", o: false },
        "2027-04-03": { n: "清明节", o: true },
        "2027-04-04": { n: "清明节", o: true },
        "2027-04-05": { n: "清明节", o: true },
        "2027-05-01": { n: "劳动节", o: true },
        "2027-05-02": { n: "劳动节", o: true },
        "2027-05-03": { n: "劳动节", o: true },
        "2027-05-04": { n: "劳动节", o: true },
        "2027-05-05": { n: "劳动节", o: true },
        "2027-05-08": { n: "劳动节", o: false },
        "2027-06-09": { n: "端午节", o: true },
        "2027-09-15": { n: "中秋节", o: true },
        "2027-09-26": { n: "国庆节", o: false },
        "2027-10-01": { n: "国庆节", o: true },
        "2027-10-02": { n: "国庆节", o: true },
        "2027-10-03": { n: "国庆节", o: true },
        "2027-10-04": { n: "国庆节", o: true },
        "2027-10-05": { n: "国庆节", o: true },
        "2027-10-06": { n: "国庆节", o: true },
        "2027-10-07": { n: "国庆节", o: true },
        "2027-10-09": { n: "国庆节", o: false }
    })

    readonly property var _builtinHolidayYears: ({ "2025": true, "2026": true, "2027": true })

    function _dateKey(y, m, d) {
        const mm = m < 10 ? "0" + m : String(m);
        const dd = d < 10 ? "0" + d : String(d);
        return y + "-" + mm + "-" + dd;
    }

    function holidayForDate(dateObj) {
        // Touch revision so QML bindings refresh after remote fetch / cache load
        const _rev = root.holidayDataRevision;
        if (!dateObj)
            return null;
        const key = root._dateKey(dateObj.getFullYear(), dateObj.getMonth() + 1, dateObj.getDate());
        const remote = root.remoteHolidays ? root.remoteHolidays[key] : null;
        if (remote)
            return { name: String(remote.n || ""), isOffDay: remote.o === true };
        const local = root._builtinHolidays[key];
        if (local)
            return { name: String(local.n || ""), isOffDay: local.o === true };
        return null;
    }

    readonly property string _holidayFetchPy:
        "import json, os, sys, urllib.request\n"
        + "cache_path, year = sys.argv[1], sys.argv[2]\n"
        + "urls = [\n"
        + "    f'https://cdn.jsdelivr.net/gh/NateScarlet/holiday-cn@master/{year}.json',\n"
        + "    f'https://raw.githubusercontent.com/NateScarlet/holiday-cn/master/{year}.json'\n"
        + "]\n"
        + "data = None\n"
        + "for u in urls:\n"
        + "    try:\n"
        + "        req = urllib.request.Request(u, headers={'User-Agent': 'FutureShell/1.0'})\n"
        + "        with urllib.request.urlopen(req, timeout=5.5) as r:\n"
        + "            data = json.loads(r.read().decode('utf-8', 'replace'))\n"
        + "            if isinstance(data, dict) and data.get('days'):\n"
        + "                break\n"
        + "    except Exception:\n"
        + "        data = None\n"
        + "if not data or not data.get('days'):\n"
        + "    raise SystemExit(1)\n"
        + "existing = {}\n"
        + "if os.path.exists(cache_path):\n"
        + "    try:\n"
        + "        with open(cache_path, 'r', encoding='utf-8') as f:\n"
        + "            obj = json.load(f)\n"
        + "            if isinstance(obj, dict):\n"
        + "                existing = obj\n"
        + "    except Exception:\n"
        + "        existing = {}\n"
        + "year_map = {}\n"
        + "for it in data['days']:\n"
        + "    dt = str(it.get('date') or '')\n"
        + "    if dt:\n"
        + "        year_map[dt] = {'n': str(it.get('name') or ''), 'o': bool(it.get('isOffDay'))}\n"
        + "existing[year] = year_map\n"
        + "os.makedirs(os.path.dirname(cache_path), exist_ok=True)\n"
        + "tmp = cache_path + '.tmp'\n"
        + "with open(tmp, 'w', encoding='utf-8') as f:\n"
        + "    json.dump(existing, f, ensure_ascii=False)\n"
        + "os.replace(tmp, cache_path)\n"
        + "print(json.dumps({'year': year, 'days': year_map}, ensure_ascii=False))\n"

    function _mergeHolidayYearMap(yearMap) {
        if (!yearMap || typeof yearMap !== "object")
            return;
        const next = Object.assign({}, root.remoteHolidays);
        for (const k in yearMap) {
            if (Object.prototype.hasOwnProperty.call(yearMap, k))
                next[k] = yearMap[k];
        }
        root.remoteHolidays = next;
        root.holidayDataRevision += 1;
    }

    function ensureHolidaysForYear(year) {
        const y = Number(year);
        if (!y || y < 2007 || y > 2050)
            return;
        const yStr = String(y);
        if (root._builtinHolidayYears[yStr])
            return;
        if (root._holidayFetchingYears[yStr] || root._holidayFailedYears[yStr])
            return;
        // Skip if we already have cached entries for this year
        for (const k in root.remoteHolidays) {
            if (k.startsWith(yStr + "-"))
                return;
        }
        if (holidayFetchProc.running)
            return;
        const nextFetch = Object.assign({}, root._holidayFetchingYears);
        nextFetch[yStr] = true;
        root._holidayFetchingYears = nextFetch;
        holidayFetchProc.targetYear = yStr;
        holidayFetchProc.command = ["python3", "-c", root._holidayFetchPy, root.holidayCachePath, yStr];
        holidayFetchProc.running = true;
    }

    FileView {
        id: holidayCacheFile
        path: root.holidayCachePath
        printErrors: false
        onLoaded: {
            try {
                const raw = JSON.parse(this.text());
                if (raw && typeof raw === "object") {
                    const merged = {};
                    for (const y in raw) {
                        const ym = raw[y];
                        if (ym && typeof ym === "object") {
                            for (const dt in ym)
                                merged[dt] = ym[dt];
                        }
                    }
                    root.remoteHolidays = merged;
                    root.holidayDataRevision += 1;
                }
            } catch (e) {}
        }
    }

    Process {
        id: holidayFetchProc
        property string targetYear: ""
        stdout: StdioCollector {
            onStreamFinished: {
                const txt = this.text.trim();
                if (!txt)
                    return;
                try {
                    const payload = JSON.parse(txt);
                    if (payload && payload.days)
                        root._mergeHolidayYearMap(payload.days);
                } catch (e) {}
            }
        }
        onExited: code => {
            const yStr = holidayFetchProc.targetYear;
            const nextFetch = Object.assign({}, root._holidayFetchingYears);
            delete nextFetch[yStr];
            root._holidayFetchingYears = nextFetch;
            if (code !== 0 && yStr) {
                const nextFail = Object.assign({}, root._holidayFailedYears);
                nextFail[yStr] = true;
                root._holidayFailedYears = nextFail;
            }
        }
    }

    function _lunarRaw(y, m, d) {
        let offset = Math.floor((Date.UTC(y, m - 1, d) - Date.UTC(1900, 0, 31)) / 86400000);
        let ly = 1900;
        let temp = 0;
        for (; ly < 2101 && offset > 0; ly++) {
            temp = root._lYearDays(ly);
            offset -= temp;
        }
        if (offset < 0) {
            offset += temp;
            ly--;
        }
        const leap = root._leapMonth(ly);
        let isLeap = false;
        let lm = 1;
        for (; lm < 13 && offset > 0; lm++) {
            if (leap > 0 && lm === (leap + 1) && !isLeap) {
                --lm;
                isLeap = true;
                temp = root._leapDays(ly);
            } else {
                temp = root._monthDays(ly, lm);
            }
            if (isLeap && lm === (leap + 1))
                isLeap = false;
            offset -= temp;
        }
        if (offset === 0 && leap > 0 && lm === leap + 1) {
            if (isLeap) {
                isLeap = false;
            } else {
                isLeap = true;
                --lm;
            }
        }
        if (offset < 0) {
            offset += temp;
            --lm;
        }
        return { ly: ly, lm: lm, ld: offset + 1, isLeap: isLeap };
    }

    function lunarForDate(dateObj) {
        const y = dateObj.getFullYear();
        const m = dateObj.getMonth() + 1;
        const d = dateObj.getDate();
        if (y < 1901 || y > 2099) {
            return {
                monthText: m + "月",
                dayText: String(d),
                fullText: m + "月" + d + "日",
                yearGanZhi: "",
                badgeText: String(d),
                isHighlight: false,
                holidayName: "",
                isHolidayOff: false,
                isMakeupWork: false,
                holidayTag: ""
            };
        }

        const cur = root._lunarRaw(y, m, d);
        const ly = cur.ly;
        const lm = cur.lm;
        const ld = cur.ld;
        const isLeap = cur.isLeap;

        const mName = (isLeap ? "闰" : "") + (root._lunarMonths[lm - 1] || String(lm)) + "月";
        const dName = root._lunarDays[ld - 1] || String(ld);
        const gz = root._gan[(ly - 4) % 10] + root._zhi[(ly - 4) % 12] + root._zodiac[(ly - 4) % 12] + "年";

        // Detect 除夕 accurately (handles both 腊月廿九 & 腊月三十)
        let isChuXi = false;
        if (lm === 12 && !isLeap && ld >= 29) {
            const nxt = new Date(y, m - 1, d + 1);
            const nRaw = root._lunarRaw(nxt.getFullYear(), nxt.getMonth() + 1, nxt.getDate());
            isChuXi = (nRaw.lm === 1 && nRaw.ld === 1 && !nRaw.isLeap);
        }

        let fest = "";
        if (isChuXi) fest = "除夕";
        else if (lm === 1 && ld === 1 && !isLeap) fest = "春节";
        else if (lm === 1 && ld === 15 && !isLeap) fest = "元宵";
        else if (lm === 5 && ld === 5 && !isLeap) fest = "端午";
        else if (lm === 7 && ld === 7 && !isLeap) fest = "七夕";
        else if (lm === 8 && ld === 15 && !isLeap) fest = "中秋";
        else if (lm === 9 && ld === 9 && !isLeap) fest = "重阳";
        else if (lm === 12 && ld === 8 && !isLeap) fest = "腊八";
        else if (m === 1 && d === 1) fest = "元旦";
        else if (m === 3 && d === 8) fest = "妇女节";
        else if (m === 5 && d === 1) fest = "劳动节";
        else if (m === 5 && d === 4) fest = "青年节";
        else if (m === 6 && d === 1) fest = "儿童节";
        else if (m === 7 && d === 1) fest = "建党节";
        else if (m === 8 && d === 1) fest = "建军节";
        else if (m === 9 && d === 10) fest = "教师节";
        else if (m === 10 && d === 1) fest = "国庆";

        const term = root._solarTermOn(y, m, d);
        const holiday = root.holidayForDate(dateObj);
        const holidayName = holiday ? holiday.name : "";
        const isHolidayOff = holiday ? holiday.isOffDay === true : false;
        const isMakeupWork = holiday ? holiday.isOffDay === false : false;
        const holidayTag = holiday ? (isHolidayOff ? "休" : "班") : "";

        const badge = fest !== "" ? fest : (term !== "" ? term : (ld === 1 ? mName : dName));
        let full = mName + dName;
        if (fest !== "")
            full += " · " + fest;
        else if (term !== "")
            full += " · " + term;
        if (isHolidayOff && holidayName !== "" && holidayName.indexOf(fest) < 0 && fest !== "除夕")
            full += " · " + holidayName + "假期";
        else if (isMakeupWork)
            full += " · 调休补班";

        return {
            lunarYear: ly,
            lunarMonth: lm,
            lunarDay: ld,
            monthText: mName,
            dayText: dName,
            yearGanZhi: gz,
            term: term,
            festival: fest,
            badgeText: badge,
            isHighlight: fest !== "" || term !== "" || isHolidayOff,
            holidayName: holidayName,
            isHolidayOff: isHolidayOff,
            isMakeupWork: isMakeupWork,
            holidayTag: holidayTag,
            fullText: full
        };
    }

    readonly property var todayLunar: lunarForDate(now)

    // ─────────────── 3. Open-Meteo Weather Service + City Search + Disk Cache ───────────────
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/future-shell"
    readonly property string weatherCachePath: stateDir + "/weather.json"

    property bool weatherLoading: false
    property bool weatherReady: false
    property string weatherError: ""
    property string cityName: "定位中..."
    property string adminName: ""
    property bool isAutoLocation: true
    property real currentTemp: 0
    property real apparentTemp: 0
    property int humidity: 0
    property real windSpeed: 0
    property int weatherCode: 0
    property bool isDay: true
    property real todayMax: 0
    property real todayMin: 0
    property var hourlyList: []
    property var dailyList: []
    property string updatedAtText: ""

    // City search results
    property bool citySearching: false
    property var cityResults: []

    function weatherMeta(code, dayFlag) {
        const c = Number(code) || 0;
        const day = dayFlag !== false;
        if (c === 0)
            return { label: day ? "晴" : "晴夜", icon: day ? "wb_sunny" : "clear_night", tint: day ? "#F59E0B" : "#818CF8" };
        if (c === 1 || c === 2)
            return { label: "多云", icon: day ? "partly_cloudy_day" : "partly_cloudy_night", tint: day ? "#EAB308" : "#94A3B8" };
        if (c === 3)
            return { label: "阴", icon: "cloud", tint: "#64748B" };
        if (c === 45 || c === 48)
            return { label: "雾", icon: "foggy", tint: "#94A3B8" };
        if (c >= 51 && c <= 57)
            return { label: "毛毛雨", icon: "rainy", tint: "#38BDF8" };
        if ((c >= 61 && c <= 67) || (c >= 80 && c <= 82))
            return { label: c >= 65 || c === 82 ? "大雨" : "小雨", icon: "rainy", tint: "#0EA5E9" };
        if ((c >= 71 && c <= 77) || c === 85 || c === 86)
            return { label: "雪", icon: "ac_unit", tint: "#22D3EE" };
        if (c >= 95)
            return { label: "雷阵雨", icon: "thunderstorm", tint: "#8B5CF6" };
        return { label: "多云", icon: "cloud", tint: "#64748B" };
    }

    readonly property var currentMeta: weatherMeta(weatherCode, isDay)

    function applyWeatherPayload(d) {
        if (!d || typeof d !== "object" || !d.current)
            return false;
        root.cityName = String(d.city || "本地");
        root.adminName = String(d.admin || "");
        root.isAutoLocation = d.auto !== false;
        root.currentTemp = Math.round(Number(d.current.temp) || 0);
        root.apparentTemp = Math.round(Number(d.current.apparent) || 0);
        root.humidity = Math.round(Number(d.current.humidity) || 0);
        root.windSpeed = Math.round((Number(d.current.wind) || 0) * 10) / 10;
        root.weatherCode = Number(d.current.code) || 0;
        root.isDay = d.current.is_day !== 0 && d.current.is_day !== false;
        root.hourlyList = Array.isArray(d.hourly) ? d.hourly : [];
        root.dailyList = Array.isArray(d.daily) ? d.daily : [];
        if (root.dailyList.length > 0) {
            root.todayMax = Math.round(Number(root.dailyList[0].max) || root.currentTemp);
            root.todayMin = Math.round(Number(root.dailyList[0].min) || root.currentTemp);
        } else {
            root.todayMax = root.currentTemp;
            root.todayMin = root.currentTemp;
        }
        root.updatedAtText = String(d.updated_at || "");
        root.weatherReady = true;
        root.weatherError = "";
        return true;
    }

    readonly property string _weatherPy:
        "import datetime, json, os, sys, urllib.parse, urllib.request\n"
        + "cache_path, cfg_json = sys.argv[1], sys.argv[2]\n"
        + "cfg = json.loads(cfg_json) if cfg_json else {}\n"
        + "def get_json(url, timeout=6.5):\n"
        + "    req = urllib.request.Request(url, headers={'User-Agent': 'FutureShell/1.0'})\n"
        + "    with urllib.request.urlopen(req, timeout=timeout) as r:\n"
        + "        return json.loads(r.read().decode('utf-8', 'replace'))\n"
        + "auto = cfg.get('auto', True) or not (cfg.get('lat') or cfg.get('lon'))\n"
        + "city, admin, lat, lon = cfg.get('name', ''), cfg.get('admin', ''), float(cfg.get('lat') or 0), float(cfg.get('lon') or 0)\n"
        + "if auto:\n"
        + "    for ip_url in ('https://ipwho.is/?lang=zh-CN', 'http://ip-api.com/json/?lang=zh-CN', 'https://ipapi.co/json/'):\n"
        + "        try:\n"
        + "            ipd = get_json(ip_url, 4.5)\n"
        + "            la = ipd.get('latitude') if 'latitude' in ipd else ipd.get('lat')\n"
        + "            lo = ipd.get('longitude') if 'longitude' in ipd else ipd.get('lon')\n"
        + "            if la is not None and lo is not None:\n"
        + "                lat, lon = float(la), float(lo)\n"
        + "                city = str(ipd.get('city') or ipd.get('region') or ipd.get('regionName') or '本地')\n"
        + "                admin = str(ipd.get('region') or ipd.get('regionName') or '')\n"
        + "                break\n"
        + "        except Exception:\n"
        + "            pass\n"
        + "if lat == 0 and lon == 0:\n"
        + "    lat, lon, city, admin = 31.2304, 121.4737, '上海', '默认城市'\n"
        + "w_url = (\n"
        + "    f'https://api.open-meteo.com/v1/forecast?latitude={lat:.4f}&longitude={lon:.4f}'\n"
        + "    '&current=temperature_2m,relative_humidity_2m,apparent_temperature,is_day,weather_code,wind_speed_10m'\n"
        + "    '&hourly=temperature_2m,weather_code,is_day,precipitation_probability,precipitation'\n"
        + "    '&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max'\n"
        + "    '&timezone=auto&forecast_days=7'\n"
        + ")\n"
        + "wd = get_json(w_url, 7.5)\n"
        + "cur = wd.get('current') or {}\n"
        + "now_iso = str(cur.get('time') or '')[:13]\n"
        + "ht = (wd.get('hourly') or {}).get('time') or []\n"
        + "h_temp = (wd.get('hourly') or {}).get('temperature_2m') or []\n"
        + "h_code = (wd.get('hourly') or {}).get('weather_code') or []\n"
        + "h_day = (wd.get('hourly') or {}).get('is_day') or []\n"
        + "h_pop = (wd.get('hourly') or {}).get('precipitation_probability') or []\n"
        + "h_prcp = (wd.get('hourly') or {}).get('precipitation') or []\n"
        + "start_i = 0\n"
        + "for idx, ts in enumerate(ht):\n"
        + "    if str(ts)[:13] >= now_iso:\n"
        + "        start_i = idx\n"
        + "        break\n"
        + "hourly = []\n"
        + "for k in range(start_i, min(len(ht), start_i + 10)):\n"
        + "    tstr = str(ht[k])\n"
        + "    hourly.append({\n"
        + "        'time': '现在' if k == start_i else tstr[11:16],\n"
        + "        'temp': round(float(h_temp[k])) if k < len(h_temp) and h_temp[k] is not None else 0,\n"
        + "        'code': int(h_code[k]) if k < len(h_code) and h_code[k] is not None else 0,\n"
        + "        'is_day': int(h_day[k]) if k < len(h_day) and h_day[k] is not None else 1,\n"
        + "        'pop': int(h_pop[k]) if k < len(h_pop) and h_pop[k] is not None else 0,\n"
        + "        'precip': round(float(h_prcp[k]), 2) if k < len(h_prcp) and h_prcp[k] is not None else 0.0\n"
        + "    })\n"
        + "dt = (wd.get('daily') or {}).get('time') or []\n"
        + "d_code = (wd.get('daily') or {}).get('weather_code') or []\n"
        + "d_max = (wd.get('daily') or {}).get('temperature_2m_max') or []\n"
        + "d_min = (wd.get('daily') or {}).get('temperature_2m_min') or []\n"
        + "d_pop = (wd.get('daily') or {}).get('precipitation_probability_max') or []\n"
        + "wds = ['周一','周二','周三','周四','周五','周六','周日']\n"
        + "daily = []\n"
        + "for k in range(min(len(dt), 7)):\n"
        + "    ds = str(dt[k])\n"
        + "    try:\n"
        + "        d_obj = datetime.date.fromisoformat(ds[:10])\n"
        + "        wlabel = '今天' if k == 0 else ('明天' if k == 1 else wds[d_obj.weekday()])\n"
        + "        md = f'{d_obj.month}/{d_obj.day}'\n"
        + "    except Exception:\n"
        + "        wlabel, md = ds[5:10], ''\n"
        + "    daily.append({\n"
        + "        'label': wlabel,\n"
        + "        'date': md,\n"
        + "        'code': int(d_code[k]) if k < len(d_code) and d_code[k] is not None else 0,\n"
        + "        'max': round(float(d_max[k])) if k < len(d_max) and d_max[k] is not None else 0,\n"
        + "        'min': round(float(d_min[k])) if k < len(d_min) and d_min[k] is not None else 0,\n"
        + "        'pop': int(d_pop[k]) if k < len(d_pop) and d_pop[k] is not None else 0\n"
        + "    })\n"
        + "out = {\n"
        + "    'city': city or '本地',\n"
        + "    'admin': admin if admin != city else '',\n"
        + "    'lat': lat,\n"
        + "    'lon': lon,\n"
        + "    'auto': bool(auto),\n"
        + "    'updated_at': datetime.datetime.now().strftime('%H:%M'),\n"
        + "    'current': {\n"
        + "        'temp': cur.get('temperature_2m', 0),\n"
        + "        'apparent': cur.get('apparent_temperature', 0),\n"
        + "        'humidity': cur.get('relative_humidity_2m', 0),\n"
        + "        'wind': cur.get('wind_speed_10m', 0),\n"
        + "        'code': cur.get('weather_code', 0),\n"
        + "        'is_day': cur.get('is_day', 1)\n"
        + "    },\n"
        + "    'hourly': hourly,\n"
        + "    'daily': daily\n"
        + "}\n"
        + "os.makedirs(os.path.dirname(cache_path), exist_ok=True)\n"
        + "tmp = cache_path + '.tmp'\n"
        + "with open(tmp, 'w', encoding='utf-8') as f:\n"
        + "    json.dump(out, f, ensure_ascii=False)\n"
        + "os.replace(tmp, cache_path)\n"
        + "print(json.dumps(out, ensure_ascii=False))\n"

    readonly property string _searchPy:
        "import json, sys, urllib.parse, urllib.request\n"
        + "q = sys.argv[1].strip()\n"
        + "if not q:\n"
        + "    print('[]'); raise SystemExit(0)\n"
        + "url = 'https://geocoding-api.open-meteo.com/v1/search?count=6&language=zh&format=json&name=' + urllib.parse.quote(q)\n"
        + "req = urllib.request.Request(url, headers={'User-Agent': 'FutureShell/1.0'})\n"
        + "with urllib.request.urlopen(req, timeout=5.5) as r:\n"
        + "    d = json.loads(r.read().decode('utf-8', 'replace'))\n"
        + "out = []\n"
        + "for it in (d.get('results') or []):\n"
        + "    out.append({\n"
        + "        'name': str(it.get('name') or ''),\n"
        + "        'admin': ' · '.join([x for x in [str(it.get('admin1') or ''), str(it.get('country') or '')] if x]),\n"
        + "        'lat': float(it.get('latitude') or 0),\n"
        + "        'lon': float(it.get('longitude') or 0)\n"
        + "    })\n"
        + "print(json.dumps(out, ensure_ascii=False))\n"

    FileView {
        id: cacheFile
        path: root.weatherCachePath
        printErrors: false
        onLoaded: {
            try {
                const cached = JSON.parse(this.text());
                if (Config.ready && Config.weatherCity && Config.weatherCity.auto === false) {
                    const wantName = String(Config.weatherCity.name || "");
                    if (cached && (cached.auto !== false || (wantName && String(cached.city || "") !== wantName))) {
                        root.cityName = wantName || "本地";
                        root.adminName = String(Config.weatherCity.admin || "");
                        root.isAutoLocation = false;
                        return;
                    }
                }
                root.applyWeatherPayload(cached);
            } catch (e) {}
        }
    }

    property int _weatherReqSeq: 0
    property int _activeWeatherReq: 0

    Process {
        id: weatherProc
        stdout: StdioCollector {
            id: weatherOut
            onStreamFinished: {
                if (weatherProc.reqId !== root._activeWeatherReq)
                    return;
                const raw = this.text.trim();
                if (!raw)
                    return;
                try {
                    root.applyWeatherPayload(JSON.parse(raw));
                } catch (e) {}
            }
        }
        property int reqId: 0
        onExited: code => {
            if (weatherProc.reqId !== root._activeWeatherReq)
                return;
            root.weatherLoading = false;
            if (code !== 0 && !root.weatherReady)
                root.weatherError = "网络暂不可用";
        }
    }

    Process {
        id: citySearchProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const arr = JSON.parse(this.text.trim() || "[]");
                    root.cityResults = Array.isArray(arr) ? arr : [];
                } catch (e) {
                    root.cityResults = [];
                }
            }
        }
        onExited: root.citySearching = false
    }

    function _cityMismatchWithLoaded() {
        if (!Config.ready || !root.weatherReady)
            return true;
        const cfg = Config.weatherCity;
        if (!cfg || typeof cfg !== "object")
            return false;
        if (cfg.auto === false) {
            if (root.isAutoLocation)
                return true;
            if (cfg.name && String(cfg.name) !== root.cityName)
                return true;
        } else if (!root.isAutoLocation) {
            return true;
        }
        return false;
    }

    function refreshWeather(force, overrideCity) {
        if (!force && !Config.ready)
            return;
        if (weatherProc.running) {
            if (!force)
                return;
            weatherProc.running = false;
        }
        const cityCfg = overrideCity || Config.weatherCity || ({ auto: true });
        if (cityCfg.auto === false && cityCfg.name) {
            root.cityName = String(cityCfg.name);
            root.adminName = String(cityCfg.admin || "");
            root.isAutoLocation = false;
        }
        root._weatherReqSeq += 1;
        const seq = root._weatherReqSeq;
        root._activeWeatherReq = seq;
        weatherProc.reqId = seq;
        weatherLoading = true;
        weatherError = "";
        weatherProc.command = ["python3", "-c", root._weatherPy, root.weatherCachePath, JSON.stringify(cityCfg)];
        weatherProc.running = true;
    }

    function searchCities(query) {
        const q = String(query || "").trim();
        if (!q) {
            cityResults = [];
            citySearching = false;
            return;
        }
        citySearchProc.running = false;
        citySearching = true;
        citySearchProc.command = ["python3", "-c", root._searchPy, q];
        citySearchProc.running = true;
    }

    function selectCity(item) {
        if (!item)
            return;
        const chosen = {
            name: String(item.name || ""),
            admin: String(item.admin || ""),
            lat: Number(item.lat) || 0,
            lon: Number(item.lon) || 0,
            auto: false
        };
        Config.setWeatherCity(chosen);
        cityResults = [];
        root.cityName = chosen.name;
        root.adminName = chosen.admin;
        root.isAutoLocation = false;
        root.refreshWeather(true, chosen);
    }

    function useAutoLocation() {
        const autoCfg = { name: "", admin: "", lat: 0, lon: 0, auto: true };
        Config.setWeatherCity(autoCfg);
        cityResults = [];
        root.cityName = "定位中...";
        root.adminName = "";
        root.isAutoLocation = true;
        root.refreshWeather(true, autoCfg);
    }

    // Periodic 20-minute background weather refresh when Weather widget is enabled
    Timer {
        interval: 20 * 60 * 1000
        running: Config.ready && Config.widgetOn("Weather")
        repeat: true
        onTriggered: root.refreshWeather(false)
    }

    Timer {
        id: startupWeatherTimer
        interval: 600
        running: Config.ready
        repeat: false
        onTriggered: {
            if (Config.widgetOn("Weather") && root._cityMismatchWithLoaded())
                root.refreshWeather(true);
            else if (Config.widgetOn("Weather"))
                root.refreshWeather(false);
        }
    }

    Connections {
        target: Config
        function onReadyChanged() {
            if (Config.ready && Config.widgetOn("Weather")) {
                if (root._cityMismatchWithLoaded())
                    root.refreshWeather(true);
                else if (!root.weatherLoading)
                    root.refreshWeather(false);
            }
        }
        function onWidgetsChanged() {
            if (Config.ready && Config.widgetOn("Weather") && (!root.weatherReady || root._cityMismatchWithLoaded()) && !root.weatherLoading)
                root.refreshWeather(false);
        }
    }
}
