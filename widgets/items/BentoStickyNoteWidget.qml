import QtQuick
import "../../tray/theme"
import "../../tray/components"
import ".."

// Tactile Bento Handwritten Sticky Note Card (2x2)
// Pastel warm yellow note with curled/peeled bottom-right corner shadow,
// handwritten brush/script typography, author/time footer, and inline "书写中..." editing.
Item {
    id: root
    property int widgetCols: 2
    property int widgetRows: 2
    property bool previewMode: false
    readonly property int cardRadius: 22

    property bool editing: false

    readonly property bool isLight: ThemeState.isLight
    readonly property bool hasKaiFont: Qt.fontFamilies().indexOf("AR PL UKai CN") >= 0
    readonly property string noteFont: hasKaiFont ? "AR PL UKai CN" : ThemeState.uiFont

    readonly property color paperFill: isLight ? "#FFF199" : "#352E13"
    readonly property color paperStroke: isLight ? "#E8D568" : "#52461C"
    readonly property color curlLight: isLight ? "#FFF9C8" : "#4E431B"
    readonly property color curlMid: isLight ? "#E9D35C" : "#3E3515"
    readonly property color inkText: isLight ? "#2B210E" : "#F6E9B8"
    readonly property color mutedInk: isLight ? "#7A6524" : "#C5B372"

    readonly property string shownText: previewMode
        ? "六点回家，\n冰箱里留了热汤！"
        : DesktopWidgetManager.bentoNoteText

    onIsLightChanged: noteCanvas.requestPaint()
    onWidthChanged: noteCanvas.requestPaint()
    onHeightChanged: noteCanvas.requestPaint()

    Component.onDestruction: {
        if (root.editing || noteInput.activeFocus)
            DesktopWidgetManager.setKeyboardFocus(false);
    }

    Connections {
        target: DesktopWidgetManager
        function onWantKeyboardFocusChanged() {
            if (!DesktopWidgetManager.wantKeyboardFocus && root.editing)
                root.commitEdit();
        }
    }

    function beginEdit() {
        if (root.previewMode)
            return;
        noteInput.text = DesktopWidgetManager.bentoNoteText;
        root.editing = true;
        DesktopWidgetManager.setKeyboardFocus(true);
        Qt.callLater(() => {
            noteInput.forceActiveFocus();
            noteInput.cursorPosition = noteInput.text.length;
        });
    }

    function commitEdit() {
        if (!root.editing)
            return;
        DesktopWidgetManager.updateBentoNote(noteInput.text);
        root.editing = false;
        noteInput.focus = false;
        DesktopWidgetManager.setKeyboardFocus(false);
    }

    // Sticky note sheet with realistic peeled/curled bottom-right corner
    Canvas {
        id: noteCanvas
        anchors.fill: parent
        antialiasing: true

        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);

            const w = width;
            const h = height;
            const r = root.cardRadius;
            const fold = 30;

            // 1. Soft shadow beneath peeled bottom-right corner
            ctx.save();
            ctx.beginPath();
            ctx.moveTo(w - fold - 4, h - 1);
            ctx.lineTo(w - 3, h - 3);
            ctx.lineTo(w - 1, h - fold - 4);
            ctx.closePath();
            ctx.fillStyle = root.isLight ? "rgba(80, 58, 10, 0.16)" : "rgba(0, 0, 0, 0.45)";
            ctx.fill();
            ctx.restore();

            // 2. Main sticky note polygon with rounded 3 corners + diagonal peel cut
            ctx.save();
            ctx.beginPath();
            ctx.moveTo(r, 0.5);
            ctx.lineTo(w - r, 0.5);
            ctx.quadraticCurveTo(w - 0.5, 0.5, w - 0.5, r);
            ctx.lineTo(w - 0.5, h - fold);
            ctx.lineTo(w - fold, h - 0.5);
            ctx.lineTo(r, h - 0.5);
            ctx.quadraticCurveTo(0.5, h - 0.5, 0.5, h - r);
            ctx.lineTo(0.5, r);
            ctx.quadraticCurveTo(0.5, 0.5, r, 0.5);
            ctx.closePath();

            ctx.fillStyle = root.paperFill;
            ctx.fill();
            ctx.lineWidth = 1;
            ctx.strokeStyle = root.paperStroke;
            ctx.stroke();

            // 3. Curled triangular paper flap + cast shadow onto note face
            ctx.beginPath();
            ctx.moveTo(w - fold, h - 0.5);
            ctx.quadraticCurveTo(w - fold - 3, h - fold + 4, w - fold + 3, h - fold + 1);
            ctx.quadraticCurveTo(w - fold + 8, h - fold - 3, w - 0.5, h - fold);
            ctx.closePath();
            ctx.fillStyle = root.isLight ? "rgba(120, 92, 16, 0.12)" : "rgba(0, 0, 0, 0.30)";
            ctx.fill();

            const grad = ctx.createLinearGradient(w - fold, h - fold, w, h);
            grad.addColorStop(0, root.curlLight);
            grad.addColorStop(1, root.curlMid);

            ctx.beginPath();
            ctx.moveTo(w - fold, h - 0.5);
            ctx.quadraticCurveTo(w - fold + 2, h - fold + 2, w - 0.5, h - fold);
            ctx.lineTo(w - fold, h - 0.5);
            ctx.closePath();
            ctx.fillStyle = grad;
            ctx.fill();
            ctx.strokeStyle = root.paperStroke;
            ctx.lineWidth = 0.9;
            ctx.stroke();
            ctx.restore();
        }
    }

    // Subtle top adhesive strip tint
    Rectangle {
        x: 16
        y: 6
        width: parent.width - 32
        height: 4
        radius: 2
        color: root.isLight ? Qt.rgba(0.65, 0.50, 0.08, 0.09) : Qt.rgba(1, 1, 1, 0.05)
    }

    // Read-mode handwritten message body
    Item {
        visible: !root.editing
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: footerRow.top
        anchors.topMargin: 16
        anchors.leftMargin: 15
        anchors.rightMargin: 15
        anchors.bottomMargin: 6

        Text {
            anchors.fill: parent
            text: root.shownText
            wrapMode: Text.Wrap
            elide: Text.ElideRight
            font.family: root.noteFont
            font.pixelSize: root.hasKaiFont ? 17 : 15
            font.weight: root.hasKaiFont ? Font.DemiBold : Font.Medium
            lineHeight: 1.28
            color: root.inkText
        }

        MouseArea {
            anchors.fill: parent
            enabled: !root.previewMode
            cursorShape: Qt.PointingHandCursor
            onClicked: root.beginEdit()
        }
    }

    // Inline composing editor ("Writing..." state)
    Flickable {
        visible: root.editing
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: footerRow.top
        anchors.topMargin: 15
        anchors.leftMargin: 15
        anchors.rightMargin: 15
        anchors.bottomMargin: 6
        contentWidth: width
        contentHeight: Math.max(height, noteInput.implicitHeight)
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        TextEdit {
            id: noteInput
            width: parent.width
            wrapMode: TextEdit.Wrap
            font.family: root.noteFont
            font.pixelSize: root.hasKaiFont ? 16 : 14
            color: root.inkText
            selectionColor: root.isLight ? "#FDE047" : "#715E18"
            selectedTextColor: root.inkText

            onActiveFocusChanged: {
                if (!activeFocus && root.editing)
                    root.commitEdit();
            }

            Keys.onPressed: event => {
                if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                        && (event.modifiers & Qt.ControlModifier)) {
                    root.commitEdit();
                    event.accepted = true;
                } else if (event.key === Qt.Key_Escape) {
                    root.editing = false;
                    noteInput.focus = false;
                    DesktopWidgetManager.setKeyboardFocus(false);
                    event.accepted = true;
                }
            }
        }
    }

    // Bottom author avatar + timestamp / live "书写中..." status + save pill
    Item {
        id: footerRow
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: 14
        anchors.rightMargin: 36
        anchors.bottomMargin: 12
        height: 22

        Row {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            // Warm author avatar badge
            Rectangle {
                width: 20
                height: 20
                radius: 10
                color: root.isLight ? "#F59E0B" : "#D97706"

                Md3Icon {
                    anchors.centerIn: parent
                    name: root.editing ? "edit" : "face"
                    size: 13
                    fill: 1.0
                    color: "#FFFFFF"
                }
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.editing
                    ? "书写中..."
                    : (DesktopWidgetManager.bentoNoteAuthor + ", " + (root.previewMode ? "08:40" : DesktopWidgetManager.bentoNoteTime))
                font.family: ThemeState.uiFont
                font.features: ({ "tnum": 1 })
                font.pixelSize: 11
                font.weight: Font.DemiBold
                color: root.mutedInk
            }
        }

        // Save button during inline editing
        Rectangle {
            visible: root.editing
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            height: 20
            width: saveTxt.implicitWidth + 14
            radius: 10
            color: "#111315"

            Text {
                id: saveTxt
                anchors.centerIn: parent
                text: "保存"
                font.family: ThemeState.uiFont
                font.pixelSize: 10
                font.weight: Font.Bold
                color: "#FFFFFF"
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.commitEdit()
            }
        }
    }
}
