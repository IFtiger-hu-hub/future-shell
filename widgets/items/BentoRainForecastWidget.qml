import QtQuick
import "../../tray/theme"
import "../../dock" as DockMod
import ".."

// Tactile Bento Hyperlocal Rain Forecast Card (2x2)
// Time/status readout, warm yellow umbrella illustration, diagonal sky-blue raindrop stage,
// and interactive bottom hourly timeline scrubber.
BentoCard {
    id: root
    widgetCols: 2
    widgetRows: 2

    property int selectedIdx: 0

    readonly property var slots: {
        const live = (!root.previewMode && DockMod.WidgetService.hourlyList && DockMod.WidgetService.hourlyList.length >= 4)
            ? DockMod.WidgetService.hourlyList.slice(0, 6)
            : null;
        if (!live) {
            return [
                { time: "10:50", label: "10", temp: 19, code: 61, pop: 78, precip: 1.2 },
                { time: "11:00", label: "11", temp: 18, code: 61, pop: 62, precip: 0.8 },
                { time: "12:00", label: "12", temp: 19, code: 51, pop: 32, precip: 0.2 },
                { time: "13:00", label: "13", temp: 21, code: 2,  pop: 10, precip: 0.0 },
                { time: "14:00", label: "14", temp: 22, code: 1,  pop: 0,  precip: 0.0 },
                { time: "15:00", label: "15", temp: 22, code: 0,  pop: 0,  precip: 0.0 }
            ];
        }
        const nowH = (DockMod.WidgetService.now || new Date()).getHours();
        return live.map((it, idx) => {
            const c = Number(it.code) || 0;
            const hasPop = (it.pop !== undefined && it.pop !== null);
            const fallbackPop = (c >= 61 ? 75 : (c >= 51 ? 45 : (c === 3 ? 15 : 0)));
            const popVal = hasPop ? Math.max(0, Math.min(100, Number(it.pop) || 0)) : fallbackPop;
            const tStr = String(it.time || "");
            const hShort = (idx === 0) ? String(nowH).padStart(2, "0") : (tStr.slice(0, 2) || String((nowH + idx) % 24).padStart(2, "0"));
            return {
                time: idx === 0 ? "现在" : tStr,
                label: hShort,
                temp: Math.round(Number(it.temp) || 20),
                code: c,
                pop: popVal,
                precip: Number(it.precip) || 0
            };
        });
    }

    readonly property var activeSlot: {
        const arr = root.slots;
        const idx = Math.max(0, Math.min(arr.length - 1, root.selectedIdx));
        return arr[idx] || { time: "现在", label: "12", temp: 20, code: 0, pop: 0, precip: 0 };
    }

    readonly property bool isWet: activeSlot.pop >= 28 || activeSlot.code >= 51
    readonly property int rainIntensity: {
        if (!isWet)
            return 0;
        if (activeSlot.pop >= 65 || activeSlot.code >= 63)
            return 3;
        if (activeSlot.pop >= 42 || activeSlot.code >= 61)
            return 2;
        return 1;
    }

    readonly property int nextWetIdx: {
        const arr = root.slots;
        for (let i = 0; i < arr.length; i++) {
            if (arr[i].pop >= 28 || arr[i].code >= 51)
                return i;
        }
        return -1;
    }

    readonly property string heroTitle: {
        if (root.previewMode && root.selectedIdx === 0)
            return "10:50";
        if (root.isWet)
            return root.activeSlot.time === "现在" ? "降雨中" : root.activeSlot.time;
        return "晴燥 " + root.activeSlot.temp + "°";
    }

    readonly property string heroSubtitle: {
        if (root.previewMode && root.selectedIdx === 0)
            return "预计阵雨约 15 分钟";
        if (root.isWet) {
            if (root.activeSlot.precip > 0)
                return "降水 " + root.activeSlot.pop + "% · " + root.activeSlot.precip + " mm";
            return "降水概率 " + root.activeSlot.pop + "% · 备伞出行";
        }
        if (root.nextWetIdx > root.selectedIdx)
            return root.slots[root.nextWetIdx].time + " 前后有降水";
        const city = (!root.previewMode && DockMod.WidgetService.weatherReady) ? DockMod.WidgetService.cityName : "";
        return (city ? (city + " · ") : "") + "未来数小时无雨";
    }

    onRainIntensityChanged: rainCanvas.requestPaint()
    onSelectedIdxChanged: rainCanvas.requestPaint()
    onIsLightChanged: {
        umbrellaCanvas.requestPaint();
        rainCanvas.requestPaint();
    }

    // 1. Top row: Time / Dry readout + Warm Yellow Umbrella icon
    Item {
        id: headerBox
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: 13
        anchors.leftMargin: 14
        anchors.rightMargin: 13
        height: 44

        Column {
            anchors.left: parent.left
            anchors.top: parent.top
            width: parent.width - 42
            spacing: 2

            Text {
                width: parent.width
                elide: Text.ElideRight
                text: root.heroTitle
                font.family: ThemeState.uiFont
                font.features: ({ "tnum": 1 })
                font.pixelSize: 22
                font.weight: Font.Bold
                lineHeight: 0.95
                color: root.inkColor
            }

            Text {
                width: parent.width
                elide: Text.ElideRight
                text: root.heroSubtitle
                font.family: ThemeState.uiFont
                font.features: ({ "tnum": 1 })
                font.pixelSize: 11
                font.weight: Font.Medium
                color: root.mutedColor
            }
        }

        // Tactile Warm Yellow Umbrella illustration
        Item {
            anchors.right: parent.right
            anchors.top: parent.top
            width: 36
            height: 36
            rotation: root.isWet ? 14 : 0
            Behavior on rotation { NumberAnimation { duration: 240; easing.type: Easing.OutBack } }

            Canvas {
                id: umbrellaCanvas
                anchors.fill: parent
                antialiasing: true
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);

                    const cx = width * 0.5;
                    const strokeInk = root.isLight ? "#1F2329" : "#E5E7EB";

                    // Top tip & J-handle shaft
                    ctx.strokeStyle = strokeInk;
                    ctx.lineWidth = 2.0;
                    ctx.lineCap = "round";
                    ctx.beginPath();
                    ctx.moveTo(cx, 5);
                    ctx.lineTo(cx, 27);
                    ctx.arc(cx - 3.2, 27, 3.2, 0, Math.PI, false);
                    ctx.stroke();

                    // Warm yellow scalloped canopy
                    ctx.fillStyle = "#FACC15";
                    ctx.beginPath();
                    ctx.arc(cx, 18, 13, Math.PI, 0, false);
                    ctx.quadraticCurveTo(cx + 8.6, 15.5, cx + 4.3, 18.5);
                    ctx.quadraticCurveTo(cx, 15.5, cx - 4.3, 18.5);
                    ctx.quadraticCurveTo(cx - 8.6, 15.5, cx - 13, 18);
                    ctx.closePath();
                    ctx.fill();

                    // Subtle canopy highlight rib
                    ctx.strokeStyle = "rgba(255,255,255,0.55)";
                    ctx.lineWidth = 1.2;
                    ctx.beginPath();
                    ctx.arc(cx, 18, 9.5, Math.PI * 1.18, Math.PI * 1.52, false);
                    ctx.stroke();
                }
            }

            MouseArea {
                anchors.fill: parent
                enabled: !root.previewMode
                cursorShape: Qt.PointingHandCursor
                onClicked: DockMod.WidgetService.refreshWeather(true)
            }
        }
    }

    // 2. Diagonal Sky-Blue Raindrop Stage
    Canvas {
        id: rainCanvas
        anchors.top: headerBox.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: scrubberBox.top
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        anchors.topMargin: 2
        anchors.bottomMargin: 2
        antialiasing: true

        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);

            const lvl = root.rainIntensity;
            if (lvl === 0) {
                // Calm dry dotted horizon line + warm sun dot
                ctx.fillStyle = root.isLight ? "#FDE047" : "#CA8A04";
                ctx.beginPath();
                ctx.arc(width * 0.5, height * 0.46, 10, 0, Math.PI * 2);
                ctx.fill();

                ctx.strokeStyle = root.isLight ? "#E5E7EB" : "#2D323C";
                ctx.lineWidth = 1.5;
                ctx.setLineDash([3, 4]);
                ctx.beginPath();
                ctx.moveTo(10, height * 0.72);
                ctx.lineTo(width - 10, height * 0.72);
                ctx.stroke();
                ctx.setLineDash([]);
                return;
            }

            // Diagonal raindrop streaks (density scales with rainIntensity 1..3)
            const drops = [
                [0.14, 0.22, 13], [0.30, 0.14, 15], [0.48, 0.26, 14], [0.66, 0.16, 16], [0.84, 0.24, 13],
                [0.20, 0.56, 14], [0.39, 0.50, 16], [0.58, 0.58, 15], [0.76, 0.48, 14],
                [0.10, 0.50, 11], [0.50, 0.10, 12], [0.89, 0.54, 12], [0.32, 0.74, 10], [0.68, 0.74, 11]
            ];
            const count = lvl === 1 ? 5 : (lvl === 2 ? 9 : drops.length);

            ctx.lineCap = "round";
            ctx.lineWidth = lvl === 3 ? 2.6 : 2.2;

            for (let i = 0; i < count; i++) {
                const d = drops[i];
                const x1 = d[0] * width;
                const y1 = d[1] * height;
                const len = d[2] * (lvl === 1 ? 0.8 : 1.0);
                const alpha = (i < 5) ? 0.92 : (i < 9 ? 0.70 : 0.48);
                ctx.strokeStyle = "rgba(47, 136, 255, " + alpha + ")";
                ctx.beginPath();
                ctx.moveTo(x1, y1);
                ctx.lineTo(x1 - len * 0.48, y1 + len);
                ctx.stroke();
            }
        }
    }

    // 3. Bottom Interactive Hourly Timeline Scrubber
    Item {
        id: scrubberBox
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        anchors.bottomMargin: 11
        height: 32

        readonly property int slotCount: Math.max(2, root.slots.length)
        readonly property real stepW: (width - 14) / (slotCount - 1)

        // Track bar
        Rectangle {
            id: trackBar
            anchors.top: parent.top
            anchors.topMargin: 6
            anchors.left: parent.left
            anchors.right: parent.right
            height: 6
            radius: 3
            color: root.subtleBg

            // Wet hour blue indicator segments along the track
            Repeater {
                model: root.slots
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    visible: modelData.pop >= 28 || modelData.code >= 51
                    x: Math.max(0, 7 + index * scrubberBox.stepW - scrubberBox.stepW * 0.35)
                    width: Math.min(trackBar.width - x, scrubberBox.stepW * 0.7)
                    height: parent.height
                    radius: 3
                    color: root.accentBlue
                    opacity: 0.38
                }
            }
        }

        // Solid Black/White Playhead Marker
        Rectangle {
            y: 1
            x: Math.round(7 + root.selectedIdx * scrubberBox.stepW - width * 0.5)
            width: 10
            height: 16
            radius: 5
            color: root.inkColor
            border.width: 1.5
            border.color: root.surfaceColor

            Behavior on x { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
        }

        // Hour numerals beneath track
        Item {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: 13

            Repeater {
                model: root.slots
                delegate: Text {
                    required property var modelData
                    required property int index
                    x: Math.round(7 + index * scrubberBox.stepW - implicitWidth * 0.5)
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.label
                    font.family: ThemeState.uiFont
                    font.features: ({ "tnum": 1 })
                    font.pixelSize: 10
                    font.weight: index === root.selectedIdx ? Font.Bold : Font.Medium
                    color: index === root.selectedIdx ? root.inkColor : root.faintColor
                }
            }
        }

        function scrubAt(mx) {
            const ratio = Math.max(0, Math.min(1, (mx - 7) / Math.max(1, width - 14)));
            root.selectedIdx = Math.round(ratio * (scrubberBox.slotCount - 1));
        }

        MouseArea {
            anchors.fill: parent
            enabled: !root.previewMode
            cursorShape: Qt.PointingHandCursor
            onPressed: mouse => scrubberBox.scrubAt(mouse.x)
            onPositionChanged: mouse => {
                if (pressed)
                    scrubberBox.scrubAt(mouse.x);
            }
        }
    }
}
