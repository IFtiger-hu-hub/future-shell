import QtQuick
import "../../tray/theme"
import "../../tray/components"
import "../../dock" as DockMod
import ".."

// M3 Expressive Interactive Todo & Quick-Add Desktop Widget (2x2)
Rectangle {
    id: root
    property int widgetCols: 2
    property int widgetRows: 2
    property bool previewMode: false
    property bool hideDone: false

    radius: 28
    color: ThemeState.isLight ? ThemeState.m3surfaceLowest : ThemeState.m3surfaceHigh

    Component.onDestruction: {
        if (todoInput.activeFocus)
            DesktopWidgetManager.setKeyboardFocus(false);
    }

    readonly property var filteredItems: {
        const list = (DockMod.NotesService.items || []).filter(it => it && it.kind === "todo");
        if (list.length === 0) {
            if (root.previewMode) {
                return [
                    { id: -1, text: "桌面直接输入新增待办", done: false },
                    { id: -2, text: "点击复选框完成打卡", done: true },
                    { id: -3, text: "一键清理已完成事项", done: false }
                ];
            }
            return [];
        }
        if (!root.hideDone)
            return list;
        return list.filter(it => !it.done);
    }

    function submitTodo() {
        const txt = todoInput.text.trim();
        if (txt === "")
            return;
        DockMod.NotesService.add("todo", txt);
        todoInput.text = "";
    }

    Column {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 7

        // 1. Header: Title + Filter / Clear Done + Pending Badge
        Item {
            width: parent.width
            height: 22

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "待办清单"
                    font.family: ThemeState.uiFont
                    font.pixelSize: 13
                    font.weight: Font.Bold
                    color: ThemeState.m3onSurface
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(20, badgeTxt.implicitWidth + 10)
                    height: 18
                    radius: 9
                    color: ThemeState.m3primaryContainer

                    Text {
                        id: badgeTxt
                        anchors.centerIn: parent
                        text: String(DockMod.NotesService.pendingTodoCount)
                        font.family: ThemeState.uiFont
                        font.features: ({ "tnum": 1 })
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        color: ThemeState.m3onPrimaryContainer
                    }
                }
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                // Clear completed button
                Rectangle {
                    visible: DockMod.NotesService.doneTodoCount > 0 && !root.previewMode
                    height: 20
                    width: clrTxt.implicitWidth + 10
                    radius: 10
                    color: ThemeState.m3errorContainer

                    Text {
                        id: clrTxt
                        anchors.centerIn: parent
                        text: "清已完"
                        font.family: ThemeState.uiFont
                        font.pixelSize: 9
                        font.weight: Font.Bold
                        color: ThemeState.m3onErrorContainer
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: DockMod.NotesService.clearDone()
                    }
                }

                // Filter hideDone toggle
                Rectangle {
                    height: 20
                    width: fltTxt.implicitWidth + 12
                    radius: 10
                    color: root.hideDone ? ThemeState.m3primary : ThemeState.m3secondaryContainer

                    Text {
                        id: fltTxt
                        anchors.centerIn: parent
                        text: root.hideDone ? "仅待办" : "全部"
                        font.family: ThemeState.uiFont
                        font.pixelSize: 9
                        font.weight: Font.Bold
                        color: root.hideDone ? ThemeState.m3onPrimary : ThemeState.m3onSecondaryContainer
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: !root.previewMode
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.hideDone = !root.hideDone
                    }
                }
            }
        }

        // 2. Quick-Add Input Pill (direct keyboard entry right on the desktop!)
        Rectangle {
            width: parent.width
            height: 28
            radius: 14
            color: ThemeState.m3surfaceContainer
            border.width: todoInput.activeFocus ? 1.5 : 0
            border.color: ThemeState.m3primary

            Row {
                anchors.fill: parent
                anchors.leftMargin: 9
                anchors.rightMargin: 5
                spacing: 5

                Md3Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "add_task"
                    size: 14
                    color: todoInput.activeFocus ? ThemeState.m3primary : ThemeState.m3onSurfaceVariant
                }

                Item {
                    width: Math.max(40, parent.width - (todoInput.text.trim() !== "" ? 46 : 22))
                    height: parent.height

                    Text {
                        visible: todoInput.text === ""
                        anchors.verticalCenter: parent.verticalCenter
                        text: "添加待办，回车保存..."
                        font.family: ThemeState.uiFont
                        font.pixelSize: 11
                        color: ThemeState.m3onSurfaceVariant
                    }

                    TextInput {
                        id: todoInput
                        enabled: !root.previewMode
                        anchors.fill: parent
                        verticalAlignment: TextInput.AlignVCenter
                        font.family: ThemeState.uiFont
                        font.pixelSize: 11
                        color: ThemeState.m3onSurface
                        selectionColor: ThemeState.m3primaryContainer
                        selectedTextColor: ThemeState.m3onPrimaryContainer
                        clip: true

                        onActiveFocusChanged: {
                            if (!activeFocus && DesktopWidgetManager.wantKeyboardFocus)
                                DesktopWidgetManager.setKeyboardFocus(false);
                        }
                        Keys.onReturnPressed: root.submitTodo()
                        Keys.onEnterPressed: root.submitTodo()
                        Keys.onEscapePressed: {
                            todoInput.text = "";
                            todoInput.focus = false;
                            DesktopWidgetManager.setKeyboardFocus(false);
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: !root.previewMode && !todoInput.activeFocus
                        cursorShape: Qt.IBeamCursor
                        onClicked: {
                            DesktopWidgetManager.setKeyboardFocus(true);
                            Qt.callLater(() => todoInput.forceActiveFocus());
                        }
                    }
                }

                Rectangle {
                    visible: todoInput.text.trim() !== ""
                    width: 20
                    height: 20
                    radius: 10
                    anchors.verticalCenter: parent.verticalCenter
                    color: ThemeState.m3primary

                    Md3Icon {
                        anchors.centerIn: parent
                        name: "check"
                        size: 13
                        weight: 700
                        color: ThemeState.m3onPrimary
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.submitTodo()
                    }
                }
            }
        }

        // 3. Scrollable Interactive Todo List
        Item {
            width: parent.width
            height: Math.max(40, root.height - 88)

            Text {
                visible: root.filteredItems.length === 0
                anchors.centerIn: parent
                text: root.hideDone ? "太棒了，待办已全部清空" : "在上方输入添加第一条待办"
                font.family: ThemeState.uiFont
                font.pixelSize: 11
                color: ThemeState.m3onSurfaceVariant
            }

            ListView {
                id: todoList
                visible: root.filteredItems.length > 0
                anchors.fill: parent
                clip: true
                spacing: 5
                boundsBehavior: Flickable.StopAtBounds
                model: root.filteredItems

                delegate: Item {
                    id: rowItem
                    required property var modelData
                    width: todoList.width
                    height: 24

                    readonly property bool isDone: !!modelData.done
                    readonly property int itemId: Number(modelData.id) || -1

                    HoverHandler { id: rowHover }

                    Row {
                        anchors.fill: parent
                        spacing: 7

                        Rectangle {
                            width: 17
                            height: 17
                            radius: 5.5
                            anchors.verticalCenter: parent.verticalCenter
                            color: rowItem.isDone ? ThemeState.m3primary : "transparent"
                            border.width: rowItem.isDone ? 0 : 1.8
                            border.color: ThemeState.m3outline

                            Md3Icon {
                                visible: rowItem.isDone
                                anchors.centerIn: parent
                                name: "check"
                                size: 12
                                weight: 700
                                color: ThemeState.m3onPrimary
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.max(30, parent.width - (rowHover.hovered && rowItem.itemId > 0 ? 44 : 24))
                            elide: Text.ElideRight
                            text: String(rowItem.modelData.text || "").split("\n")[0]
                            font.family: ThemeState.uiFont
                            font.pixelSize: 11
                            font.weight: rowItem.isDone ? Font.Normal : Font.Medium
                            font.strikeout: rowItem.isDone
                            color: rowItem.isDone ? ThemeState.m3onSurfaceVariant : ThemeState.m3onSurface
                        }
                    }

                    MouseArea {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.right: delArea.visible ? delArea.left : parent.right
                        enabled: !root.previewMode && rowItem.itemId > 0
                        cursorShape: Qt.PointingHandCursor
                        onClicked: DockMod.NotesService.toggle(rowItem.itemId)
                    }

                    Rectangle {
                        id: delArea
                        visible: !root.previewMode && rowItem.itemId > 0 && rowHover.hovered
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: 18
                        height: 18
                        radius: 6
                        color: ThemeState.m3errorContainer

                        Md3Icon {
                            anchors.centerIn: parent
                            name: "close"
                            size: 11
                            color: ThemeState.m3onErrorContainer
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: DockMod.NotesService.remove(rowItem.itemId)
                        }
                    }
                }
            }
        }
    }
}
