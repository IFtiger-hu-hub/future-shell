import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import "../theme"
import "../components"
import "../../widgets" as WidgetsMod

Item {
    id: menuRoot

    required property var screen
    required property string screenName
    property bool isOpen: false
    property bool hostSettled: false

    readonly property bool isActionMode: (ThemeState.activeTrayMenuActions || []).length > 0
    readonly property real preferredWidth: Math.max(ThemeState.sc(236), Math.min(ThemeState.sc(300), (isActionMode ? actionMenuCol.implicitWidth : menuStack.implicitWidth) + ThemeState.sc(16)))
    readonly property real preferredHeight: Math.min(
        (menuRoot.screen ? menuRoot.screen.height : 800) - ThemeState.sc((ThemeState.edgeFor(menuRoot.screenName) === "top" || ThemeState.edgeFor(menuRoot.screenName) === "bottom") ? 96 : 48),
        Math.max(ThemeState.sc(92), (headerBox.visible ? headerBox.implicitHeight + ThemeState.sc(6) : 0) + (isActionMode ? actionMenuCol.implicitHeight : menuStack.implicitHeight) + ThemeState.sc(16))
    )
    readonly property int preferredCornerRadius: ThemeState.sc(24)
    readonly property int preferredEdgeOffset: ThemeState.sc(14)

    onIsOpenChanged: {
        if (isOpen) {
            while (menuStack.depth > 1)
                menuStack.pop(null, StackView.Immediate);
        }
    }

    // Outer radius 24 - margin 8 = concentric inner group radius 16; inner margin 4 = concentric item radius 12
    ColumnLayout {
        id: menuContentCol
        anchors.fill: parent
        anchors.margins: ThemeState.sc(8)
        spacing: ThemeState.sc(6)

        NumberAnimation {
            id: switchFade
            target: menuContentCol
            property: "opacity"
            from: 0.45
            to: 1.0
            duration: 140
            easing.type: Easing.OutCubic
        }

        RowLayout {
            id: headerBox
            Layout.fillWidth: true
            Layout.fillHeight: false
            visible: ThemeState.activeTrayMenuTitle !== ""
            spacing: ThemeState.sc(6)

            Text {
                Layout.fillWidth: true
                Layout.leftMargin: ThemeState.sc(6)
                text: ThemeState.activeTrayMenuTitle
                font.family: ThemeState.uiFont
                font.pixelSize: ThemeState.sf(12)
                font.weight: Font.DemiBold
                color: ThemeState.m3primary
                elide: Text.ElideRight
            }
        }

        Flickable {
            id: menuFlick
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: width
            contentHeight: menuRoot.isActionMode ? actionMenuCol.implicitHeight : menuStack.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            // Local action list (TrayBar right-click display mode menu)
            ColumnLayout {
                id: actionMenuCol
                visible: menuRoot.isActionMode
                width: menuFlick.width
                implicitWidth: ThemeState.sc(224)
                spacing: ThemeState.sc(4)

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: actionInner.implicitHeight + ThemeState.sc(8)
                        radius: ThemeState.sc(16)
                        color: ThemeState.tileBg

                        ColumnLayout {
                            id: actionInner
                            anchors.fill: parent
                            anchors.margins: ThemeState.sc(4)
                            spacing: 2

                            Repeater {
                                model: ThemeState.activeTrayMenuActions
                                delegate: Item {
                                    id: actItem
                                    required property var modelData
                                    Layout.fillWidth: true
                                    implicitHeight: modelData.divider ? ThemeState.sc(7) : ThemeState.sc(34)

                                    Rectangle {
                                        visible: !!actItem.modelData.divider
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.leftMargin: ThemeState.sc(10)
                                        anchors.rightMargin: ThemeState.sc(10)
                                        height: 1
                                        color: ThemeState.m3outlineVariant
                                    }

                                    Rectangle {
                                        visible: !actItem.modelData.divider
                                        anchors.fill: parent
                                        radius: ThemeState.sc(12)
                                        color: actItem.modelData.checked ? ThemeState.m3secondaryContainer : "transparent"

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.leftMargin: ThemeState.sc(10)
                                            anchors.rightMargin: ThemeState.sc(10)
                                            spacing: ThemeState.sc(8)

                                            Md3Icon {
                                                name: actItem.modelData.icon || "tune"
                                                size: ThemeState.sc(16)
                                                color: actItem.modelData.checked ? ThemeState.m3onSecondaryContainer : ThemeState.m3onSurfaceVariant
                                            }
                                            Text {
                                                Layout.fillWidth: true
                                                text: actItem.modelData.label || ""
                                                font.family: ThemeState.uiFont
                                                font.pixelSize: ThemeState.sf(12)
                                                font.weight: actItem.modelData.checked ? Font.DemiBold : Font.Medium
                                                color: actItem.modelData.checked ? ThemeState.m3onSecondaryContainer : ThemeState.m3onSurface
                                            }
                                            Md3Icon {
                                                visible: !!actItem.modelData.checked
                                                name: "check"
                                                size: ThemeState.sc(15)
                                                color: ThemeState.m3primary
                                            }
                                        }

                                        Md3StateLayer {
                                            radius: ThemeState.sc(12)
                                            stateColor: actItem.modelData.checked ? ThemeState.m3onSecondaryContainer : ThemeState.m3onSurface
                                            onClicked: {
                                                const id = actItem.modelData.id || "";
                                                if (id === "open-settings") {
                                                    ThemeState.togglePopup("settings", menuRoot.screenName);
                                                    return;
                                                }
                                                if (id === "open-widgetstore") {
                                                    ThemeState.openBarPopup("widgetstore", menuRoot.screenName);
                                                    return;
                                                }
                                                if (id === "toggle-widget-edit") {
                                                    WidgetsMod.DesktopWidgetManager.editMode = !WidgetsMod.DesktopWidgetManager.editMode;
                                                    ThemeState.closePopups();
                                                    return;
                                                }
                                                if (id === "reset-offset")
                                                    ThemeState.resetScreenOffset(actItem.modelData.screenName || menuRoot.screenName);
                                                else if (id.indexOf("edge:") === 0 && actItem.modelData.edgeKey)
                                                    ThemeState.setScreenEdge(actItem.modelData.screenName || menuRoot.screenName, actItem.modelData.edgeKey);
                                                else if (id.indexOf("shape:") === 0 && actItem.modelData.shapeKey)
                                                    ThemeState.setSetting("barShape", actItem.modelData.shapeKey);
                                                else if (id.indexOf("hide:") === 0 && actItem.modelData.modeKey)
                                                    ThemeState.setSetting("barHideMode", actItem.modelData.modeKey);
                                                else if (id === "fullscreen-inhibit")
                                                    ThemeState.setSetting("barFullscreenInhibit", !ThemeState.barFullscreenInhibit);
                                                ThemeState.closePopups();
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                StackView {
                    id: menuStack
                    visible: !menuRoot.isActionMode
                    width: menuFlick.width
                    height: implicitHeight
                    implicitWidth: currentItem ? currentItem.implicitWidth : 220
                    implicitHeight: currentItem ? currentItem.implicitHeight : 60

                    initialItem: SubMenu {
                        handle: ThemeState.activeTrayMenuHandle
                        isSubMenu: false
                    }

                    pushEnter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 150 } }
                    pushExit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 100 } }
                    popEnter: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 150 } }
                    popExit: Transition { NumberAnimation { property: "opacity"; from: 1; to: 0; duration: 100 } }

                    Connections {
                        target: ThemeState
                        function onActiveTrayMenuHandleChanged() {
                            while (menuStack.depth > 1)
                                menuStack.pop(null, StackView.Immediate);
                            if (menuStack.currentItem)
                                menuStack.currentItem.handle = ThemeState.activeTrayMenuHandle;
                            if (menuRoot.isOpen && ThemeState.activeTrayMenuHandle !== null)
                                switchFade.restart();
                        }
                        function onActiveTrayMenuActionsChanged() {
                            if (menuRoot.isOpen && menuRoot.isActionMode)
                                switchFade.restart();
                        }
                    }
                }
        }
    }

        Component {
            id: subMenuComp
            SubMenu {}
        }

        component SubMenu: ColumnLayout {
            id: menuCol
            property var handle: null
            property bool isSubMenu: false
            property var itemGroups: []

            spacing: ThemeState.sc(6)
            implicitWidth: ThemeState.sc(236)

            QsMenuOpener {
                id: menuOpener
                menu: menuCol.handle
            }

            function rebuildGroups() {
                const groups = [];
                let cur = [];
                for (let i = 0; i < inst.count; i++) {
                    const obj = inst.objectAt(i);
                    if (!obj)
                        continue;
                    if (obj.isSeparator) {
                        if (cur.length > 0) {
                            groups.push(cur);
                            cur = [];
                        }
                    } else if (obj.entry) {
                        cur.push(obj.entry);
                    }
                }
                if (cur.length > 0)
                    groups.push(cur);
                itemGroups = groups;
            }

            Timer {
                id: debounce
                interval: 1
                repeat: false
                onTriggered: menuCol.rebuildGroups()
            }
            Component.onCompleted: rebuildGroups()

            Instantiator {
                id: inst
                model: menuOpener.children
                delegate: QtObject {
                    required property QsMenuEntry modelData
                    readonly property bool isSeparator: modelData.isSeparator
                    readonly property var entry: modelData
                }
                onObjectAdded: debounce.restart()
                onObjectRemoved: debounce.restart()
                onModelChanged: debounce.restart()
            }

            Rectangle {
                visible: menuCol.isSubMenu
                Layout.fillWidth: true
                height: ThemeState.sc(34)
                radius: height / 2
                color: ThemeState.m3secondaryContainer

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: ThemeState.sc(10)
                    anchors.rightMargin: ThemeState.sc(12)
                    spacing: ThemeState.sc(6)
                    Md3Icon {
                        name: "arrow_back"
                        size: ThemeState.sc(16)
                        color: ThemeState.m3onSecondaryContainer
                    }
                    Text {
                        Layout.fillWidth: true
                        text: "返回"
                        font.family: ThemeState.uiFont
                        font.pixelSize: ThemeState.sf(12)
                        font.weight: Font.Medium
                        color: ThemeState.m3onSecondaryContainer
                    }
                }

                Md3StateLayer {
                    radius: height / 2
                    stateColor: ThemeState.m3onSecondaryContainer
                    onClicked: menuStack.pop()
                }
            }

            Repeater {
                model: menuCol.itemGroups
                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: groupInner.implicitHeight + ThemeState.sc(8)
                    radius: ThemeState.sc(16)
                    color: ThemeState.tileBg

                    ColumnLayout {
                        id: groupInner
                        anchors.fill: parent
                        anchors.margins: ThemeState.sc(4)
                        spacing: 2

                        Repeater {
                            model: modelData
                            delegate: Rectangle {
                                id: rowRect
                                required property var modelData
                                Layout.fillWidth: true
                                height: ThemeState.sc(34)
                                radius: ThemeState.sc(12)
                                color: "transparent"
                                opacity: modelData.enabled ? 1.0 : 0.45

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: ThemeState.sc(10)
                                    anchors.rightMargin: ThemeState.sc(10)
                                    spacing: ThemeState.sc(8)

                                    IconImage {
                                        visible: (rowRect.modelData.icon || "") !== ""
                                        implicitSize: ThemeState.sc(16)
                                        source: rowRect.modelData.icon || ""
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: (rowRect.modelData.text || "").replace(/&/g, "")
                                        font.family: ThemeState.uiFont
                                        font.pixelSize: ThemeState.sf(12)
                                        font.weight: Font.Medium
                                        color: ThemeState.m3onSurface
                                        elide: Text.ElideRight
                                    }

                                    Md3Icon {
                                        visible: rowRect.modelData.checkState === Qt.Checked
                                        name: "check"
                                        size: ThemeState.sc(15)
                                        color: ThemeState.m3primary
                                    }

                                    Md3Icon {
                                        visible: rowRect.modelData.hasChildren
                                        name: "chevron_right"
                                        size: ThemeState.sc(16)
                                        color: ThemeState.m3onSurfaceVariant
                                    }
                                }

                                Md3StateLayer {
                                    radius: parent.radius
                                    disabled: !rowRect.modelData.enabled
                                    stateColor: ThemeState.m3onSurface
                                    onClicked: {
                                        const e = rowRect.modelData;
                                        if (e.hasChildren) {
                                            menuStack.push(subMenuComp, {
                                                handle: e,
                                                isSubMenu: true
                                            });
                                        } else {
                                            e.triggered();
                                            ThemeState.closePopups();
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
