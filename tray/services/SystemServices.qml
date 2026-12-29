pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Services.Notifications
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Services.Mpris
import org.kde.taskmanager as TaskManager
import QtQuick
import "../theme"
import "../../shared"

Singleton {
    id: root

    // ---- Clock ----
    property string hoursText: "00"
    property string minutesText: "00"
    property string timeText: "00:00"
    property string dateText: ""

    function updateClock() {
        const now = new Date();
        const hh = String(now.getHours()).padStart(2, "0");
        const mm = String(now.getMinutes()).padStart(2, "0");
        hoursText = hh;
        minutesText = mm;
        timeText = hh + ":" + mm;
        const weeks = ["周日", "周一", "周二", "周三", "周四", "周五", "周六"];
        dateText = (now.getMonth() + 1) + "月" + now.getDate() + "日 · " + weeks[now.getDay()];
        const msToNextMin = 60000 - (now.getSeconds() * 1000 + now.getMilliseconds()) + 50;
        clockTimer.interval = Math.max(250, msToNextMin);
        clockTimer.restart();
    }

    Timer {
        id: clockTimer
        interval: 10
        running: true
        repeat: false
        onTriggered: root.updateClock()
    }

    // ---- Audio (PipeWire) ----
    readonly property var audioSinks: {
        const all = (Pipewire.nodes && Pipewire.nodes.values) ? Pipewire.nodes.values : [];
        const out = [];
        for (let i = 0; i < all.length; ++i) {
            const n = all[i];
            if (n && n.audio && n.isSink && !n.isStream)
                out.push(n);
        }
        return out;
    }
    readonly property var audioSource: Pipewire.defaultAudioSource
    readonly property bool micMuted: audioSource && audioSource.audio ? audioSource.audio.muted : false

    PwObjectTracker {
        objects: {
            const arr = [];
            if (Pipewire.defaultAudioSink)
                arr.push(Pipewire.defaultAudioSink);
            if (Pipewire.defaultAudioSource)
                arr.push(Pipewire.defaultAudioSource);
            for (let i = 0; i < root.audioSinks.length; ++i) {
                if (arr.indexOf(root.audioSinks[i]) === -1)
                    arr.push(root.audioSinks[i]);
            }
            return arr;
        }
    }

    readonly property var audioSink: Pipewire.defaultAudioSink
    readonly property real volume: (audioSink && audioSink.audio && typeof audioSink.audio.volume === "number" && !isNaN(audioSink.audio.volume)) ? Math.max(0, Math.min(1.5, audioSink.audio.volume)) : 0.5
    readonly property bool muted: audioSink && audioSink.audio ? audioSink.audio.muted : false
    readonly property string volumeIcon: {
        if (muted || volume <= 0.01)
            return "volume_off";
        if (volume < 0.35)
            return "volume_mute";
        if (volume < 0.70)
            return "volume_down";
        return "volume_up";
    }

    property real _pendingVol: -1
    property var _brightWriteAt: ({})

    Timer {
        id: volFlushTimer
        interval: 35
        repeat: false
        onTriggered: {
            if (root._pendingVol < 0)
                return;
            const v = root._pendingVol;
            root._pendingVol = -1;
            if (root.audioSink && root.audioSink.audio) {
                root.audioSink.audio.muted = false;
                root.audioSink.audio.volume = v;
            } else {
                Quickshell.execDetached(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", v.toFixed(2)]);
            }
        }
    }

    function setVolume(v) {
        const clamped = Math.max(0, Math.min(1.0, v));
        root._pendingVol = clamped;
        if (!volFlushTimer.running)
            volFlushTimer.restart();
    }

    function stepVolume(delta) {
        const cur = (root._pendingVol >= 0) ? root._pendingVol : root.volume;
        const next = Math.max(0.0, Math.min(1.0, Math.round((cur + delta) * 20) / 20));
        setVolume(next);
        return next;
    }

    function toggleMute() {
        if (audioSink && audioSink.audio) {
            audioSink.audio.muted = !audioSink.audio.muted;
        } else {
            Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"]);
        }
    }

    function toggleMicMute() {
        if (audioSource && audioSource.audio) {
            audioSource.audio.muted = !audioSource.audio.muted;
        } else {
            Quickshell.execDetached(["wpctl", "set-mute", "@DEFAULT_AUDIO_SOURCE@", "toggle"]);
        }
    }

    function setDefaultAudioSink(node) {
        if (!node)
            return;
        try {
            Pipewire.preferredDefaultAudioSink = node;
        } catch (e) {}
        if (node.id !== undefined)
            Quickshell.execDetached(["wpctl", "set-default", String(node.id)]);
    }

    // ---- Power Profiles (powerprofilesctl) ----
    property string powerProfile: "balanced"
    property var powerProfileChoices: ["power-saver", "balanced", "performance"]
    property bool hasPowerProfiles: false

    Process {
        id: powerReadProc
        environment: ({ LC_ALL: "C" })
        command: ["powerprofilesctl", "list"]
        stdout: StdioCollector { id: powerOut }
        onExited: code => {
            if (code !== 0)
                return;
            const lines = powerOut.text.split("\n");
            const choices = [];
            let active = "";
            for (let i = 0; i < lines.length; i++) {
                const m = /^\s*(\*)?\s*([a-z0-9-]+):\s*$/i.exec(lines[i]);
                if (m) {
                    const prof = m[2].trim();
                    if (choices.indexOf(prof) < 0)
                        choices.push(prof);
                    if (m[1] === "*")
                        active = prof;
                }
            }
            if (choices.length > 0) {
                // Canonical order: power-saver -> balanced -> performance
                const order = ["power-saver", "balanced", "performance"];
                choices.sort((a, b) => {
                    const ia = order.indexOf(a);
                    const ib = order.indexOf(b);
                    return (ia < 0 ? 99 : ia) - (ib < 0 ? 99 : ib);
                });
                root.powerProfileChoices = choices;
                root.hasPowerProfiles = true;
            }
            if (active)
                root.powerProfile = active;
        }
    }

    Process {
        id: powerSetProc
        onExited: root.refreshPowerProfile()
    }

    function refreshPowerProfile() {
        if (!powerReadProc.running)
            powerReadProc.running = true;
    }

    function setPowerProfile(prof) {
        if (!prof || root.powerProfile === prof)
            return;
        root.powerProfile = prof;
        powerSetProc.command = ["powerprofilesctl", "set", prof];
        powerSetProc.running = false;
        powerSetProc.running = true;
    }

    // ---- Battery (UPower) ----
    readonly property bool hasBattery: UPower.displayDevice ? UPower.displayDevice.isLaptopBattery : false
    readonly property int batteryPercent: UPower.displayDevice ? Math.round(UPower.displayDevice.percentage * 100) : 100
    readonly property bool batteryCharging: UPower.displayDevice
        ? [UPowerDeviceState.Charging, UPowerDeviceState.FullyCharged, UPowerDeviceState.PendingCharge].indexOf(UPower.displayDevice.state) !== -1
        : false
    readonly property string batteryIcon: {
        if (batteryCharging)
            return "battery_charging_full";
        if (batteryPercent >= 90)
            return "battery_full";
        if (batteryPercent >= 75)
            return "battery_6_bar";
        if (batteryPercent >= 60)
            return "battery_5_bar";
        if (batteryPercent >= 45)
            return "battery_4_bar";
        if (batteryPercent >= 30)
            return "battery_3_bar";
        if (batteryPercent >= 15)
            return "battery_2_bar";
        return "battery_1_bar";
    }

    readonly property string batteryStatusText: {
        const dev = UPower.displayDevice;
        if (!dev)
            return "";
        const fmt = secs => {
            if (!secs || secs <= 0)
                return "";
            const h = Math.floor(secs / 3600);
            const m = Math.round((secs % 3600) / 60);
            if (h > 0 && m > 0)
                return h + " 小时 " + m + " 分";
            if (h > 0)
                return h + " 小时";
            return m + " 分钟";
        };
        if (dev.state === UPowerDeviceState.FullyCharged)
            return "已充满";
        if (batteryCharging) {
            const t = fmt(dev.timeToFull);
            return t ? ("充电中 · 约 " + t + "充满") : "充电中";
        }
        const t = fmt(dev.timeToEmpty);
        return t ? ("使用电池 · 剩余约 " + t) : "使用电池";
    }
    readonly property int batteryHealthPercent: {
        const list = UPower.devices ? UPower.devices.values : [];
        let raw = 0;
        for (let i = 0; i < list.length; i++) {
            const d = list[i];
            if (d && d.isLaptopBattery && d.healthSupported && d.healthPercentage > 0) {
                raw = d.healthPercentage;
                break;
            }
        }
        if (raw <= 0) {
            const disp = UPower.displayDevice;
            if (disp && disp.healthSupported && disp.healthPercentage > 0)
                raw = disp.healthPercentage;
        }
        if (raw <= 0 || !isFinite(raw))
            return 0;
        const pct = Math.round(raw <= 1.0 ? (raw * 100) : raw);
        return (pct > 0 && pct <= 120) ? pct : 0;
    }
    property real brightness: 0.75
    property bool hasBacklight: true
    property var displayBrightnessList: []
    property var displayRatios: ({})
    property var _pendingBright: ({})
    property double _lastBrightReadMs: 0

    Connections {
        target: ThemeState
        function onScreenCountChanged() { root.refreshBrightness(); }
    }

    function _applyBrightnessList(list) {
        if (Array.isArray(list) && list.length > 0) {
            const now = Date.now();
            const nextRatios = Object.assign({}, root.displayRatios);
            for (let i = 0; i < list.length; i++) {
                const d = list[i];
                const age = now - (root._brightWriteAt[d.id] || 0);
                if (root._pendingBright[d.id] === undefined && age > 900)
                    nextRatios[d.id] = d.ratio;
            }
            root.displayRatios = nextRatios;

            // Keep displayBrightnessList reference stable if IDs & labels match so Repeater never tears down delegates mid-drag
            let sameMeta = list.length === root.displayBrightnessList.length;
            if (sameMeta) {
                for (let i = 0; i < list.length; i++) {
                    const a = list[i];
                    const b = root.displayBrightnessList[i];
                    if (!b || a.id !== b.id || a.label !== b.label || a.internal !== b.internal || a.max !== b.max) {
                        sameMeta = false;
                        break;
                    }
                }
            }
            if (!sameMeta)
                root.displayBrightnessList = list;
            root.hasBacklight = true;
            const internal = list.find(d => d.internal) || list[0];
            if (internal && nextRatios[internal.id] !== undefined)
                root.brightness = nextRatios[internal.id];
            return;
        }
        if (!brightCtlReadProc.running)
            brightCtlReadProc.running = true;
    }

    Process {
        id: brightCtlReadProc
        command: ["brightnessctl", "-m"]
        stdout: StdioCollector { id: brightCtlOut }
        onExited: code => {
            if (code !== 0) {
                root.hasBacklight = root.displayBrightnessList.length > 0;
                return;
            }
            const parts = brightCtlOut.text.trim().split(",");
            if (parts.length >= 4) {
                const pct = parseInt(parts[3].replace("%", ""), 10);
                if (!isNaN(pct)) {
                    root.hasBacklight = true;
                    root.brightness = Math.max(0.0, Math.min(1.0, pct / 100));
                }
            }
        }
    }

    Process {
        id: brightSetProc
    }

    Timer {
        id: brightFlushTimer
        interval: 30
        repeat: false
        onTriggered: root._flushPendingBrightness()
    }

    function _flushPendingBrightness() {
        const pending = root._pendingBright;
        const keys = Object.keys(pending);
        if (keys.length === 0)
            return;
        root._pendingBright = ({});
        const now = Date.now();
        const stamps = Object.assign({}, root._brightWriteAt);
        const pairs = keys.map(k => {
            stamps[k] = now;
            return { id: k, val: pending[k] };
        });
        root._brightWriteAt = stamps;
        if (clipDaemonProc.running) {
            clipDaemonProc.write(JSON.stringify({ cmd: "brightness-set", items: pairs }) + "\n");
        }
    }

    function refreshBrightness() {
        root._lastBrightReadMs = Date.now();
        if (clipDaemonProc.running) {
            clipDaemonProc.write('{"cmd":"brightness-refresh"}\n');
        } else if (!brightCtlReadProc.running) {
            brightCtlReadProc.running = true;
        }
    }

    function ensureFreshBrightness() {
        if (Date.now() - root._lastBrightReadMs > 4000)
            refreshBrightness();
    }

    function isInternalScreen(screen) {
        return /^(eDP|LVDS|DSI)/i.test(String(screen && screen.name ? screen.name : ""));
    }

    function displayForScreen(screen) {
        const list = root.displayBrightnessList || [];
        if (list.length === 0)
            return null;
        if (isInternalScreen(screen))
            return list.find(d => d.internal) || list[0];
        const externals = list.filter(d => !d.internal);
        if (externals.length === 1)
            return externals[0];
        if (externals.length > 1 && screen) {
            const needles = [screen.serialNumber, screen.model, screen.manufacturer, screen.name]
                .map(s => String(s || "").trim().toLowerCase())
                .filter(s => s.length >= 2);
            for (let i = 0; i < externals.length; i++) {
                const lbl = String(externals[i].label || "").toLowerCase();
                for (let j = 0; j < needles.length; j++) {
                    if (lbl.indexOf(needles[j]) !== -1)
                        return externals[i];
                }
            }
            const extScreens = [];
            const all = Quickshell.screens || [];
            for (let i = 0; i < all.length; i++) {
                if (!isInternalScreen(all[i]))
                    extScreens.push(all[i]);
            }
            const idx = extScreens.indexOf(screen);
            if (idx >= 0 && idx < externals.length)
                return externals[idx];
            return externals[0];
        }
        return externals[0] || list[0];
    }

    function screenBrightnessRatio(screen) {
        const d = displayForScreen(screen);
        if (d) {
            if (root.displayRatios[d.id] !== undefined)
                return root.displayRatios[d.id];
            if (d.ratio !== undefined)
                return d.ratio;
        }
        return root.brightness;
    }

    function setScreenBrightness(screen, v) {
        const d = displayForScreen(screen);
        if (d)
            setDisplayBrightness(d.id, v);
        else
            setBrightness(v);
    }

    function stepScreenBrightness(screen, delta) {
        const cur = screenBrightnessRatio(screen);
        const next = Math.max(0.0, Math.min(1.0, Math.round((cur + delta) * 20) / 20));
        const d = displayForScreen(screen);
        if (d)
            setDisplayBrightness(d.id, next);
        else
            setBrightness(next);
        return next;
    }

    function setDisplayBrightness(displayId, v) {
        const ratio = Math.max(0.0, Math.min(1.0, v));
        let maxVal = 10000;
        let isInt = false;
        for (let i = 0; i < root.displayBrightnessList.length; i++) {
            const d = root.displayBrightnessList[i];
            if (d.id === displayId) {
                if (d.max > 0) maxVal = d.max;
                isInt = !!d.internal;
                break;
            }
        }
        const targetVal = Math.max(0, Math.min(maxVal, Math.round(ratio * maxVal)));
        const nextRatios = Object.assign({}, root.displayRatios);
        nextRatios[displayId] = ratio;
        root.displayRatios = nextRatios;
        if (isInt || root.displayBrightnessList.length === 1)
            root.brightness = ratio;

        const stamps = Object.assign({}, root._brightWriteAt);
        stamps[displayId] = Date.now();
        root._brightWriteAt = stamps;

        const copy = Object.assign({}, root._pendingBright);
        copy[displayId] = targetVal;
        root._pendingBright = copy;
        if (!brightFlushTimer.running)
            brightFlushTimer.restart();
    }

    function setBrightness(v) {
        if (root.displayBrightnessList.length > 0) {
            const internal = root.displayBrightnessList.find(d => d.internal) || root.displayBrightnessList[0];
            setDisplayBrightness(internal.id, v);
            return;
        }
        const pct = Math.max(0, Math.min(100, Math.round(v * 100)));
        root.brightness = pct / 100;
        if (!brightSetProc.running) {
            brightSetProc.command = ["brightnessctl", "-q", "set", pct + "%"];
            brightSetProc.running = true;
        }
    }

    // ---- Wi-Fi (NetworkManager, locale-independent) ----
    property bool wifiEnabled: true
    property string wifiSsid: ""
    property int wifiSignal: 0
    property var wifiList: []
    property string _wifiListSig: ""
    property string _wifiDevActiveSsid: ""

    function _splitNmcliLine(line) {
        const safe = String(line || "").replace(/\\:/g, "\u0000");
        return safe.split(":").map(s => s.replace(/\u0000/g, ":"));
    }

    readonly property string wifiIcon: {
        if (!wifiEnabled)
            return "wifi_off";
        if (!wifiSsid)
            return "wifi_find";
        if (wifiSignal >= 75)
            return "signal_wifi_4_bar";
        if (wifiSignal >= 50)
            return "network_wifi_3_bar";
        if (wifiSignal >= 25)
            return "network_wifi_2_bar";
        return "network_wifi_1_bar";
    }

    Process {
        id: wifiRadioProc
        environment: ({ LC_ALL: "C" })
        command: ["nmcli", "radio", "wifi"]
        stdout: StdioCollector { id: wifiRadioOut }
        onExited: code => {
            if (code === 0)
                root.wifiEnabled = wifiRadioOut.text.trim() === "enabled";
        }
    }

    Process {
        id: wifiDevProc
        environment: ({ LC_ALL: "C" })
        command: ["nmcli", "-t", "-f", "TYPE,STATE,CONNECTION", "dev", "status"]
        stdout: StdioCollector { id: wifiDevOut }
        onExited: code => {
            if (code !== 0)
                return;
            let activeConn = "";
            const lines = wifiDevOut.text.trim().split("\n");
            for (let i = 0; i < lines.length; i++) {
                const parts = root._splitNmcliLine(lines[i]);
                if (parts.length >= 3 && parts[0] === "wifi" && parts[1].indexOf("connected") === 0 && parts[1] !== "disconnected") {
                    activeConn = parts[2];
                    break;
                }
            }
            root._wifiDevActiveSsid = activeConn;
            if (activeConn && !root.wifiSsid)
                root.wifiSsid = activeConn;
            if (!activeConn && root.wifiList.length === 0) {
                root.wifiSsid = "";
                root.wifiSignal = 0;
            }
        }
    }

    Process {
        id: wifiListProc
        environment: ({ LC_ALL: "C.UTF-8" })
        command: ["nmcli", "-t", "-f", "ACTIVE,SSID,SIGNAL,SECURITY", "dev", "wifi", "list", "--rescan", "no"]
        stdout: StdioCollector { id: wifiListOut }
        onExited: code => {
            if (code !== 0)
                return;
            const lines = wifiListOut.text.trim().split("\n");
            const seen = {};
            const items = [];
            let connectedSsid = "";
            let connectedSig = 0;
            for (let i = 0; i < lines.length; i++) {
                const line = lines[i];
                if (!line)
                    continue;
                const parts = root._splitNmcliLine(line);
                if (parts.length < 3)
                    continue;
                const activeFlag = parts[0].trim().toLowerCase();
                const ssid = parts[1];
                const sig = parseInt(parts[2], 10) || 0;
                const sec = parts[3] || "";
                if (!ssid)
                    continue;
                const active = (activeFlag === "yes" || activeFlag === "是" || activeFlag === "*" || (root._wifiDevActiveSsid !== "" && ssid === root._wifiDevActiveSsid));
                if (active) {
                    connectedSsid = ssid;
                    if (sig > connectedSig)
                        connectedSig = sig;
                }
                if (!seen[ssid]) {
                    seen[ssid] = true;
                    items.push({ active: active, ssid: ssid, signal: sig, security: sec });
                } else if (active) {
                    const idx = items.findIndex(it => it.ssid === ssid);
                    if (idx >= 0) {
                        items[idx].active = true;
                        items[idx].signal = Math.max(items[idx].signal, sig);
                    }
                }
            }
            if (!connectedSsid && root._wifiDevActiveSsid !== "")
                connectedSsid = root._wifiDevActiveSsid;
            items.sort((a, b) => (b.active - a.active) || (b.signal - a.signal));
            root.wifiSsid = connectedSsid;
            root.wifiSignal = connectedSig;
            const sliced = items.slice(0, 8);
            const sig = JSON.stringify(sliced);
            if (sig !== root._wifiListSig) {
                root._wifiListSig = sig;
                root.wifiList = sliced;
            }
        }
    }

    function refreshWifi(rescan) {
        if (!wifiRadioProc.running)
            wifiRadioProc.running = true;
        if (!wifiDevProc.running)
            wifiDevProc.running = true;
        const needList = rescan === true
            || ThemeState.activePopup === "wifi"
            || ThemeState.activePopup === "quicksettings"
            || root.wifiList.length === 0;
        if (needList && !wifiListProc.running) {
            wifiListProc.command = ["nmcli", "-t", "-f", "ACTIVE,SSID,SIGNAL,SECURITY", "dev", "wifi", "list", "--rescan", rescan === true ? "auto" : "no"];
            wifiListProc.running = true;
        }
    }

    function toggleWifi() {
        const next = !wifiEnabled;
        wifiEnabled = next;
        Quickshell.execDetached(["nmcli", "radio", "wifi", next ? "on" : "off"]);
        wifiPollTimer.restart();
    }

    property string wifiConnectingSsid: ""
    property string wifiError: ""

    Process {
        id: wifiConnectProc
        environment: ({ LC_ALL: "C.UTF-8" })
        stdout: StdioCollector { id: wifiConnectOut }
        stderr: StdioCollector { id: wifiConnectErr }
        onExited: code => {
            const target = root.wifiConnectingSsid;
            root.wifiConnectingSsid = "";
            if (code !== 0) {
                const msg = (wifiConnectErr.text || wifiConnectOut.text || "").trim();
                root.wifiError = msg !== "" ? msg.split("\n")[0] : ("连接 " + target + " 失败");
            } else {
                root.wifiError = "";
            }
            wifiPollTimer.restart();
        }
    }

    readonly property string _wifiConnectScript: [
        'SSID="$1"; PASS="$2"; export LC_ALL=C.UTF-8',
        'MATCH_UUIDS=()',
        'while IFS=: read -r uuid ctype; do',
        '  [ "$ctype" = "802-11-wireless" ] || continue',
        '  cssid="$(nmcli -g 802-11-wireless.ssid con show "$uuid" 2>/dev/null || true)"',
        '  [ "$cssid" = "$SSID" ] && MATCH_UUIDS+=("$uuid")',
        'done < <(nmcli -t -f UUID,TYPE con show 2>/dev/null)',
        'if [ -n "$PASS" ]; then',
        '  if [ "${#MATCH_UUIDS[@]}" -gt 0 ]; then',
        '    PRIMARY="${MATCH_UUIDS[0]}"',
        '    if nmcli con mod "$PRIMARY" 802-11-wireless-security.psk-flags 0 802-11-wireless-security.psk "$PASS" 2>/dev/null; then',
        '      nmcli con up "$PRIMARY" && exit 0',
        '      exit $?',
        '    fi',
        '    for u in "${MATCH_UUIDS[@]}"; do nmcli con delete "$u" >/dev/null 2>&1 || true; done',
        '  fi',
        '  if ! nmcli dev wifi connect "$SSID" password "$PASS"; then',
        '    nmcli dev wifi rescan >/dev/null 2>&1 || true',
        '    sleep 1',
        '    nmcli dev wifi connect "$SSID" password "$PASS"',
        '  fi',
        'else',
        '  if [ "${#MATCH_UUIDS[@]}" -gt 0 ]; then',
        '    nmcli con up "${MATCH_UUIDS[0]}" && exit 0',
        '  fi',
        '  if ! nmcli dev wifi connect "$SSID"; then',
        '    nmcli dev wifi rescan >/dev/null 2>&1 || true',
        '    sleep 1',
        '    nmcli dev wifi connect "$SSID"',
        '  fi',
        'fi'
    ].join("\n")

    function connectWifi(ssid) {
        connectWifiWithPassword(ssid, "");
    }

    function connectWifiWithPassword(ssid, password) {
        if (!ssid)
            return;
        root.wifiError = "";
        root.wifiConnectingSsid = ssid;
        wifiConnectProc.running = false;
        wifiConnectProc.command = ["bash", "-c", root._wifiConnectScript, "--", ssid, password || ""];
        wifiConnectProc.running = true;
    }

    function disconnectWifi(ssid) {
        if (!ssid)
            return;
        root.wifiError = "";
        Quickshell.execDetached(["nmcli", "con", "down", ssid]);
        wifiPollTimer.restart();
    }

    Timer {
        id: wifiPollTimer
        interval: 2200
        repeat: false
        onTriggered: root.refreshWifi()
    }

    // ---- Bluetooth (Native Quickshell.Bluetooth + fallback) ----
    readonly property var btAdapter: Bluetooth.defaultAdapter
    readonly property bool btEnabled: btAdapter ? btAdapter.enabled : false
    readonly property var btDevices: {
        const vals = Bluetooth.devices ? Bluetooth.devices.values.slice() : [];
        vals.sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired) || (a.name || "").localeCompare(b.name || ""));
        return vals.slice(0, 6);
    }
    readonly property var btConnectedDevice: btDevices.find(d => d.connected) || null
    readonly property string btDeviceName: btConnectedDevice ? (btConnectedDevice.name || "已连接设备") : ""
    readonly property string btIcon: {
        if (!btEnabled)
            return "bluetooth_disabled";
        if (btConnectedDevice)
            return "bluetooth_connected";
        return "bluetooth";
    }

    readonly property bool btDiscovering: btAdapter ? btAdapter.discovering : false

    function toggleBluetooth() {
        if (btAdapter)
            btAdapter.enabled = !btAdapter.enabled;
        else
            Quickshell.execDetached(["bluetoothctl", "power", btEnabled ? "off" : "on"]);
    }

    function toggleBtDiscovering() {
        if (btAdapter && btAdapter.enabled)
            btAdapter.discovering = !btAdapter.discovering;
    }

    function toggleBtDevice(dev) {
        if (!dev)
            return;
        if (!dev.paired) {
            pairBtDevice(dev);
            return;
        }
        dev.connected = !dev.connected;
    }

    function pairBtDevice(dev) {
        if (!dev)
            return;
        try {
            if (typeof dev.pair === "function") {
                dev.pair();
                return;
            }
        } catch (e) {}
        if (dev.address) {
            Quickshell.execDetached(["bash", "-c", "bluetoothctl trust \"$1\" && bluetoothctl pair \"$1\" && bluetoothctl connect \"$1\"", "--", String(dev.address)]);
        }
    }

    // ---- Night Light ----
    function toggleNightLight() {
        const next = !ThemeState.nightLight;
        ThemeState.setSetting("nightLight", next);
        Quickshell.execDetached(["qdbus6", "org.kde.kglobalaccel", "/component/kwin", "invokeShortcut", "Toggle Night Color"]);
    }

    // ---- Notifications (persisted across hot-reloads + click-to-activate app) ----
    readonly property string persistDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/future-shell"
    readonly property string notificationsPersistPath: persistDir + "/notifications.json"
    readonly property string clipboardPersistPath: persistDir + "/clipboard.json"

    property var activeToasts: []
    property var notificationHistory: []
    property var _liveNotifs: ({})
    property var _toastExpiry: ({})
    property var _toastHolders: ({})
    readonly property bool toastsPaused: Object.keys(_toastHolders).length > 0
    property int unreadCount: 0
    property bool _notifsLoaded: false

    function setToastHold(key, held) {
        const k = String(key || "default");
        const cur = !!root._toastHolders[k];
        if (cur === !!held)
            return;
        const next = Object.assign({}, root._toastHolders);
        if (held)
            next[k] = true;
        else
            delete next[k];
        root._toastHolders = next;
    }

    Process { id: notifSaveProc }
    Process { id: clipSaveProc }

    Timer {
        id: notifSaveTimer
        interval: 300
        repeat: false
        onTriggered: {
            if (!root._notifsLoaded)
                return;
            if (notifSaveProc.running) {
                restart();
                return;
            }
            const payload = JSON.stringify(root.notificationHistory.slice(0, 50));
            notifSaveProc.command = [
                "python3", "-c",
                "import os, sys; p = sys.argv[1]; os.makedirs(os.path.dirname(p), exist_ok=True); t = p + '.tmp'; open(t, 'w').write(sys.argv[2]); os.replace(t, p)",
                root.notificationsPersistPath,
                payload
            ];
            notifSaveProc.running = true;
        }
    }

    function _saveNotifications() {
        if (!_notifsLoaded)
            return;
        notifSaveTimer.restart();
    }

    function _recomputeUnread() {
        let c = 0;
        for (let i = 0; i < root.notificationHistory.length; i++) {
            if (!root.notificationHistory[i].read)
                c++;
        }
        root.unreadCount = c;
    }

    FileView {
        id: notifPersistFile
        path: root.notificationsPersistPath
        printErrors: false
        onLoaded: {
            if (!root._notifsLoaded) {
                root._notifsLoaded = true;
                try {
                    const arr = JSON.parse(text() || "[]");
                    if (Array.isArray(arr)) {
                        root.notificationHistory = arr.slice(0, 50);
                        root._recomputeUnread();
                    }
                } catch (e) {}
            }
        }
    }

    Timer {
        id: persistInitTimer
        interval: 250
        running: true
        repeat: false
        onTriggered: {
            root._notifsLoaded = true;
            root._clipLoaded = true;
        }
    }

    NotificationServer {
        id: notifServer
        keepOnReload: true
        actionsSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        imageSupported: true

        onNotification: notif => {
            notif.tracked = true;
            const uid = String(notif.id) + ":" + String(Date.now()) + ":" + Math.floor(Math.random() * 1000);
            const liveMap = Object.assign({}, root._liveNotifs);
            liveMap[uid] = notif;
            root._liveNotifs = liveMap;
            try {
                notif.closed.connect(function() {
                    const m = Object.assign({}, root._liveNotifs);
                    delete m[uid];
                    root._liveNotifs = m;
                });
            } catch (e) {}

            const record = {
                uid: uid,
                id: notif.id,
                appName: String(notif.appName || "系统通知"),
                summary: String(notif.summary || ""),
                body: String(notif.body || ""),
                appIcon: String(notif.appIcon || ""),
                desktopEntry: String(notif.desktopEntry || ""),
                ts: Date.now(),
                read: false
            };
            root.notificationHistory = [record].concat(root.notificationHistory).slice(0, 50);
            root._notifsLoaded = true;
            root._recomputeUnread();
            root._saveNotifications();

            if (!ThemeState.dnd) {
                const entry = {
                    uid: uid,
                    notif: notif,
                    id: notif.id,
                    appName: record.appName,
                    summary: record.summary,
                    body: record.body,
                    appIcon: record.appIcon,
                    desktopEntry: record.desktopEntry,
                    ts: record.ts
                };
                const now = Date.now();
                root._toastExpiry[uid] = now + 5500;
                const nextToasts = [entry].concat(root.activeToasts).slice(0, 12);
                const aliveSet = ({});
                for (let i = 0; i < nextToasts.length; i++)
                    aliveSet[nextToasts[i].uid] = true;
                for (const k in root._toastExpiry) {
                    if (!aliveSet[k])
                        delete root._toastExpiry[k];
                }
                root.activeToasts = nextToasts;
                toastExpireTimer.restart();
            }
        }
    }

    readonly property var notificationsModel: notificationHistory
    readonly property int notificationsCount: notificationHistory.length

    function dismissToast(notifObj) {
        root.activeToasts = root.activeToasts.filter(t => {
            const match = (t.notif === notifObj || t.uid === notifObj);
            if (match && t.uid)
                delete root._toastExpiry[t.uid];
            return !match;
        });
        if (root.activeToasts.length === 0)
            root._toastHolders = ({});
    }

    function dismissAllToasts() {
        root.activeToasts = [];
        root._toastExpiry = ({});
        root._toastHolders = ({});
    }

    function dismissNotification(itemOrUid) {
        const uid = (typeof itemOrUid === "string") ? itemOrUid : (itemOrUid ? itemOrUid.uid : "");
        if (!uid)
            return;
        delete root._toastExpiry[uid];
        const live = root._liveNotifs[uid];
        if (live) {
            const tracked = notifServer.trackedNotifications ? notifServer.trackedNotifications.values : [];
            if (tracked.indexOf(live) >= 0) {
                try { live.dismiss(); } catch (e) {}
            }
            const liveMap = Object.assign({}, root._liveNotifs);
            delete liveMap[uid];
            root._liveNotifs = liveMap;
        }
        root.activeToasts = root.activeToasts.filter(t => t.uid !== uid);
        if (root.activeToasts.length === 0)
            root._toastHolders = ({});
        root.notificationHistory = root.notificationHistory.filter(n => n.uid !== uid);
        root._notifsLoaded = true;
        root._recomputeUnread();
        root._saveNotifications();
    }

    function _matchToken(haystack, needle) {
        if (!haystack || !needle)
            return false;
        const h = String(haystack).toLowerCase().trim();
        const n = String(needle).toLowerCase().trim();
        if (!h || !n)
            return false;
        return h === n || h.indexOf(n) >= 0 || n.indexOf(h) >= 0;
    }

    function _activateTaskRow(idx, tokens) {
        if (!idx || !idx.valid)
            return false;
        const appId = String(trayTasksModel.data(idx, root.roleAppId) || "");
        const appName = String(trayTasksModel.data(idx, root.roleAppName) || "");
        const launcherUrl = String(trayTasksModel.data(idx, root.roleLauncherUrl) || "");
        const disp = String(trayTasksModel.data(idx, Qt.DisplayRole) || "");
        let matched = false;
        for (let t = 0; t < tokens.length; t++) {
            const tok = tokens[t];
            if (_matchToken(appId, tok) || _matchToken(appName, tok) || _matchToken(launcherUrl, tok) || _matchToken(disp, tok)) {
                matched = true;
                break;
            }
        }
        if (!matched)
            return false;
        if (trayTasksModel.data(idx, root.roleIsMinimized) === true)
            trayTasksModel.requestToggleMinimized(idx);
        trayTasksModel.requestActivate(idx);
        return true;
    }

    function activateNotification(item) {
        if (!item)
            return;
        const uid = item.uid || "";
        const live = uid ? root._liveNotifs[uid] : (item.notif || null);

        // 1. Try invoking notification's native default action if available
        let invoked = false;
        if (live && live.actions && live.actions.length > 0) {
            try {
                for (let i = 0; i < live.actions.length; i++) {
                    const a = live.actions[i];
                    if (a && a.identifier === "default" && a.invoke) {
                        a.invoke();
                        invoked = true;
                        break;
                    }
                }
                if (!invoked && live.actions.length === 1 && live.actions[0] && live.actions[0].invoke) {
                    const idStr = String(live.actions[0].identifier || "").toLowerCase();
                    if (idStr !== "dismiss" && idStr !== "close" && idStr !== "ignore") {
                        live.actions[0].invoke();
                        invoked = true;
                    }
                }
            } catch (e) {}
        }

        // 2. Raise / unminimize matching open window via TaskManager
        const rawTokens = [item.desktopEntry, item.appIcon, item.appName];
        const tokens = [];
        for (let i = 0; i < rawTokens.length; i++) {
            const s = String(rawTokens[i] || "").replace(/\.desktop$/i, "").trim();
            if (s && s !== "系统通知" && tokens.indexOf(s) < 0)
                tokens.push(s);
            if (s.indexOf(".") >= 0) {
                const tail = s.slice(s.lastIndexOf(".") + 1);
                if (tail.length > 2 && tokens.indexOf(tail) < 0)
                    tokens.push(tail);
            }
        }

        let activatedWin = false;
        for (let i = 0; i < trayTasksModel.count && !activatedWin; i++) {
            const row = trayTasksModel.index(i, 0);
            if (!trayTasksModel.data(row, root.roleIsWindow))
                continue;
            const grouped = trayTasksModel.data(row, root.roleIsGroupParent) === true && trayTasksModel.rowCount(row) > 0;
            if (grouped) {
                const cnt = trayTasksModel.rowCount(row);
                for (let c = 0; c < cnt; c++) {
                    const child = trayTasksModel.index(c, 0, row);
                    if (root._activateTaskRow(child, tokens)) {
                        activatedWin = true;
                        break;
                    }
                }
            } else if (root._activateTaskRow(row, tokens)) {
                activatedWin = true;
            }
        }

        // 3. Fallback: launch DesktopEntry if not currently running & not invoked natively
        if (!activatedWin && !invoked && tokens.length > 0) {
            const entries = DesktopEntries.applications.values;
            for (let i = 0; i < entries.length; i++) {
                const e = entries[i];
                if (!e) continue;
                const eid = String(e.id || "").replace(/\.desktop$/i, "");
                const ename = String(e.name || "");
                const eicon = String(e.icon || "");
                let hit = false;
                for (let t = 0; t < tokens.length; t++) {
                    const tok = tokens[t];
                    if (_matchToken(eid, tok) || _matchToken(ename, tok) || _matchToken(eicon, tok)) {
                        hit = true;
                        break;
                    }
                }
                if (hit) {
                    launchEntry(e);
                    break;
                }
            }
        }

        ThemeState.closePopups();
        dismissNotification(uid);
    }

    function clearAllNotifications() {
        root.activeToasts = [];
        root._toastExpiry = ({});
        root._toastHolders = ({});
        root.notificationHistory = [];
        root.unreadCount = 0;
        const vals = notifServer.trackedNotifications.values.slice();
        for (let i = 0; i < vals.length; i++) {
            try { vals[i].dismiss(); } catch (e) {}
        }
        root._liveNotifs = ({});
        root._notifsLoaded = true;
        root._saveNotifications();
    }

    function markNotificationsRead() {
        const next = [];
        let changed = false;
        for (let i = 0; i < root.notificationHistory.length; i++) {
            const n = root.notificationHistory[i];
            if (!n.read)
                changed = true;
            next.push(Object.assign({}, n, { read: true }));
        }
        root.unreadCount = 0;
        if (changed) {
            root.notificationHistory = next;
            root._saveNotifications();
        }
    }

    Timer {
        id: toastExpireTimer
        interval: 1000
        repeat: true
        running: root.activeToasts.length > 0
        onTriggered: {
            if (root.toastsPaused) {
                for (let i = 0; i < root.activeToasts.length; i++) {
                    const t = root.activeToasts[i];
                    root._toastExpiry[t.uid] = (root._toastExpiry[t.uid] || (t.ts + 5500)) + 1000;
                }
                return;
            }
            const now = Date.now();
            const kept = [];
            for (let i = 0; i < root.activeToasts.length; i++) {
                const t = root.activeToasts[i];
                const exp = root._toastExpiry[t.uid] || (t.ts + 5500);
                if (now < exp)
                    kept.push(t);
                else
                    delete root._toastExpiry[t.uid];
            }
            if (kept.length !== root.activeToasts.length)
                root.activeToasts = kept;
        }
    }

    // ---- Clipboard History (event-driven images + text + Win+V KGlobalAccel via clipboard-daemon.py) ----
    property var clipboardHistory: []
    property bool _clipLoaded: true

    Process {
        id: clipDaemonProc
        running: true
        stdinEnabled: true
        command: ["/usr/bin/python3", "-O", ThemeState.rootDir + "/shared/helper/shell-helper.py"]
        onRunningChanged: ShellBridge.helperReady = running
        Component.onCompleted: ShellBridge.helperReady = running
        stdout: SplitParser {
            onRead: line => {
                const raw = line.trim();
                if (!raw)
                    return;
                try {
                    const msg = JSON.parse(raw);
                    if (msg.event === "sync" && Array.isArray(msg.items)) {
                        root.clipboardHistory = msg.items;
                    } else if (msg.event === "brightness" && Array.isArray(msg.displays)) {
                        root._applyBrightnessList(msg.displays);
                    } else if (msg.event === "launcher-badge") {
                        ShellBridge.launcherBadgeReceived(String(msg.uri || ""), msg.props || ({}));
                    } else if (msg.event === "sysmon" && msg.data) {
                        ShellBridge.sysMonitorReceived(msg.data);
                    } else if (msg.event === "stocks" && msg.data) {
                        ShellBridge.stocksQuoteReceived(msg.data);
                    } else if (msg.event === "activity-linking") {
                        ShellBridge.activityLinkingChanged();
                    } else if (msg.event === "close-popups") {
                        ThemeState.closePopups();
                    } else if (msg.event === "toggle-launcher") {
                        ThemeState.closePopups();
                        ShellBridge.requestLauncherMeta();
                    } else if (msg.event === "toggle") {
                        if (ThemeState.activePopup === "clipboard") {
                            ThemeState.closePopups();
                        } else {
                            let targetScr = String(msg.screen || "");
                            const hasScr = targetScr !== "" && Quickshell.screens.some(s => s && s.name === targetScr);
                            if (!hasScr) {
                                targetScr = ThemeState.activeScreenName !== ""
                                    ? ThemeState.activeScreenName
                                    : (Quickshell.screens.length > 0 && Quickshell.screens[0] ? Quickshell.screens[0].name : "");
                            }
                            ThemeState.togglePopup("clipboard", targetScr);
                        }
                    }
                } catch (e) {}
            }
        }
    }

    Connections {
        target: ShellBridge
        function onHelperSendRequested(jsonLine) {
            if (clipDaemonProc.running && jsonLine)
                clipDaemonProc.write(jsonLine + "\n");
        }
    }

    function activateClipboardItem(item) {
        if (!item)
            return;
        if (typeof item === "string") {
            Quickshell.execDetached(["wl-copy", item]);
            return;
        }
        if (item.id && clipDaemonProc.running)
            clipDaemonProc.write(JSON.stringify({ cmd: "activate", id: String(item.id) }) + "\n");
    }

    function copyToClipboard(itemOrText) {
        activateClipboardItem(itemOrText);
    }

    function togglePinClipboardItem(itemId) {
        if (itemId && clipDaemonProc.running)
            clipDaemonProc.write(JSON.stringify({ cmd: "pin", id: String(itemId) }) + "\n");
    }

    function openClipboardUrl(url) {
        const u = String(url || "").trim();
        if (/^https?:\/\//i.test(u))
            Quickshell.execDetached(["xdg-open", u]);
    }

    function removeClipboardItem(itemId) {
        if (itemId && clipDaemonProc.running)
            clipDaemonProc.write(JSON.stringify({ cmd: "remove", id: String(itemId) }) + "\n");
    }

    function clearClipboardHistory(includePinned) {
        const all = !!includePinned;
        root.clipboardHistory = all
            ? []
            : (root.clipboardHistory || []).filter(it => it && it.pinned);
        if (clipDaemonProc.running)
            clipDaemonProc.write(JSON.stringify({ cmd: "clear", all: all }) + "\n");
    }

    // ---- MPRIS Media Player (with multi-player cycling) ----
    readonly property var mprisPlayers: Mpris.players.values || []
    property int preferredPlayerIdx: 0
    property bool _manualPlayerSelected: false
    readonly property var activePlayer: {
        const list = root.mprisPlayers;
        if (!list || list.length === 0)
            return null;
        const idx = Math.max(0, Math.min(list.length - 1, root.preferredPlayerIdx));
        if (root._manualPlayerSelected && list.length > 1 && list[idx])
            return list[idx];
        if (list[idx] && list[idx].isPlaying)
            return list[idx];
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].isPlaying)
                return list[i];
        }
        return list[idx] || list[0];
    }

    function cycleActivePlayer() {
        const list = root.mprisPlayers;
        if (!list || list.length <= 1) {
            root._manualPlayerSelected = false;
            return;
        }
        root.preferredPlayerIdx = (root.preferredPlayerIdx + 1) % list.length;
        root._manualPlayerSelected = true;
    }

    // ---- App Launcher Helpers ----
    function _iconUrl(name) {
        if (!name)
            return "";
        const val = String(name);
        if (val.startsWith("/"))
            return "file://" + val;
        if (val.startsWith("file:") || val.startsWith("image:"))
            return val;
        const p = Quickshell.iconPath(val, true);
        if (!p)
            return "";
        return p.startsWith("/") ? ("file://" + p) : p;
    }

    function resolveEntryIcons(entry) {
        const out = [];
        const push = url => {
            if (url && out.indexOf(url) === -1)
                out.push(url);
        };
        if (entry) {
            const icon = String(entry.icon || "");
            if (icon)
                push(_iconUrl(icon));
            if (icon.startsWith("/")) {
                const file = icon.slice(icon.lastIndexOf("/") + 1);
                const dot = file.lastIndexOf(".");
                push(_iconUrl(dot > 0 ? file.slice(0, dot) : file));
            }
            if (entry.id) {
                const id = String(entry.id);
                push(_iconUrl(id));
                if (id.indexOf(".") >= 0)
                    push(_iconUrl(id.slice(id.lastIndexOf(".") + 1).toLowerCase()));
            }
        }
        push(_iconUrl("application-x-executable"));
        push(_iconUrl("application-default-icon"));
        return out;
    }

    function launchEntry(entry) {
        if (!entry)
            return;
        ThemeState.closePopups();
        if (entry.id && DesktopEntries.byId(entry.id)) {
            const id = String(entry.id);
            const appId = id.endsWith(".desktop") ? id.slice(0, -".desktop".length) : id;
            Quickshell.execDetached(["systemd-run", "--user", "--scope", "--slice=app.slice", "--collect", "--", "kstart", "--application", appId]);
            return;
        }
        if (entry.execute)
            entry.execute();
    }

    // ---- System Actions ----
    // Window geometry tracker (matches future-dockbar auto-hide & dodge logic)
    signal externalWindowActivated()

    readonly property int roleAppId: TaskManager.AbstractTasksModel.AppId
    readonly property int roleAppName: TaskManager.AbstractTasksModel.AppName
    readonly property int roleLauncherUrl: TaskManager.AbstractTasksModel.LauncherUrlWithoutIcon
    readonly property int roleIsWindow: TaskManager.AbstractTasksModel.IsWindow
    readonly property int roleIsGroupParent: TaskManager.AbstractTasksModel.IsGroupParent
    readonly property int roleIsActive: TaskManager.AbstractTasksModel.IsActive
    readonly property int roleIsMinimized: TaskManager.AbstractTasksModel.IsMinimized
    readonly property int roleIsMaximized: TaskManager.AbstractTasksModel.IsMaximized
    readonly property int roleIsFullScreen: TaskManager.AbstractTasksModel.IsFullScreen
    readonly property int roleGeometry: TaskManager.AbstractTasksModel.Geometry
    readonly property int roleScreenGeometry: TaskManager.AbstractTasksModel.ScreenGeometry
    readonly property int roleSkipTaskbar: TaskManager.AbstractTasksModel.SkipTaskbar
    readonly property int roleIsHidden: TaskManager.AbstractTasksModel.IsHidden
    readonly property int roleVirtualDesktops: TaskManager.AbstractTasksModel.VirtualDesktops
    readonly property int roleIsOnAllVirtualDesktops: TaskManager.AbstractTasksModel.IsOnAllVirtualDesktops
    readonly property int roleWinIdList: TaskManager.AbstractTasksModel.WinIdList

    function _extractWinId(idx, fallbackKey) {
        if (idx && idx.valid) {
            const ids = trayTasksModel.data(idx, root.roleWinIdList);
            if (ids !== undefined && ids !== null) {
                if (Array.isArray(ids) || (typeof ids === "object" && typeof ids.length === "number")) {
                    if (ids.length > 0 && String(ids[0]).trim() !== "")
                        return String(ids[0]).trim();
                } else {
                    const s = String(ids).trim();
                    if (s !== "" && s !== "undefined")
                        return s;
                }
            }
        }
        return String(fallbackKey || "");
    }

    // ---- Virtual Desktops (native Wayland TaskManager.VirtualDesktopInfo + zero-spawn D-Bus control) ----
    TaskManager.VirtualDesktopInfo {
        id: vdInfo
        onCurrentDesktopChanged: root.tasksRevision++
    }

    readonly property int virtualDesktopCount: Math.max(1, vdInfo.numberOfDesktops || 1)
    readonly property string currentDesktopId: String(vdInfo.currentDesktop || "")
    readonly property var virtualDesktops: {
        const ids = vdInfo.desktopIds || [];
        const names = vdInfo.desktopNames || [];
        const cur = String(vdInfo.currentDesktop || "");
        const list = [];
        for (let i = 0; i < ids.length; i++) {
            const idStr = String(ids[i] || "");
            const rawName = (i < names.length && String(names[i] || "").trim() !== "")
                ? String(names[i]).trim()
                : ("桌面 " + (i + 1));
            list.push({
                index: i,
                number: i + 1,
                id: idStr,
                name: rawName,
                current: idStr !== "" && idStr === cur
            });
        }
        if (list.length === 0) {
            list.push({ index: 0, number: 1, id: cur, name: "桌面 1", current: true });
        }
        return list;
    }
    readonly property int currentDesktopNumber: {
        const list = virtualDesktops;
        for (let i = 0; i < list.length; i++) {
            if (list[i].current)
                return list[i].number;
        }
        return 1;
    }
    readonly property string currentDesktopName: {
        const list = virtualDesktops;
        for (let i = 0; i < list.length; i++) {
            if (list[i].current)
                return list[i].name;
        }
        return "桌面 1";
    }

    function _sendDaemonCmd(payload) {
        if (clipDaemonProc.running) {
            clipDaemonProc.write(JSON.stringify(payload) + "\n");
            return true;
        }
        return false;
    }

    function switchVirtualDesktop(desktopId) {
        const target = String(desktopId || "");
        if (!target || target === currentDesktopId)
            return;
        if (!_sendDaemonCmd({ cmd: "set-desktop", id: target })) {
            Quickshell.execDetached([
                "qdbus6", "org.kde.KWin", "/VirtualDesktopManager",
                "org.freedesktop.DBus.Properties.Set",
                "org.kde.KWin.VirtualDesktopManager", "current", target
            ]);
        }
    }

    function cycleVirtualDesktop(step) {
        const list = virtualDesktops;
        if (list.length <= 1 || !step)
            return;
        let curIdx = 0;
        for (let i = 0; i < list.length; i++) {
            if (list[i].current) {
                curIdx = i;
                break;
            }
        }
        const wrap = Boolean(vdInfo.navigationWrappingAround);
        let nextIdx = curIdx + (step > 0 ? 1 : -1);
        if (wrap) {
            nextIdx = ((nextIdx % list.length) + list.length) % list.length;
        } else {
            nextIdx = Math.max(0, Math.min(list.length - 1, nextIdx));
        }
        if (nextIdx !== curIdx && list[nextIdx])
            switchVirtualDesktop(list[nextIdx].id);
    }

    function createVirtualDesktop() {
        const pos = virtualDesktops.length;
        const name = "桌面 " + (pos + 1);
        if (!_sendDaemonCmd({ cmd: "create-desktop", pos: pos, name: name })) {
            Quickshell.execDetached([
                "qdbus6", "org.kde.KWin", "/VirtualDesktopManager",
                "org.kde.KWin.VirtualDesktopManager.createDesktop",
                String(pos), name
            ]);
        }
    }

    function removeVirtualDesktop(desktopId) {
        if (virtualDesktops.length <= 1)
            return;
        const target = String(desktopId || currentDesktopId || "");
        if (!target)
            return;
        if (!_sendDaemonCmd({ cmd: "remove-desktop", id: target })) {
            Quickshell.execDetached([
                "qdbus6", "org.kde.KWin", "/VirtualDesktopManager",
                "org.kde.KWin.VirtualDesktopManager.removeDesktop",
                target
            ]);
        }
    }

    function openKWinOverview() {
        ThemeState.closePopups();
        if (!_sendDaemonCmd({ cmd: "kwin-shortcut", name: "Overview" })) {
            Quickshell.execDetached([
                "qdbus6", "org.kde.kglobalaccel", "/component/kwin",
                "org.kde.kglobalaccel.Component.invokeShortcut", "Overview"
            ]);
        }
    }

    function openKWinGridView() {
        ThemeState.closePopups();
        if (!_sendDaemonCmd({ cmd: "kwin-shortcut", name: "Grid View" })) {
            Quickshell.execDetached([
                "qdbus6", "org.kde.kglobalaccel", "/component/kwin",
                "org.kde.kglobalaccel.Component.invokeShortcut", "Grid View"
            ]);
        }
    }

    function isWindowOnDesktop(w, desktopId) {
        if (!w)
            return false;
        if (w.onAllDesktops || !desktopId)
            return true;
        const ds = w.desktops || [];
        if (ds.length === 0)
            return true;
        for (let i = 0; i < ds.length; i++) {
            if (String(ds[i]) === String(desktopId))
                return true;
        }
        return false;
    }

    function activateWindowByKey(winKey, desktopId) {
        if (desktopId && String(desktopId) !== currentDesktopId)
            switchVirtualDesktop(desktopId);
        const parts = String(winKey || "").split(":");
        if (parts.length === 0 || parts[0] === "")
            return;
        const r = parseInt(parts[0], 10);
        if (isNaN(r) || r < 0 || r >= trayTasksModel.count)
            return;
        let idx = trayTasksModel.index(r, 0);
        if (parts.length > 1 && parts[1] !== "") {
            const c = parseInt(parts[1], 10);
            if (!isNaN(c) && c >= 0 && c < trayTasksModel.rowCount(idx))
                idx = trayTasksModel.index(c, 0, idx);
        }
        if (!idx || !idx.valid)
            return;
        if (trayTasksModel.data(idx, root.roleIsMinimized) === true)
            trayTasksModel.requestToggleMinimized(idx);
        trayTasksModel.requestActivate(idx);
        ThemeState.closePopups();
    }

    property var windowList: []
    property int tasksRevision: 0
    property bool tasksReady: false
    property string _winSig: ""
    property string _lastActiveIdentity: ""

    function _toBox(r) {
        if (!r || r.width === undefined || r.height === undefined)
            return { x: 0, y: 0, w: 0, h: 0 };
        return {
            x: Number(r.x || 0),
            y: Number(r.y || 0),
            w: Number(r.width || 0),
            h: Number(r.height || 0)
        };
    }

    function _rectsOverlap(a, b) {
        if (!a || !b || a.w <= 0 || a.h <= 0 || b.w <= 0 || b.h <= 0)
            return false;
        return a.x < b.x + b.w && a.x + a.w > b.x && a.y < b.y + b.h && a.y + a.h > b.y;
    }

    function _windowOnScreen(w, screen) {
        if (!screen)
            return true;
        const ref = (w.screenGeom && w.screenGeom.w > 0 && w.screenGeom.h > 0) ? w.screenGeom : w.geom;
        if (!ref || ref.w <= 0 || ref.h <= 0)
            return true;
        const cx = ref.x + ref.w * 0.5;
        const cy = ref.y + ref.h * 0.5;
        return cx >= screen.x && cx < screen.x + screen.width && cy >= screen.y && cy < screen.y + screen.height;
    }

    function hasAnyActiveWindow() {
        const list = root.windowList || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].active && !list[i].minimized && !list[i].hidden)
                return true;
        }
        return false;
    }

    function hasFullscreenOn(screen) {
        const list = root.windowList || [];
        const curDesk = root.currentDesktopId;
        for (let i = 0; i < list.length; i++) {
            const w = list[i];
            if (!w.minimized && !w.hidden && w.fullscreen && isWindowOnDesktop(w, curDesk) && _windowOnScreen(w, screen))
                return true;
        }
        return false;
    }

    function fullscreenAppOn(screen) {
        const list = root.windowList || [];
        const curDesk = root.currentDesktopId;
        for (let i = 0; i < list.length; i++) {
            const w = list[i];
            if (!w.minimized && !w.hidden && w.fullscreen && isWindowOnDesktop(w, curDesk) && _windowOnScreen(w, screen))
                return String(w.appId || "");
        }
        return "";
    }

    function shouldDodge(screen, hideMode, barRect) {
        if (hideMode === "always")
            return false;
        if (hideMode === "auto")
            return true;
        const list = root.windowList || [];
        const curDesk = root.currentDesktopId;
        const anyActive = root.hasAnyActiveWindow();
        for (let i = 0; i < list.length; i++) {
            const w = list[i];
            if (w.minimized || w.hidden || !isWindowOnDesktop(w, curDesk) || !_windowOnScreen(w, screen))
                continue;
            if (hideMode === "dodge-maximized") {
                if (w.maximized || w.fullscreen)
                    return true;
            } else if (hideMode === "dodge-active") {
                const effActive = w.active || (!anyActive && root._lastActiveIdentity !== "" && w.winId === root._lastActiveIdentity);
                if (effActive && (w.maximized || w.fullscreen || _rectsOverlap(w.geom, barRect)))
                    return true;
            } else if (hideMode === "dodge-windows") {
                if (w.maximized || w.fullscreen || _rectsOverlap(w.geom, barRect))
                    return true;
            }
        }
        return false;
    }

    function _rebuildWindows() {
        const out = [];
        const sigs = [];
        const pushWin = (idx, keyStr) => {
            if (trayTasksModel.data(idx, root.roleSkipTaskbar) === true)
                return;
            const rawDesks = trayTasksModel.data(idx, root.roleVirtualDesktops);
            const desks = [];
            if (rawDesks && rawDesks.length !== undefined) {
                for (let d = 0; d < rawDesks.length; d++)
                    desks.push(String(rawDesks[d]));
            } else if (rawDesks !== undefined && rawDesks !== null && String(rawDesks) !== "") {
                desks.push(String(rawDesks));
            }
            const onAll = trayTasksModel.data(idx, root.roleIsOnAllVirtualDesktops) === true;
            const appName = String(trayTasksModel.data(idx, root.roleAppName) || "");
            const appId = String(trayTasksModel.data(idx, root.roleAppId) || "");
            const lowId = appId.trim().toLowerCase().replace(/\.desktop$/, "");
            if (lowId === "quickshell" || lowId === "org.quickshell"
                    || lowId === "future-shell" || lowId === "org.quickshell.future-shell"
                    || lowId === "future-dock" || lowId === "org.quickshell.future-dock"
                    || lowId === "future-dockbar")
                return;
            const title = String(trayTasksModel.data(idx, 0) || appName || appId || "窗口");
            const winId = _extractWinId(idx, appId + "#" + keyStr);
            const entry = {
                key: keyStr,
                winId: winId,
                title: title,
                appName: appName || title,
                appId: appId,
                desktops: desks,
                onAllDesktops: onAll,
                active: trayTasksModel.data(idx, root.roleIsActive) === true,
                minimized: trayTasksModel.data(idx, root.roleIsMinimized) === true,
                hidden: trayTasksModel.data(idx, root.roleIsHidden) === true,
                maximized: trayTasksModel.data(idx, root.roleIsMaximized) === true,
                fullscreen: trayTasksModel.data(idx, root.roleIsFullScreen) === true,
                geom: _toBox(trayTasksModel.data(idx, root.roleGeometry)),
                screenGeom: _toBox(trayTasksModel.data(idx, root.roleScreenGeometry))
            };
            out.push(entry);
            if (entry.active && !entry.minimized && !entry.hidden)
                root._lastActiveIdentity = winId;
            sigs.push(
                keyStr + ":" + desks.join(",") + (onAll ? "*" : "")
                + (entry.active ? "a" : "") + (entry.minimized ? "m" : "v")
                + (entry.maximized ? "M" : "") + (entry.fullscreen ? "F" : "")
                + Math.round(entry.geom.x / 8) + "," + Math.round(entry.geom.y / 8) + ","
                + Math.round(entry.geom.w / 8) + "," + Math.round(entry.geom.h / 8)
            );
        };
        for (let i = 0; i < trayTasksModel.count; i++) {
            const row = trayTasksModel.index(i, 0);
            if (!trayTasksModel.data(row, root.roleIsWindow))
                continue;
            const grouped = trayTasksModel.data(row, root.roleIsGroupParent) === true && trayTasksModel.rowCount(row) > 0;
            if (grouped) {
                const cnt = trayTasksModel.rowCount(row);
                for (let c = 0; c < cnt; c++) {
                    const child = trayTasksModel.index(c, 0, row);
                    if (child && child.valid)
                        pushWin(child, i + ":" + c);
                }
            } else {
                pushWin(row, String(i));
            }
        }
        const sig = sigs.join("|");
        if (out.length > 0 && !root.tasksReady)
            root.tasksReady = true;
        if (sig === root._winSig)
            return;
        root._winSig = sig;
        root.windowList = out;
        root.tasksRevision++;
    }

    TaskManager.TasksModel {
        id: trayTasksModel
        groupMode: TaskManager.TasksModel.GroupApplications
        groupInline: false
        onCountChanged: winRebuildTimer.restart()
        onActiveTaskChanged: {
            winRebuildTimer.restart();
            root.externalWindowActivated();
        }
        onDataChanged: winRebuildTimer.restart()
        onModelReset: winRebuildTimer.restart()
        onLayoutChanged: winRebuildTimer.restart()
        onRowsInserted: winRebuildTimer.restart()
        onRowsRemoved: winRebuildTimer.restart()
        onRowsMoved: winRebuildTimer.restart()
    }

    Timer {
        id: winRebuildTimer
        interval: 40
        onTriggered: root._rebuildWindows()
    }

    Timer {
        id: trayTasksReadyTimer
        interval: 120
        repeat: false
        onTriggered: {
            root._rebuildWindows();
            root.tasksReady = true;
        }
    }

    Component.onCompleted: {
        root._rebuildWindows();
        trayTasksReadyTimer.start();
    }

    Connections {
        target: ShellBridge
        function onShadeRequested(action, handles) {
            root._sendDaemonCmd({
                cmd: "shade-window",
                action: String(action || ""),
                handles: handles || []
            });
        }
    }

    Connections {
        target: ThemeState
        function onActivePopupChanged() {
            if (ThemeState.activePopup !== "" && ThemeState.trayLauncherHold) {
                root.closeAppLauncher();
            }
        }
    }

    function closeAppLauncher() {
        ThemeState.setTrayLauncherHold("", false);
        ShellBridge.requestDismissDock();
    }

    function openAppLauncher(screenName, edge, rimCoord, alongCoord, fallbackAnchor) {
        ThemeState.applyAnchor(fallbackAnchor || null);
        ThemeState.closePopups();
        const target = screenName || "";
        const wasHeld = ThemeState.trayLauncherHold;
        ThemeState.setTrayLauncherHold(target, !wasHeld);
        if (edge && edge !== "") {
            const bStart = fallbackAnchor ? Math.round(fallbackAnchor.barStart || 0) : 0;
            const bSpan = fallbackAnchor ? Math.round(fallbackAnchor.barSpan || 0) : 0;
            const bRad = fallbackAnchor ? Math.round(fallbackAnchor.barRadius || 26) : 26;
            ShellBridge.requestLauncherAt(target, edge, rimCoord, alongCoord, bStart, bSpan, bRad);
        } else {
            ShellBridge.requestLauncherOn(target);
        }
    }

    function openKRunner() {
        ThemeState.closePopups();
        Quickshell.execDetached(["krunner"]);
    }

    function lockScreen() {
        ThemeState.closePopups();
        Quickshell.execDetached(["loginctl", "lock-session"]);
    }

    function openPowerMenu() {
        ThemeState.closePopups();
        Quickshell.execDetached(["qdbus6", "org.kde.LogoutPrompt", "/LogoutPrompt", "promptAll"]);
    }

    property bool _didInitialPoll: false

    Timer {
        interval: ThemeState.activePopup === "quicksettings" ? 12000 : 30000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!root._didInitialPoll || ThemeState.activePopup === "quicksettings") {
                root._didInitialPoll = true;
                root.refreshBrightness();
                root.refreshWifi(false);
                root.refreshPowerProfile();
            } else {
                root.refreshWifi(false);
            }
        }
    }
}
