pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// Launches external apps, desktop actions, files and helpers inside their own
// systemd user scope under app.slice, so restarting future-dockbar.service
// never kills apps opened from the dock.
Singleton {
    id: root

    property bool hasSystemdRun: true
    property bool hasKstart: true
    property bool hasDiscreteGpu: false
    property bool hasNvidiaGpu: false

    Process {
        running: true
        command: [
            "sh", "-c",
            "command -v systemd-run >/dev/null 2>&1 && echo s; "
            + "command -v kstart >/dev/null 2>&1 && echo k; "
            + "n=0; nv=0; for d in /sys/class/drm/card*; do b=${d##*/}; case $b in *-*) continue;; esac; "
            + "[ -r \"$d/device/vendor\" ] || continue; n=$((n+1)); grep -qi '0x10de' \"$d/device/vendor\" && nv=1; done; "
            + "echo \"gpu:$n:$nv\""
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.split("\n").map(l => l.trim());
                root.hasSystemdRun = lines.indexOf("s") >= 0;
                root.hasKstart = lines.indexOf("k") >= 0;
                for (let i = 0; i < lines.length; i++) {
                    if (lines[i].indexOf("gpu:") === 0) {
                        const parts = lines[i].split(":");
                        root.hasDiscreteGpu = (parseInt(parts[1], 10) || 0) >= 2;
                        root.hasNvidiaGpu = (parseInt(parts[2], 10) || 0) >= 1;
                    }
                }
            }
        }
    }

    function gpuEnv() {
        return root.hasNvidiaGpu
            ? ["DRI_PRIME=1", "__NV_PRIME_RENDER_OFFLOAD=1", "__GLX_VENDOR_LIBRARY_NAME=nvidia", "__VK_LAYER_NV_optimus=NVIDIA_only"]
            : ["DRI_PRIME=1"];
    }

    function execWithEnv(argv, cwd, envVars) {
        if (!Array.isArray(argv) || argv.length === 0)
            return;
        const list = Array.isArray(envVars) && envVars.length > 0 ? ["env"].concat(envVars).concat(argv) : argv;
        root.exec(list, cwd);
    }

    function exec(argv, cwd) {
        if (!Array.isArray(argv) || argv.length === 0)
            return;
        const cleanArgv = argv[0] === "env"
            ? ["env", "-u", "ELECTRON_RUN_AS_NODE", "-u", "ELECTRON_NO_ATTACH_CONSOLE"].concat(argv.slice(1))
            : ["env", "-u", "ELECTRON_RUN_AS_NODE", "-u", "ELECTRON_NO_ATTACH_CONSOLE"].concat(argv);
        const cleanCwd = cwd ? String(cwd) : "";
        if (root.hasSystemdRun) {
            const prefix = ["systemd-run", "--user", "--scope", "--slice=app.slice", "--collect"];
            if (cleanCwd !== "")
                prefix.push("--working-directory=" + cleanCwd);
            prefix.push("--");
            Quickshell.execDetached(prefix.concat(cleanArgv));
            return;
        }
        if (cleanCwd !== "") {
            Quickshell.execDetached(["sh", "-c", "cd \"$1\" 2>/dev/null; shift; exec \"$@\"", "sh", cleanCwd].concat(cleanArgv));
            return;
        }
        Quickshell.execDetached(cleanArgv);
    }

    function stripFieldCodes(cmd) {
        const out = [];
        for (let i = 0; i < cmd.length; i++) {
            const tok = String(cmd[i] ?? "");
            if (tok === "")
                continue;
            if (/^%[fFuUdDnNickvm]$/.test(tok))
                continue;
            out.push(tok.replace(/%%/g, "%"));
        }
        return out;
    }

    function toArray(seq) {
        if (!seq || typeof seq.length !== "number" || seq.length <= 0)
            return [];
        try {
            return Array.prototype.slice.call(seq);
        } catch (err) {
            return [];
        }
    }

    function entryArgv(e) {
        let cmd = null;
        try {
            cmd = e.command;
        } catch (err) {
            cmd = null;
        }
        const list = root.toArray(cmd);
        if (list.length > 0) {
            const argv = root.stripFieldCodes(list);
            if (argv.length > 0) {
                let wd = "";
                try {
                    wd = e.workingDirectory ? String(e.workingDirectory) : "";
                } catch (err2) {
                    wd = "";
                }
                return { argv: argv, wd: wd };
            }
        }
        return null;
    }

    function entryCommandWithTargets(e, localTargets, rawUrls) {
        let cmd = null;
        let execStr = "";
        try {
            cmd = e.command;
            execStr = e.execString ? String(e.execString) : "";
        } catch (err) {
            cmd = null;
        }
        const list = root.toArray(cmd);
        if (list.length === 0)
            return null;
        const locals = Array.isArray(localTargets) ? localTargets : [];
        const urls = Array.isArray(rawUrls) ? rawUrls : locals;
        const out = [];
        let replaced = false;
        for (let i = 0; i < list.length; i++) {
            const tok = String(list[i] ?? "");
            if (tok === "")
                continue;
            if (tok === "%F" || tok === "%f") {
                const add = tok === "%F" ? locals : locals.slice(0, 1);
                for (let j = 0; j < add.length; j++)
                    out.push(add[j]);
                replaced = true;
                continue;
            }
            if (tok === "%U" || tok === "%u") {
                const add = tok === "%U" ? urls : urls.slice(0, 1);
                for (let j = 0; j < add.length; j++)
                    out.push(add[j]);
                replaced = true;
                continue;
            }
            if (/^%[dDnNickvm]$/.test(tok))
                continue;
            let cleaned = tok.replace(/%%/g, "%");
            if (cleaned.indexOf("%F") >= 0 || cleaned.indexOf("%f") >= 0) {
                cleaned = cleaned.replace(/%[Ff]/g, locals.length > 0 ? locals[0] : "");
                replaced = true;
            }
            if (cleaned.indexOf("%U") >= 0 || cleaned.indexOf("%u") >= 0) {
                cleaned = cleaned.replace(/%[Uu]/g, urls.length > 0 ? urls[0] : "");
                replaced = true;
            }
            out.push(cleaned);
        }
        if (out.length === 0)
            return null;
        if (!replaced) {
            const preferUrl = /%[Uu]/.test(execStr);
            const args = preferUrl ? urls : locals;
            const limit = /%[fu]\b/.test(execStr) && !/%[FU]\b/.test(execStr) ? 1 : args.length;
            for (let j = 0; j < limit; j++)
                out.push(args[j]);
        }
        let wd = "";
        try {
            wd = e.workingDirectory ? String(e.workingDirectory) : "";
        } catch (err2) {
            wd = "";
        }
        return { argv: out, wd: wd };
    }

    function isSelfId(rawId) {
        let s = String(rawId ?? "").trim();
        if (s === "")
            return false;
        const query = s.indexOf("?");
        if (query >= 0)
            s = s.slice(0, query);
        if (s.startsWith("applications:"))
            s = s.slice("applications:".length);
        const slash = s.lastIndexOf("/");
        if (slash >= 0)
            s = s.slice(slash + 1);
        if (s.endsWith(".desktop"))
            s = s.slice(0, -".desktop".length);
        s = s.toLowerCase();
        return s === "future-dockbar" || s === "future-dock" || s === "org.quickshell.future-dock";
    }

    function isSelfEntry(e) {
        if (!e)
            return false;
        if (e.id && root.isSelfId(e.id))
            return true;
        const direct = root.entryArgv(e);
        if (direct && direct.argv && direct.argv.length > 0) {
            const bin = String(direct.argv[0] ?? "");
            const slash = bin.lastIndexOf("/");
            const base = (slash >= 0 ? bin.slice(slash + 1) : bin).toLowerCase();
            if (base === "future-dockbar")
                return true;
        }
        return false;
    }

    function entry(e) {
        if (!e)
            return;
        if (root.isSelfEntry(e)) {
            DockBus.request("settings-open");
            return;
        }
        let prefersGpu = false;
        try {
            prefersGpu = !!e.prefersNonDefaultGpu;
        } catch (err) {
            prefersGpu = false;
        }
        if (prefersGpu && root.hasDiscreteGpu) {
            root.entryOnDiscreteGpu(e);
            return;
        }
        if (e.id && DesktopEntries.byId(e.id)) {
            const id = String(e.id);
            if (root.hasKstart) {
                const appId = id.endsWith(".desktop") ? id.slice(0, -".desktop".length) : id;
                root.exec(["kstart", "--application", appId], "");
            } else {
                const desktop = id.endsWith(".desktop") ? id : (id + ".desktop");
                root.exec(["gtk-launch", desktop], "");
            }
            return;
        }
        const direct = root.entryArgv(e);
        if (direct) {
            root.exec(direct.argv, direct.wd);
            return;
        }
        if (e.execute)
            e.execute();
    }

    function entryOnDiscreteGpu(e) {
        if (!e)
            return;
        if (root.isSelfEntry(e)) {
            DockBus.request("settings-open");
            return;
        }
        const env = root.gpuEnv();
        const direct = root.entryArgv(e);
        if (direct) {
            root.execWithEnv(direct.argv, direct.wd, env);
            return;
        }
        if (e.id) {
            const id = String(e.id);
            if (root.hasKstart) {
                const appId = id.endsWith(".desktop") ? id.slice(0, -".desktop".length) : id;
                root.execWithEnv(["kstart", "--application", appId], "", env);
            } else {
                const desktop = id.endsWith(".desktop") ? id : (id + ".desktop");
                root.execWithEnv(["gtk-launch", desktop], "", env);
            }
            return;
        }
        if (e.execute)
            e.execute();
    }

    function action(act, parentEntry) {
        if (!act)
            return;
        let cmd = null;
        try {
            cmd = act.command;
        } catch (err) {
            cmd = null;
        }
        const list = root.toArray(cmd);
        if (list.length > 0) {
            const argv = root.stripFieldCodes(list);
            if (argv.length > 0) {
                let wd = "";
                try {
                    wd = (parentEntry && parentEntry.workingDirectory) ? String(parentEntry.workingDirectory) : "";
                } catch (err2) {
                    wd = "";
                }
                root.exec(argv, wd);
                return;
            }
        }
        if (act.execute)
            act.execute();
    }

    function openUrl(target) {
        const t = String(target || "");
        if (!t)
            return;
        root.exec(["kioclient", "exec", t], "");
    }

    function openWithEntry(e, localTargets, rawUrls) {
        if (!e)
            return false;
        const expanded = root.entryCommandWithTargets(e, localTargets, rawUrls);
        if (expanded) {
            root.exec(expanded.argv, expanded.wd);
            return true;
        }
        if (e.id && DesktopEntries.byId(e.id)) {
            root.openWithDesktop(e.id, rawUrls && rawUrls.length > 0 ? rawUrls : localTargets);
            return true;
        }
        return false;
    }

    function openWithDesktop(desktopId, targets) {
        const id = String(desktopId || "");
        if (!id)
            return;
        if (root.isSelfId(id)) {
            DockBus.request("settings-open");
            return;
        }
        const desktop = id.endsWith(".desktop") ? id : (id + ".desktop");
        const args = Array.isArray(targets) ? targets : [];
        root.exec(["gtk-launch", desktop].concat(args), "");
    }
}
