pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "../shared"

// Kickoff favourites. Plasma 6 keeps the live list in the KActivities
// database once favoritesPortedToKAstats is set; appletsrc is only the fallback.
Singleton {
    id: root

    readonly property string configHome: Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")
    readonly property string appletsrcPath: configHome + "/plasma-org.kde.plasma.desktop-appletsrc"
    readonly property string dbPath: Quickshell.env("HOME") + "/.local/share/kactivitymanagerd/resources/database"

    property var appletIds: []
    property bool ported: false
    property var kastatsIds: []
    property var kdeglobals: ({})
    property var mimeapps: ({})

    readonly property var rawIds: (ported && kastatsIds.length > 0) ? kastatsIds : appletIds

    readonly property var resolvedIds: {
        DesktopEntries.applications.values.length;
        const out = [];
        const seen = ({});
        for (const token of root.rawIds) {
            const id = root.resolveToken(token);
            if (!id || seen[id])
                continue;
            const entry = root.lookup(id);
            if (!entry || entry.noDisplay)
                continue;
            seen[id] = true;
            out.push(id);
        }
        return out;
    }

    function lookup(id) {
        if (!id)
            return null;
        return DesktopEntries.byId(id) || DesktopEntries.heuristicLookup(id) || null;
    }

    function resolveToken(token) {
        let value = String(token ?? "").trim();
        if (value === "")
            return "";
        if (value.startsWith("applications:"))
            value = value.slice("applications:".length);
        if (value.startsWith("preferred://")) {
            value = root.resolvePreferred(value.slice("preferred://".length));
            if (!value)
                return "";
        }
        if (value.indexOf("://") >= 0)
            return "";
        if (value.endsWith(".desktop"))
            value = value.slice(0, -".desktop".length);
        return value;
    }

    function resolvePreferred(kind) {
        const general = root.kdeglobals["[General]"] || ({});
        switch (kind) {
        case "browser":
            return general["BrowserApplication"] || root.mimeDefault("x-scheme-handler/http");
        case "filemanager":
            return root.mimeDefault("inode/directory");
        case "mailer":
            return root.mimeDefault("x-scheme-handler/mailto");
        case "terminal":
            return general["TerminalApplication"] || "";
        default:
            return "";
        }
    }

    function mimeDefault(mime) {
        for (const group of ["[Default Applications]", "[Added Associations]"]) {
            const table = root.mimeapps[group];
            if (!table || !table[mime])
                continue;
            const first = String(table[mime]).split(";").map(s => s.trim()).filter(s => s !== "")[0];
            if (first)
                return first;
        }
        return "";
    }

    function readAppletsrc(groups) {
        const plugins = ["org.kde.plasma.kickoff", "org.kde.plasma.kicker", "org.kde.plasma.kickerdash"];
        let ids = [];
        let ported = false;
        for (const header in groups) {
            const plugin = groups[header].plugin;
            if (!plugin || plugins.indexOf(plugin) < 0)
                continue;
            const cfg = groups[header + "[Configuration][General]"];
            if (!cfg)
                continue;
            if (cfg.favoritesPortedToKAstats === "true")
                ported = true;
            if (ids.length === 0 && cfg.favorites) {
                const list = Ini.splitList(cfg.favorites);
                if (list.length > 0)
                    ids = list;
            }
        }
        root.appletIds = ids;
        root.ported = ported;
    }

    readonly property string sql:
        "SELECT targettedResource FROM ResourceLink"
        + " WHERE initiatingAgent = 'org.kde.plasma.favorites.applications'"
        + " AND usedActivity = ':global' ORDER BY rowid"

    readonly property string python:
        "import sqlite3, sys\n"
        + "con = sqlite3.connect('file:' + sys.argv[1] + '?mode=ro', uri=True)\n"
        + "print('\\n'.join(r[0] for r in con.execute(sys.argv[2])))\n"

    function reloadKastats() {
        kastats.running = false;
        kastats.running = true;
    }

    Process {
        id: kastats
        running: true
        command: ["python3", "-c", root.python, root.dbPath, root.sql]
        stdout: StdioCollector {
            onStreamFinished: {
                root.kastatsIds = this.text.split("\n").map(l => l.trim()).filter(l => l !== "");
            }
        }
    }

    readonly property string pdeathExec:
        "import ctypes, os, signal, sys\n"
        + "ctypes.CDLL('libc.so.6').prctl(1, signal.SIGTERM)\n"
        + "os.execvp(sys.argv[1], sys.argv[1:])\n"

    Connections {
        target: ShellBridge
        function onActivityLinkingChanged() {
            if (!Config.pinsCustom)
                root.reloadKastats();
        }
    }

    Process {
        id: linkMonitor
        running: !ShellBridge.helperReady && !Config.pinsCustom
        command: ["python3", "-c", root.pdeathExec, "gdbus", "monitor", "--session", "--dest", "org.kde.ActivityManager", "--object-path", "/ActivityManager/Resources/Linking"]
        stdout: SplitParser {
            onRead: line => {
                if (line.indexOf("ResourceLinked") >= 0 || line.indexOf("ResourceUnlinked") >= 0)
                    root.reloadKastats();
            }
        }
    }

    Component.onDestruction: linkMonitor.running = false

    FileView {
        path: root.appletsrcPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.readAppletsrc(Ini.parse(text()))
    }

    FileView {
        path: root.configHome + "/kdeglobals"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.kdeglobals = Ini.parse(text())
    }

    FileView {
        path: root.configHome + "/mimeapps.list"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.mimeapps = Ini.parse(text())
    }
}
