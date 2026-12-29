pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "../shared"

// Lightweight on-demand system metrics service for M3 Expressive System Widgets.
// Polls /proc/stat, /proc/meminfo, thermal zones, and root disk only when activeConsumers > 0.
Singleton {
    id: root

    property int activeConsumers: 0
    property bool ready: false

    property string cpuModel: "Linux CPU"
    property int cpuPercent: 0
    property int cpuTempC: 0
    property int memPercent: 0
    property real memUsedGb: 0
    property real memTotalGb: 0
    property int diskPercent: 0
    property real diskFreeGb: 0
    property real diskTotalGb: 0

    property double _prevTotal: 0
    property double _prevIdle: 0

    function _syncHelperState() {
        if (ShellBridge.helperReady) {
            ShellBridge.sendHelperCommand({
                cmd: "sysmon-set",
                enabled: root.activeConsumers > 0
            });
        }
    }

    function retain() {
        const wasIdle = (activeConsumers <= 0);
        activeConsumers = Math.max(0, activeConsumers + 1);
        if (wasIdle) {
            if (ShellBridge.helperReady)
                _syncHelperState();
            else
                refreshNow();
        }
    }

    function release() {
        activeConsumers = Math.max(0, activeConsumers - 1);
        if (activeConsumers === 0 && ShellBridge.helperReady)
            _syncHelperState();
    }

    function refreshNow() {
        if (ShellBridge.helperReady) {
            ShellBridge.sendHelperCommand({ cmd: "sysmon-refresh" });
            return;
        }
        if (!probeProc.running)
            probeProc.running = true;
    }

    function _applyMetrics(d) {
        if (!d || typeof d !== "object")
            return;
        if (d.cpu_model)
            root.cpuModel = String(d.cpu_model);
        const tot = Number(d.cpu_total) || 0;
        const idl = Number(d.cpu_idle) || 0;
        if (root._prevTotal > 0 && tot > root._prevTotal) {
            const dt = tot - root._prevTotal;
            const di = Math.max(0, idl - root._prevIdle);
            root.cpuPercent = Math.max(0, Math.min(100, Math.round((1 - di / dt) * 100)));
        }
        root._prevTotal = tot;
        root._prevIdle = idl;
        if (d.temp > 0)
            root.cpuTempC = Math.round(Number(d.temp));
        root.memTotalGb = Number(d.mem_total) || 0;
        root.memUsedGb = Number(d.mem_used) || 0;
        root.memPercent = root.memTotalGb > 0
            ? Math.max(0, Math.min(100, Math.round((root.memUsedGb / root.memTotalGb) * 100)))
            : 0;
        root.diskTotalGb = Number(d.disk_total) || 0;
        root.diskFreeGb = Number(d.disk_free) || 0;
        root.diskPercent = root.diskTotalGb > 0
            ? Math.max(0, Math.min(100, Math.round(((root.diskTotalGb - root.diskFreeGb) / root.diskTotalGb) * 100)))
            : 0;
        root.ready = true;
    }

    Connections {
        target: ShellBridge
        function onHelperReadyChanged() {
            if (ShellBridge.helperReady && root.activeConsumers > 0)
                root._syncHelperState();
        }
        function onSysMonitorReceived(payload) {
            root._applyMetrics(payload);
        }
    }

    readonly property string _probePy:
        "import glob, json, os, shutil\n"
        + "res = {'cpu_total': 0, 'cpu_idle': 0, 'cpu_model': 'Linux CPU', 'temp': 0, 'mem_used': 0, 'mem_total': 0, 'disk_free': 0, 'disk_total': 0}\n"
        + "try:\n"
        + "    with open('/proc/stat', 'r') as f:\n"
        + "        parts = f.readline().split()\n"
        + "        if len(parts) >= 5:\n"
        + "            nums = [float(x) for x in parts[1:9]]\n"
        + "            res['cpu_total'] = sum(nums)\n"
        + "            res['cpu_idle'] = nums[3] + (nums[4] if len(nums) > 4 else 0)\n"
        + "except Exception:\n"
        + "    pass\n"
        + "try:\n"
        + "    with open('/proc/cpuinfo', 'r') as f:\n"
        + "        for line in f:\n"
        + "            if line.lower().startswith('model name'):\n"
        + "                m = line.split(':', 1)[1].strip()\n"
        + "                for drop in ('(R)', '(TM)', 'CPU', 'Processor', '12th Gen ', '13th Gen ', '14th Gen '):\n"
        + "                    m = m.replace(drop, '')\n"
        + "                res['cpu_model'] = ' '.join(m.split())[:28]\n"
        + "                break\n"
        + "except Exception:\n"
        + "    pass\n"
        + "try:\n"
        + "    info = {}\n"
        + "    with open('/proc/meminfo', 'r') as f:\n"
        + "        for line in f:\n"
        + "            kv = line.split(':', 1)\n"
        + "            if len(kv) == 2:\n"
        + "                info[kv[0].strip()] = int(kv[1].strip().split()[0])\n"
        + "    tot = info.get('MemTotal', 0) / (1024.0 * 1024.0)\n"
        + "    avail = info.get('MemAvailable', info.get('MemFree', 0)) / (1024.0 * 1024.0)\n"
        + "    res['mem_total'] = round(tot, 1)\n"
        + "    res['mem_used'] = round(max(0.0, tot - avail), 1)\n"
        + "except Exception:\n"
        + "    pass\n"
        + "try:\n"
        + "    du = shutil.disk_usage('/')\n"
        + "    res['disk_total'] = round(du.total / (1024.0 ** 3), 1)\n"
        + "    res['disk_free'] = round(du.free / (1024.0 ** 3), 1)\n"
        + "except Exception:\n"
        + "    pass\n"
        + "temps = []\n"
        + "for pat in ('/sys/class/hwmon/hwmon*/temp*_input', '/sys/class/thermal/thermal_zone*/temp'):\n"
        + "    for p in sorted(glob.glob(pat)):\n"
        + "        try:\n"
        + "            v = int(open(p).read().strip())\n"
        + "            c = v / 1000.0 if v > 200 else float(v)\n"
        + "            if 10.0 <= c <= 125.0:\n"
        + "                temps.append(c)\n"
        + "        except Exception:\n"
        + "            pass\n"
        + "    if temps:\n"
        + "        break\n"
        + "if temps:\n"
        + "    res['temp'] = int(round(max(temps)))\n"
        + "print(json.dumps(res))\n"

    Process {
        id: probeProc
        command: ["python3", "-c", root._probePy]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = this.text.trim();
                if (!raw)
                    return;
                try {
                    root._applyMetrics(JSON.parse(raw));
                } catch (e) {}
            }
        }
    }

    // Fallback timer only used when resident shell-helper is not running
    Timer {
        interval: 3000
        repeat: true
        running: root.activeConsumers > 0 && !ShellBridge.helperReady
        onTriggered: root.refreshNow()
    }
}
