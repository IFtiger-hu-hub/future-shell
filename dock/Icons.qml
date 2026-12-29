pragma Singleton

import Quickshell

// Icon names become a short list of image sources. Absolute paths, theme
// lookups and a generic fallback stay in that order so a missing name never
// draws a blank cell.
Singleton {
    id: root

    // Store caches inside a plain JS object on a readonly property so lookups
    // mutating cache slots never re-trigger QML property bindings.
    readonly property var _cache: ({
        appGen: -1,
        themed: ({}),
        themedN: 0,
        entry: ({}),
        entryN: 0
    })

    function ensureCacheFresh() {
        const gen = DesktopEntries.applications.values.length;
        const c = root._cache;
        if (gen !== c.appGen) {
            c.appGen = gen;
            c.themed = ({});
            c.themedN = 0;
            c.entry = ({});
            c.entryN = 0;
        }
        return c;
    }

    function themed(name) {
        if (!name)
            return "";
        let value = String(name).trim();
        if (!value)
            return "";
        if (value.startsWith("image:"))
            return value;
        if (value.startsWith("file://")) {
            const local = value.slice(7);
            if (local.startsWith("/"))
                return value;
            value = local;
        } else if (value.startsWith("file:")) {
            const rest = value.slice(5);
            if (rest.startsWith("/"))
                return "file://" + rest;
            value = rest;
        }
        if (!value)
            return "";
        if (value.startsWith("/"))
            return "file://" + value;
        const c = ensureCacheFresh();
        if (Object.prototype.hasOwnProperty.call(c.themed, value))
            return c.themed[value];
        const path = Quickshell.iconPath(value, true);
        const resolved = path ? (path.startsWith("file:") || path.startsWith("image:") || path.startsWith("/") ? (path.startsWith("/") ? "file://" + path : path) : path) : "";
        if (c.themedN >= 512) {
            c.themed = ({});
            c.themedN = 0;
        }
        c.themed[value] = resolved;
        c.themedN++;
        return resolved;
    }

    function named(names) {
        const out = [];
        const push = url => {
            if (url && out.indexOf(url) < 0)
                out.push(url);
        };
        for (const name of names)
            push(root.themed(name));
        for (const generic of ["application-x-executable", "application-default-icon"])
            push(root.themed(generic));
        return out;
    }

    function forEntry(entry) {
        if (!entry)
            return root.named([]);
        const c = ensureCacheFresh();
        const id = entry.id ? String(entry.id) : "";
        const icon = String(entry.icon ?? "");
        const key = id + "|" + icon;
        if (Object.prototype.hasOwnProperty.call(c.entry, key))
            return c.entry[key];

        const names = [];
        const add = name => {
            if (name && names.indexOf(name) < 0)
                names.push(name);
        };
        add(icon);
        if (icon.startsWith("/")) {
            const file = icon.slice(icon.lastIndexOf("/") + 1);
            const dot = file.lastIndexOf(".");
            add(dot > 0 ? file.slice(0, dot) : file);
        }
        if (id) {
            add(id);
            if (id.indexOf(".") >= 0)
                add(id.slice(id.lastIndexOf(".") + 1).toLowerCase());
        }
        const resolved = root.named(names);
        if (c.entryN >= 512) {
            c.entry = ({});
            c.entryN = 0;
        }
        c.entry[key] = resolved;
        c.entryN++;
        return resolved;
    }
}
