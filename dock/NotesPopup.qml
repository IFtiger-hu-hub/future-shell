import QtQuick
import "../shared"

PopoverPlate {
    id: root

    property var dockView: null
    property bool opened: false
    property string newKind: "todo"

    width: 364
    height: 424
    radius: 22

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
        anchors.margins: 16

        // 1. Native 32px Top Header
        Item {
            id: headerBar
            width: parent.width
            height: 32

            Rectangle {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                height: 32
                width: titleRow.implicitWidth + 20
                radius: 11
                color: Theme.pillBg
                border.width: 1
                border.color: Theme.pillBorder

                Row {
                    id: titleRow
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "task_alt"
                        font.family: Theme.symbolFont
                        font.pixelSize: 16
                        color: Theme.accent
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "随手记"
                        color: Theme.text
                        font.family: Theme.uiFont
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        font.hintingPreference: Font.PreferNoHinting
                        renderType: Text.QtRendering
                    }
                    Text {
                        visible: NotesService.pendingTodoCount > 0
                        anchors.verticalCenter: parent.verticalCenter
                        text: NotesService.pendingTodoCount + " 待办"
                        color: Theme.textMuted
                        font.family: Theme.uiFont
                        font.pixelSize: 10
                    }
                }
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                // Clear done button
                Rectangle {
                    visible: NotesService.doneTodoCount > 0
                    width: 32
                    height: 32
                    radius: 10
                    color: clearHover.hovered ? Theme.dangerTint : Theme.pillBg
                    border.width: 1
                    border.color: clearHover.hovered ? Theme.dangerBorder : Theme.pillBorder

                    Text {
                        anchors.centerIn: parent
                        text: "delete_sweep"
                        font.family: Theme.symbolFont
                        font.pixelSize: 17
                        color: clearHover.hovered ? Theme.danger : Theme.textMuted
                    }

                    HoverHandler { id: clearHover; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: NotesService.clearDone()
                    }
                }

                // Segmented toggle: Todo / Note
                Rectangle {
                    height: 32
                    width: 96
                    radius: 10
                    color: Theme.pillBg
                    border.width: 1
                    border.color: Theme.pillBorder

                    Row {
                        anchors.fill: parent
                        anchors.margins: 3
                        spacing: 2

                        Repeater {
                            model: [
                                { id: "todo", label: "待办" },
                                { id: "note", label: "便签" }
                            ]
                            delegate: Rectangle {
                                required property var modelData
                                readonly property bool sel: root.newKind === modelData.id
                                width: (parent.width - 2) * 0.5
                                height: parent.height
                                radius: 7
                                color: sel ? Theme.accent : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    color: sel ? "#FFFFFF" : Theme.textMuted
                                    font.family: Theme.uiFont
                                    font.pixelSize: 11
                                    font.weight: sel ? Font.DemiBold : Font.Medium
                                    font.hintingPreference: Font.PreferNoHinting
                                    renderType: Text.QtRendering
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.newKind = modelData.id
                                }
                            }
                        }
                    }
                }
            }
        }

        Column {
            anchors.top: headerBar.bottom
            anchors.topMargin: 10
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            spacing: 10

            // 2. Input bar
            Rectangle {
                width: parent.width
                height: 36
                radius: 11
                color: Theme.pillBg
                border.width: 1
                border.color: entryInput.activeFocus ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.50) : Theme.pillBorder

                TextInput {
                    id: entryInput
                    anchors.left: parent.left
                    anchors.leftMargin: 12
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
                        text: root.newKind === "todo" ? "新增待办，回车保存（双击条目可编辑）" : "写一条便签，回车保存…"
                        color: Theme.textMuted
                        font.family: Theme.uiFont
                        font.pixelSize: 11
                        visible: entryInput.text === "" && !entryInput.activeFocus
                    }
                }

                Rectangle {
                    id: saveBtn
                    width: 28
                    height: 28
                    radius: 8
                    anchors.right: parent.right
                    anchors.rightMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.accent

                    Text {
                        anchors.centerIn: parent
                        text: "add"
                        font.family: Theme.symbolFont
                        font.pixelSize: 17
                        color: "#FFFFFF"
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

            // 3. Items List
            ListView {
                width: parent.width
                height: Math.max(80, parent.height - 46)
                clip: true
                spacing: 6
                model: NotesService.items

                delegate: Rectangle {
                    required property var modelData
                    readonly property bool isTodo: modelData.kind === "todo"

                    width: ListView.view.width
                    height: Math.max(44, textWrap.height + 18)
                    radius: 12
                    color: modelData.pinned
                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, Theme.glassLight ? 0.10 : 0.18)
                        : (rowHover.hovered ? Theme.cardHover : Theme.cardBg)
                    border.width: 1
                    border.color: modelData.pinned
                        ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.34)
                        : (rowHover.hovered ? Theme.cardHoverBorder : Theme.cardBorder)

                    HoverHandler { id: rowHover }

                    // Vector checkbox / note bullet
                    Rectangle {
                        id: checkBox
                        width: 20
                        height: 20
                        radius: isTodo ? 6 : 10
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        color: (isTodo && modelData.done) ? Theme.accent : "transparent"
                        border.width: isTodo ? 1.5 : 0
                        border.color: (isTodo && modelData.done) ? Theme.accent : Theme.textMuted

                        Text {
                            anchors.centerIn: parent
                            text: isTodo ? (modelData.done ? "check" : "") : "notes"
                            font.family: Theme.symbolFont
                            font.pixelSize: isTodo ? 14 : 15
                            color: isTodo ? "#FFFFFF" : Theme.textMuted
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
                            font.pixelSize: 12
                            font.strikeout: isTodo && modelData.done
                            font.hintingPreference: Font.PreferNoHinting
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
                            font.pixelSize: 12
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
                        radius: 8
                        anchors.right: rmBtn.left
                        anchors.rightMargin: 2
                        anchors.verticalCenter: parent.verticalCenter
                        color: modelData.pinned
                            ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.16)
                            : (pinHover.hovered ? Theme.pillHover : "transparent")
                        opacity: (modelData.pinned || rowHover.hovered || pinHover.hovered) ? 1.0 : 0.35

                        Text {
                            anchors.centerIn: parent
                            text: "push_pin"
                            font.family: Theme.symbolFont
                            font.pixelSize: 15
                            color: modelData.pinned ? Theme.accent : Theme.textMuted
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
                        radius: 8
                        anchors.right: parent.right
                        anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        color: rmHover.hovered ? Theme.dangerTint : "transparent"
                        opacity: (rowHover.hovered || rmHover.hovered) ? 1.0 : 0.30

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
                        opacity: 0.5
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "暂无记录，上方输入回车新增\n点击图钉可将重要条目置顶到胶囊"
                        horizontalAlignment: Text.AlignHCenter
                        color: Theme.textMuted
                        font.family: Theme.uiFont
                        font.pixelSize: 11
                    }
                }
            }
        }
    }
}
