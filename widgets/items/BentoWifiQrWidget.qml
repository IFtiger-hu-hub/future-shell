import QtQuick
import "../../tray/theme"
import "../../tray/services"
import "../../tray/components"
import "../../shared/QrMatrix.js" as QrEngine
import ".."

// Tactile Bento Guest Wi-Fi & Quick Clipboard QR Card (2x2)
// Pure-JS bit-exact QR matrix framed by 4 warm yellow rounded corner viewfinder brackets,
// centered icon badge, mode toggle (Wi-Fi / Clipboard), and live connection caption.
BentoCard {
    id: root
    widgetCols: 2
    widgetRows: 2

    property bool editingPass: false

    Component.onDestruction: {
        if (root.editingPass || passInput.activeFocus)
            DesktopWidgetManager.setKeyboardFocus(false);
    }

    Connections {
        target: DesktopWidgetManager
        function onWantKeyboardFocusChanged() {
            if (!DesktopWidgetManager.wantKeyboardFocus && root.editingPass) {
                root.editingPass = false;
                passInput.focus = false;
            }
        }
    }

    readonly property bool isWifiMode: root.previewMode || DesktopWidgetManager.bentoQrMode !== "clipboard"
    readonly property string liveSsid: root.previewMode
        ? "Future_Guest"
        : (SystemServices.wifiSsid || "Future_WiFi")

    function _escWifi(str) {
        return String(str || "").replace(/([\\;,:"])/g, "\\$1");
    }

    readonly property string latestClipText: {
        const list = SystemServices.clipboardHistory || [];
        for (let i = 0; i < list.length; i++) {
            const it = list[i];
            if (it && it.kind !== "image" && typeof it.text === "string" && it.text.trim() !== "")
                return it.text.trim().slice(0, 110);
        }
        return "https://github.com/IFtiger-hu-hub/future-shell";
    }

    readonly property string qrPayload: {
        if (root.isWifiMode) {
            const p = root.previewMode ? "88888888" : DesktopWidgetManager.bentoWifiPass;
            if (p && p.length > 0)
                return "WIFI:T:WPA;S:" + _escWifi(root.liveSsid) + ";P:" + _escWifi(p) + ";;";
            return "WIFI:T:nopass;S:" + _escWifi(root.liveSsid) + ";;";
        }
        return root.latestClipText;
    }

    readonly property var qrData: QrEngine.encode(qrPayload)

    onQrPayloadChanged: qrCanvas.requestPaint()
    onIsLightChanged: {
        bracketCanvas.requestPaint();
        qrCanvas.requestPaint();
    }

    function openPassEditor() {
        if (root.previewMode)
            return;
        passInput.text = DesktopWidgetManager.bentoWifiPass;
        root.editingPass = true;
        DesktopWidgetManager.setKeyboardFocus(true);
        Qt.callLater(() => passInput.forceActiveFocus());
    }

    function savePassEditor() {
        if (!root.editingPass)
            return;
        DesktopWidgetManager.setBentoWifiPass(passInput.text.trim());
        root.editingPass = false;
        passInput.focus = false;
        DesktopWidgetManager.setKeyboardFocus(false);
    }

    // Subtle top mode switch & Wi-Fi password key button
    Item {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: 9
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        height: 18
        z: 3

        Rectangle {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            height: 18
            width: modeTxt.implicitWidth + 12
            radius: 9
            color: root.subtleBg

            Text {
                id: modeTxt
                anchors.centerIn: parent
                text: root.isWifiMode ? "Wi-Fi 访客码" : "剪贴板快扫"
                font.family: ThemeState.uiFont
                font.pixelSize: 10
                font.weight: Font.Bold
                color: root.mutedColor
            }

            MouseArea {
                anchors.fill: parent
                enabled: !root.previewMode
                cursorShape: Qt.PointingHandCursor
                onClicked: DesktopWidgetManager.setBentoQrMode(root.isWifiMode ? "clipboard" : "wifi")
            }
        }

        // Set Wi-Fi QR password icon button
        Rectangle {
            visible: root.isWifiMode && !root.previewMode
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 18
            height: 18
            radius: 9
            color: DesktopWidgetManager.bentoWifiPass !== "" ? root.accentYellowSoft : root.subtleBg

            Md3Icon {
                anchors.centerIn: parent
                name: "key"
                size: 11
                color: DesktopWidgetManager.bentoWifiPass !== "" ? "#B45309" : root.mutedColor
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (root.editingPass)
                        root.savePassEditor();
                    else
                        root.openPassEditor();
                }
            }
        }
    }

    // Center QR stage with 4 Warm Yellow rounded corner viewfinder brackets
    Item {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: 31
        width: 118
        height: 118

        // 4 Warm Yellow rounded corner-bracket viewfinders
        Canvas {
            id: bracketCanvas
            anchors.fill: parent
            antialiasing: true

            onPaint: {
                const ctx = getContext("2d");
                ctx.clearRect(0, 0, width, height);

                const w = width;
                const h = height;
                const arm = 20;
                const r = 9;
                const pad = 2.5;

                ctx.strokeStyle = "#FACC15";
                ctx.lineWidth = 3.2;
                ctx.lineCap = "round";

                // Top-left
                ctx.beginPath();
                ctx.moveTo(pad, pad + arm);
                ctx.lineTo(pad, pad + r);
                ctx.quadraticCurveTo(pad, pad, pad + r, pad);
                ctx.lineTo(pad + arm, pad);
                ctx.stroke();

                // Top-right
                ctx.beginPath();
                ctx.moveTo(w - pad - arm, pad);
                ctx.lineTo(w - pad - r, pad);
                ctx.quadraticCurveTo(w - pad, pad, w - pad, pad + r);
                ctx.lineTo(w - pad, pad + arm);
                ctx.stroke();

                // Bottom-left
                ctx.beginPath();
                ctx.moveTo(pad, h - pad - arm);
                ctx.lineTo(pad, h - pad - r);
                ctx.quadraticCurveTo(pad, h - pad, pad + r, h - pad);
                ctx.lineTo(pad + arm, h - pad);
                ctx.stroke();

                // Bottom-right
                ctx.beginPath();
                ctx.moveTo(w - pad - arm, h - pad);
                ctx.lineTo(w - pad - r, h - pad);
                ctx.quadraticCurveTo(w - pad, h - pad, w - pad, h - pad - r);
                ctx.lineTo(w - pad, h - pad - arm);
                ctx.stroke();
            }
        }

        // White quiet-zone backing plate ensures dark-mode QR codes remain reliably scannable
        Rectangle {
            anchors.centerIn: parent
            width: 104
            height: 104
            radius: 8
            color: "#FFFFFF"

            // Crisp scannable QR matrix Canvas
            Canvas {
                id: qrCanvas
                anchors.centerIn: parent
                width: 96
                height: 96
                antialiasing: false

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);

                    const q = root.qrData;
                    if (!q || !q.modules || q.size <= 0)
                        return;

                    const n = q.size;
                    const cell = width / n;
                    ctx.fillStyle = "#111315";

                    for (let r = 0; r < n; r++) {
                        const row = q.modules[r];
                        for (let c = 0; c < n; c++) {
                            if (row[c]) {
                                const x0 = Math.floor(c * cell);
                                const y0 = Math.floor(r * cell);
                                const x1 = Math.floor((c + 1) * cell);
                                const y1 = Math.floor((r + 1) * cell);
                                ctx.fillRect(x0, y0, Math.max(1, x1 - x0), Math.max(1, y1 - y0));
                            }
                        }
                    }
                }
            }
        }

        // Small center Wi-Fi / Link glyph badge (only on Version >= 2 with Level-M 15% EC)
        Rectangle {
            visible: !!(root.qrData && root.qrData.version >= 2 && root.qrData.ecLevel === "M")
            anchors.centerIn: parent
            width: 18
            height: 18
            radius: 5
            color: "#FFFFFF"
            border.width: 1.5
            border.color: "#FFFFFF"

            Md3Icon {
                anchors.centerIn: parent
                name: root.isWifiMode ? "wifi" : "qr_code_2"
                size: 12
                weight: 700
                color: "#111315"
            }
        }
    }

    // Bottom status caption or inline Wi-Fi password editor
    Item {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        anchors.bottomMargin: 9
        height: 24

        // Normal status caption
        Row {
            visible: !root.editingPass
            anchors.centerIn: parent
            spacing: 5

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 7
                height: 7
                radius: 3.5
                color: (root.previewMode || !root.isWifiMode || (SystemServices.wifiEnabled && SystemServices.wifiSsid !== ""))
                    ? root.accentGreen
                    : root.faintColor
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(144, implicitWidth)
                elide: Text.ElideRight
                text: {
                    if (root.previewMode)
                        return "扫码连接访客 Wi-Fi";
                    if (root.isWifiMode)
                        return SystemServices.wifiSsid ? ("扫码连 " + SystemServices.wifiSsid) : "点击钥匙填热点密码";
                    return root.latestClipText;
                }
                font.family: ThemeState.uiFont
                font.pixelSize: 11
                font.weight: Font.DemiBold
                color: root.inkColor
            }
        }

        // Inline Wi-Fi password input pill
        Rectangle {
            visible: root.editingPass
            anchors.fill: parent
            radius: 12
            color: root.subtleBg
            border.width: 1
            border.color: root.accentYellow

            TextInput {
                id: passInput
                anchors.fill: parent
                anchors.leftMargin: 9
                anchors.rightMargin: 36
                verticalAlignment: TextInput.AlignVCenter
                font.family: ThemeState.uiFont
                font.pixelSize: 11
                color: root.inkColor
                clip: true

                Text {
                    visible: passInput.text === ""
                    anchors.verticalCenter: parent.verticalCenter
                    text: "输入 Wi-Fi 密码回车..."
                    font.family: ThemeState.uiFont
                    font.pixelSize: 10
                    color: root.faintColor
                }

                Keys.onReturnPressed: root.savePassEditor()
                Keys.onEnterPressed: root.savePassEditor()
                Keys.onEscapePressed: {
                    root.editingPass = false;
                    passInput.focus = false;
                    DesktopWidgetManager.setKeyboardFocus(false);
                }
            }

            Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: 3
                anchors.verticalCenter: parent.verticalCenter
                width: 28
                height: 18
                radius: 9
                color: root.inkColor

                Text {
                    anchors.centerIn: parent
                    text: "好"
                    font.family: ThemeState.uiFont
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    color: root.surfaceColor
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.savePassEditor()
                }
            }
        }
    }
}
