pragma Singleton

import Quickshell
import "../shared"

// Shared global catalog of visible desktop applications with precomputed
// pinyin initials and category groupings. Keeping this in a singleton avoids
// duplicate DesktopEntries scans and index copies across multi-screen instances.
Singleton {
    id: root

    readonly property var categoryDefs: [
        { key: "dev", label: "开发", icon: "code", match: ["Development", "IDE", "TextEditor"] },
        { key: "net", label: "网络", icon: "globe", match: ["Network", "WebBrowser", "Email", "Chat", "InstantMessaging"] },
        { key: "office", label: "办公", icon: "briefcase", match: ["Office", "WordProcessor", "Spreadsheet", "Presentation"] },
        { key: "media", label: "影音", icon: "film", match: ["AudioVideo", "Audio", "Video", "Music", "Player"] },
        { key: "graphics", label: "图像", icon: "image", match: ["Graphics", "Photography", "2DGraphics", "3DGraphics"] },
        { key: "game", label: "游戏", icon: "game", match: ["Game"] },
        { key: "edu", label: "教育", icon: "school", match: ["Education", "Science"] },
        { key: "utility", label: "工具", icon: "toolbox", match: ["Utility", "Accessibility", "Archiving", "Compression", "FileManager"] },
        { key: "system", label: "系统", icon: "sliders", match: ["Settings", "System", "Monitor", "PackageManager", "TerminalEmulator"] },
        { key: "other", label: "其他", icon: "box", match: [] }
    ]

    // Priority used to pick a single home category per app.
    readonly property var categoryPriority: ["dev", "game", "media", "graphics", "office", "edu", "net", "system", "utility"]

    function categoryOf(entry) {
        let cats = [];
        try {
            cats = entry.categories ? Array.prototype.slice.call(entry.categories) : [];
        } catch (e) {
            cats = [];
        }
        if (cats.length === 0)
            return "other";
        for (let p = 0; p < categoryPriority.length; p++) {
            const def = categoryDefs.find(d => d.key === categoryPriority[p]);
            for (let i = 0; i < def.match.length; i++) {
                if (cats.indexOf(def.match[i]) >= 0)
                    return def.key;
            }
        }
        return "other";
    }

    // One normalized record per visible desktop entry.
    readonly property var apps: {
        DesktopEntries.applications.values.length;
        Config.hiddenApps;
        const all = DesktopEntries.applications.values;
        const out = [];
        const seen = ({});
        for (let i = 0; i < all.length; i++) {
            const entry = all[i];
            if (!entry || entry.noDisplay)
                continue;
            const id = String(entry.id || "");
            const name = String(entry.name || id);
            if (!name || seen[id] || Config.isAppHidden(id))
                continue;
            seen[id] = true;
            let kw = "";
            try {
                kw = entry.keywords ? Array.prototype.join.call(entry.keywords, " ").toLowerCase() : "";
            } catch (e) {
                kw = "";
            }
            const generic = String(entry.genericName || "");
            const comment = String(entry.comment || "");
            out.push({
                entry: entry,
                id: id,
                name: name,
                nameLower: name.toLowerCase(),
                idLower: id.toLowerCase(),
                generic: generic,
                genericLower: generic.toLowerCase(),
                comment: comment,
                commentLower: comment.toLowerCase(),
                kw: kw,
                initials: Pinyin.initials(name),
                cat: root.categoryOf(entry)
            });
        }
        out.sort((a, b) => a.name.localeCompare(b.name, "zh-CN"));
        return out;
    }

    readonly property var categoryCounts: {
        const counts = ({});
        for (let i = 0; i < apps.length; i++)
            counts[apps[i].cat] = (counts[apps[i].cat] || 0) + 1;
        return counts;
    }

    readonly property var visibleCategories: categoryDefs.filter(d => (categoryCounts[d.key] || 0) > 0)
}
