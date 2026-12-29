import QtQuick
import "../shared"

PopoverPlate {
    id: root

    property var dockView: null
    property bool opened: false
    property string newKind: "todo"

    readonly property int baseWidth: 372
    readonly property int baseHeight: 438
    readonly property int minPopupWidth: 310
    readonly property int minPopupHeight: 310
    property real overrideWidth: 0
    property real overrideHeight: 0

    width: overrideWidth > 0 ? overrideWidth : baseWidth
    height: overrideHeight > 0 ? overrideHeight : baseHeight
    radius: 26

    readonly property color hairlineCol: Theme.glassLight ? Qt.rgba(0, 0, 0, 0.075) : Qt.rgba(1, 1, 1, 0.09)
    readonly property color ringOutline: Theme.glassLight ? Qt.rgba(0, 0, 0, 0.13) : Qt.rgba(1, 1, 1, 0.16)
    readonly property color inkBg: Theme.glassLight ? "#14161A" : "#F5F7FA"
    readonly property color inkFg: Theme.glassLight ? "#FFFFFF" : "#111317"
    readonly property int todoTotal: NotesService.pendingTodoCount + NotesService.doneTodoCount
    readonly property real todoProgress: todoTotal > 0 ? (NotesService.doneTodoCount / todoTotal) : 0

    onOpenedChanged: {
        if (opened)
            NotesService.reload();
    }

    HoverHandler {
        onHoveredChanged: {
            if (root.dockView)
                root.dockView.overWidget = hovered;
        }
    }

    Item {
        anchors.fill: parent
        anchors.margins: 20

        // 1. Editorial Top Header: Ink Tabs + Compact Progress Ring + Clear Done
        Item {
            id: headerBar
            width: parent.width
            height: 32

            WidgetInkTabs {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                tabs: [
                    { id: "todo", title: "待办", activeDot: NotesService.pendingTodoCount > 0 },
                    { id: "note", title: "便签", activeDot: false }
                ]
                currentIndex: root.newKind === "todo" ? 0 : 1
                onSelected: (idx, item) => root.newKind = item.id
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8

                Row {
                    visible: root.todoTotal > 0
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: NotesService.doneTodoCount + "/" + root.todoTotal
                        color: Theme.textMuted
                        font.family: Theme.uiFont
                        font.features: ({ "tnum": 1 })
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }

                    WidgetRingGauge {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 24
                        height: 24
                        strokeWidth: 3.5
                        accentColor: Theme.accent
                        value: root.todoProgress
                    }
                }

                // Clear done button
                Rectangle {
                    visible: NotesService.doneTodoCount > 0
                    width: 30
                    height: 30
                    radius: 15
                    color: clearHover.hovered ? Theme.dangerTint : "transparent"
                    border.width: 1
                    border.color: clearHover.hovered ? Theme.dangerBorder : root.ringOutline

                    Text {
                        anchors.centerIn: parent
                        text: "delete_sweep"
                        font.family: Theme.symbolFont
                        font.pixelSize: 16
                        color: clearHover.hovered ? Theme.danger : Theme.textMuted
                    }

                    HoverHandler { id: clearHover; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: NotesService.clearDone()
                    }
                }

                WidgetPinButton {
                    dockView: root.dockView
                    buttonSize: 30
                }
            }
        }

        Column {
            anchors.top: headerBar.bottom
            anchors.topMargin: 14
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            spacing: 12

            // 2. Clean Pill Input Bar
            Rectangle {
                width: parent.width
                height: 38
                radius: 19
                color: Theme.wellInCard
                border.width: entryInput.activeFocus ? 1.5 : 0
                border.color: root.inkBg

                TextInput {
                    id: entryInput
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    anchors.right: saveBtn.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.text
                    font.family: Theme.uiFont
                    font.pixelSize: 12
                    clip: true
                    onAccepted: {
                        if (text.trim() !== "") {
                            NotesService.add(root.newKind, text);
                            text = "";
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.newKind === "todo" ? "新增待办，回车保存（双击可编辑）" : "写一条便签，回车保存…"
                        color: Theme.textMuted
                        font.family: Theme.uiFont
                        font.pixelSize: 12
                        visible: entryInput.text === "" && !entryInput.activeFocus
                    }
                }

                Rectangle {
                    id: saveBtn
                    width: 28
                    height: 28
                    radius: 14
                    anchors.right: parent.right
                    anchors.rightMargin: 5
                    anchors.verticalCenter: parent.verticalCenter
                    color: root.inkBg

                    Text {
                        anchors.centerIn: parent
                        text: "add"
                        font.family: Theme.symbolFont
                        font.pixelSize: 17
                        color: root.inkFg
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (entryInput.text.trim() !== "") {
                                NotesService.add(root.newKind, entryInput.text);
                                entryInput.text = "";
                            }
                        }
                    }
                }
            }

            Rectangle { width: parent.width; height: 1; color: root.hairlineCol }

            // 3. Airy Hairline-Separated Items List directly on canvas
            ListView {
                width: parent.width
                height: Math.max(80, parent.height - 62)
                clip: true
                spacing: 2
                model: NotesService.items

                delegate: Rectangle {
                    required property var modelData
                    readonly property bool isTodo: modelData.kind === "todo"

                    width: ListView.view ? ListView.view.width : 332
                    height: Math.max(44, textWrap.height + 18)
                    radius: 12
                    color: modelData.pinned
                        ? Theme.wellInCard
                        : (rowHover.hovered ? Theme.wellInCard : "transparent")

                    HoverHandler { id: rowHover }

                    // Circular checkbox / note glyph
                    Rectangle {
                        id: checkBox
                        width: 20
                        height: 20
                        radius: 10
                        anchors.left: parent.left
                        anchors.leftMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        color: (isTodo && modelData.done) ? root.inkBg : "transparent"
                        border.width: isTodo ? 1.5 : 0
                        border.color: (isTodo && modelData.done) ? root.inkBg : root.ringOutline

                        Text {
                            anchors.centerIn: parent
                            text: isTodo ? (modelData.done ? "check" : "") : "notes"
                            font.family: Theme.symbolFont
                            font.pixelSize: isTodo ? 14 : 16
                            color: isTodo ? root.inkFg : Theme.textMuted
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: isTodo
                            cursorShape: isTodo ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: NotesService.toggle(modelData.id)
                        }
                    }

                    Item {
                        id: textWrap
                        property bool editing: false
                        anchors.left: checkBox.right
                        anchors.leftMargin: 10
                        anchors.right: pinBtn.left
                        anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        height: Math.max(20, editing ? editField.implicitHeight : itemText.implicitHeight)

                        Text {
                            id: itemText
                            visible: !textWrap.editing
                            width: parent.width
                            text: modelData.text
                            wrapMode: Text.Wrap
                            color: (isTodo && modelData.done) ? Theme.textMuted : Theme.text
                            font.family: Theme.uiFont
                            font.pixelSize: 13
                            font.weight: modelData.pinned ? Font.DemiBold : Font.Normal
                            font.strikeout: isTodo && modelData.done
                            renderType: Text.QtRendering

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.IBeamCursor
                                onDoubleClicked: {
                                    editField.text = modelData.text;
                                    textWrap.editing = true;
                                    Qt.callLater(() => editField.forceActiveFocus());
                                }
                            }
                        }

                        TextInput {
                            id: editField
                            visible: textWrap.editing
                            width: parent.width
                            color: Theme.text
                            wrapMode: TextEdit.Wrap
                            font.family: Theme.uiFont
                            font.pixelSize: 13
                            onAccepted: {
                                NotesService.update(modelData.id, text);
                                textWrap.editing = false;
                            }
                            Keys.onEscapePressed: textWrap.editing = false
                            onActiveFocusChanged: {
                                if (!activeFocus && textWrap.editing) {
                                    NotesService.update(modelData.id, text);
                                    textWrap.editing = false;
                                }
                            }
                        }
                    }

                    // Pin to capsule button
                    Rectangle {
                        id: pinBtn
                        width: 26
                        height: 26
                        radius: 13
                        anchors.right: rmBtn.left
                        anchors.rightMargin: 2
                        anchors.verticalCenter: parent.verticalCenter
                        color: modelData.pinned
                            ? root.inkBg
                            : (pinHover.hovered ? Theme.wellInCard : "transparent")
                        opacity: (modelData.pinned || rowHover.hovered || pinHover.hovered) ? 1.0 : 0.25

                        Text {
                            anchors.centerIn: parent
                            text: "push_pin"
                            font.family: Theme.symbolFont
                            font.pixelSize: 14
                            color: modelData.pinned ? root.inkFg : Theme.textMuted
                        }

                        HoverHandler { id: pinHover; cursorShape: Qt.PointingHandCursor }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: NotesService.pin(modelData.id)
                        }
                    }

                    // Delete button
                    Rectangle {
                        id: rmBtn
                        width: 24
                        height: 24
                        radius: 12
                        anchors.right: parent.right
                        anchors.rightMargin: 4
                        anchors.verticalCenter: parent.verticalCenter
                        color: rmHover.hovered ? Theme.dangerTint : "transparent"
                        opacity: (rowHover.hovered || rmHover.hovered) ? 1.0 : 0.22

                        Text {
                            anchors.centerIn: parent
                            text: "close"
                            font.family: Theme.symbolFont
                            font.pixelSize: 14
                            color: rmHover.hovered ? Theme.danger : Theme.textMuted
                        }

                        HoverHandler { id: rmHover; cursorShape: Qt.PointingHandCursor }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: NotesService.remove(modelData.id)
                        }
                    }
                }

                Column {
                    anchors.centerIn: parent
                    visible: NotesService.items.length === 0
                    spacing: 6

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "edit_note"
                        font.family: Theme.symbolFont
                        font.pixelSize: 28
                        color: Theme.textMuted
                        opacity: 0.45
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "暂无记录，上方输入回车新增\n点击图钉可将重要条目置顶到胶囊"
                        horizontalAlignment: Text.AlignHCenter
                        color: Theme.textMuted
                        font.family: Theme.uiFont
                        font.pixelSize: 12
                    }
                }
            }
        }
    }
}
