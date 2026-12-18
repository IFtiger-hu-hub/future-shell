pragma Singleton

import Quickshell

// Tiny KConfig reader. Group keys keep the raw bracket header, so a nested
// Plasma group is the concatenation of its parents.
Singleton {
    function parse(text) {
        const groups = ({});
        let current = "";
        const lines = String(text ?? "").split("\n");
        for (const raw of lines) {
            const line = raw.trim();
            if (line === "" || line.startsWith("#") || line.startsWith(";"))
                continue;
            if (line.startsWith("[") && line.endsWith("]")) {
                current = line;
                if (groups[current] === undefined)
                    groups[current] = ({});
                continue;
            }
            if (current === "")
                continue;
            const eq = line.indexOf("=");
            if (eq < 0)
                continue;
            groups[current][line.slice(0, eq).trim()] = line.slice(eq + 1);
        }
        return groups;
    }

    function splitList(value) {
        if (!value)
            return [];
        return String(value).replace(/\\,/g, ",").split(",").map(s => s.trim()).filter(s => s !== "");
    }
}
