pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property var symbols: ["sh000001", "sz399001", "sz399006", "hk00700", "usAAPL"]
    property var items: []
    property var historyMap: ({})
    property var alertsMap: ({})   // symbol -> { pctAbs: real, triggered: bool }
    property string activeSymbol: "sh000001"
    property string source: ""
    property string lastError: ""
    property bool loading: false
    property bool discreet: false
    property int refreshSec: 15
    property string updatedAt: ""

    readonly property string helperPath: {
        const url = Qt.resolvedUrl("../shared/helper/stocks-cli.py").toString();
        return decodeURIComponent(url.replace(/^file:\/\//, ""));
    }

    readonly property var activeItem: {
        const list = root.items || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i].symbol === root.activeSymbol)
                return list[i];
        }
        return list.length > 0 ? list[0] : null;
    }

    readonly property bool hasData: !!(root.activeItem)

    function colorForPct(pct) {
        const v = Number(pct) || 0;
        if (v > 0.0001) return "#EF4444";  // A-share convention: red up
        if (v < -0.0001) return "#10B981"; // green down
        return Theme.textMuted;
    }

    function formatPct(pct) {
        const v = Number(pct) || 0;
        return (v > 0 ? "+" : "") + v.toFixed(2) + "%";
    }

    function formatPrice(p) {
        const v = Number(p);
        if (!isFinite(v))
            return "--";
        return v >= 100 ? v.toFixed(2) : v.toFixed(2);
    }

    function setActiveSymbol(sym) {
        if (sym && sym !== root.activeSymbol)
            root.activeSymbol = sym;
    }

    function toggleDiscreet() {
        root.discreet = !root.discreet;
    }

    function cycleAlert(sym) {
        const cur = root.alertsMap[sym] ? root.alertsMap[sym].pctAbs : 0;
        const nextVal = cur === 0 ? 1.5 : (cur === 1.5 ? 3.0 : (cur === 3.0 ? 5.0 : 0));
        const copy = Object.assign({}, root.alertsMap);
        if (nextVal === 0)
            delete copy[sym];
        else
            copy[sym] = { pctAbs: nextVal, triggered: false };
        root.alertsMap = copy;
        Config.toast(nextVal === 0 ? "已关闭涨跌提醒" : ("已设 ±" + nextVal.toFixed(1) + "% 提醒"));
    }

    function _recordHistoryAndAlerts(list) {
        const h = Object.assign({}, root.historyMap);
        const a = Object.assign({}, root.alertsMap);
        let alertChanged = false;
        for (let i = 0; i < list.length; i++) {
            const it = list[i];
            const sym = it.symbol;
            const arr = Array.isArray(h[sym]) ? h[sym].slice() : [];
            const price = Number(it.price);
            if (isFinite(price)) {
                arr.push(price);
                if (arr.length > 36)
                    arr.shift();
                h[sym] = arr;
            }
            const rule = a[sym];
            if (rule && !rule.triggered && Math.abs(Number(it.pct) || 0) >= rule.pctAbs) {
                a[sym] = { pctAbs: rule.pctAbs, triggered: true };
                alertChanged = true;
                Config.toast((root.discreet ? "自选提醒 " : (it.name + " ")) + root.formatPct(it.pct));
            }
        }
        root.historyMap = h;
        if (alertChanged)
            root.alertsMap = a;
    }

    function addSymbol(raw) {
        const s = String(raw || "").trim();
        if (!s)
            return;
        const low = s.toLowerCase();
        if (root.symbols.indexOf(low) < 0 && root.symbols.indexOf(s) < 0) {
            const next = root.symbols.slice();
            next.push(s);
            root.symbols = next;
            refresh();
        }
    }

    function removeSymbol(sym) {
        const next = root.symbols.filter(x => x !== sym);
        if (next.length > 0 && next.length !== root.symbols.length) {
            root.symbols = next;
            if (root.activeSymbol === sym)
                root.activeSymbol = next[0];
            refresh();
        }
    }

    function refresh() {
        if (fetchProc.running)
            return;
        root.loading = true;
        fetchProc.command = ["python3", root.helperPath, root.symbols.join(",")];
        fetchProc.running = true;
    }

    readonly property bool widgetEnabled: Config.widgetOn("Stocks")

    onWidgetEnabledChanged: {
        if (widgetEnabled)
            refresh();
    }

    Timer {
        id: pollTimer
        interval: Math.max(5000, root.refreshSec * 1000)
        running: root.widgetEnabled
        repeat: true
        onTriggered: root.refresh()
    }

    Process {
        id: fetchProc
        stdout: StdioCollector {
            onStreamFinished: {
                root.loading = false;
                try {
                    const data = JSON.parse(this.text || "{}");
                    if (data && Array.isArray(data.items) && data.items.length > 0) {
                        root.items = data.items;
                        root.source = String(data.source || "");
                        root.lastError = "";
                        root.updatedAt = Qt.formatTime(new Date(), "HH:mm:ss");
                        root._recordHistoryAndAlerts(data.items);
                        let found = false;
                        for (let i = 0; i < data.items.length; i++) {
                            if (data.items[i].symbol === root.activeSymbol)
                                found = true;
                        }
                        if (!found)
                            root.activeSymbol = data.items[0].symbol;
                    } else {
                        root.lastError = String((data && data.error) || "暂无行情");
                    }
                } catch (e) {
                    root.lastError = "解析行情失败";
                }
            }
        }
        onExited: code => {
            if (code !== 0)
                root.loading = false;
        }
    }

    Component.onCompleted: {
        if (widgetEnabled)
            refresh();
    }
}
