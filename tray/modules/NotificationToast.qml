import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"
import "../components"

Variants {
    model: Quickshell.screens

    PanelWindow {
        id: toastWin
        required property var modelData
        screen: modelData

        visible: totalCount > 0

        anchors {
            top: true
            right: true
        }

        // Reach physical top-right bezel (margins: 0) with generous internal shadow canvas
        // so RectangularShadow never gets hard-clipped into a gray box on any side.
        margins {
            top: 0
            right: 0
        }

        readonly property int maxCollapsed: 3
        property bool stackExpanded: false

        readonly property var allToasts: SystemServices.activeToasts || []
        readonly property int totalCount: allToasts.length
        readonly property int overflowCount: Math.max(0, totalCount - maxCollapsed)
        readonly property bool isStacked: !stackExpanded && overflowCount > 0
        readonly property int deckPeekHeight: isStacked ? (overflowCount >= 2 ? ThemeState.sc(18) : ThemeState.sc(10)) : 0
        readonly property var visibleToasts: stackExpanded ? allToasts : allToasts.slice(0, maxCollapsed)

        onTotalCountChanged: {
            if (totalCount <= maxCollapsed && stackExpanded)
                stackExpanded = false;
        }

        readonly property string screenName: screen ? screen.name : ""
        readonly property bool holdExpiry: toastWin.visible && (toastHover.hovered || toastWin.stackExpanded)
        onHoldExpiryChanged: SystemServices.setToastHold(toastWin.screenName, holdExpiry)
        Component.onDestruction: SystemServices.setToastHold(toastWin.screenName, false)

        readonly property string screenEdge: ThemeState.edgeFor(screenName)
        readonly property int cardWidth: ThemeState.sc(348)
        readonly property int leftShadowPad: 48
        readonly property int bottomShadowPad: 52
        readonly property int topVisualGap: screenEdge === "top" ? ThemeState.sc(74) : Math.max(28, ThemeState.sc(16))
        readonly property int rightVisualGap: screenEdge === "right" ? ThemeState.sc(76) : Math.max(28, ThemeState.sc(16))

        readonly property int maxContentH: Math.max(
            ThemeState.sc(240),
            (screen ? screen.height : 800) - topVisualGap - bottomShadowPad - ThemeState.sc(24)
        )
        readonly property int headerH: stackExpanded ? (expandedBar.height + ThemeState.sc(10)) : 0
        readonly property int listNaturalH: toastCol.implicitHeight
        readonly property int viewportH: stackExpanded
            ? Math.min(Math.max(ThemeState.sc(120), maxContentH - headerH), listNaturalH)
            : listNaturalH

        implicitWidth: leftShadowPad + cardWidth + rightVisualGap
        implicitHeight: topVisualGap + headerH + viewportH + bottomShadowPad

        WlrLayershell.namespace: "notification"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        function blurRectForExpandedIndex(idx) {
            if (!toastWin.visible || !ThemeState.useBlur || !toastWin.stackExpanded || idx >= toastRepeater.count)
                return { x: 0, y: 0, w: 0, h: 0, r: 0 };
            const s = toastRepeater.itemAt(idx);
            if (!s)
                return { x: 0, y: 0, w: 0, h: 0, r: 0 };
            const vx = hoverWrap.x + toastFlick.x;
            const vyTop = hoverWrap.y + toastFlick.y;
            const vyBot = vyTop + toastFlick.height;
            const rawY = vyTop + s.y - toastFlick.contentY;
            const y1 = Math.max(vyTop, Math.round(rawY));
            const y2 = Math.min(vyBot, Math.round(rawY + s.cardHeight));
            const h = Math.max(0, y2 - y1);
            if (h <= 0)
                return { x: 0, y: 0, w: 0, h: 0, r: 0 };
            return { x: Math.round(vx + s.x), y: y1, w: Math.round(s.width), h: h, r: Math.round(s.cardRadius) };
        }

        // Tight per-card hit-test & blur regions: transparent shadow halo never intercepts clicks
        // and Glass-mode KWin blur never fills empty gaps between toast cards.
        mask: Region {
            Region {
                readonly property Item slot: (!toastWin.stackExpanded && toastWin.visible && toastRepeater.count > 0) ? toastRepeater.itemAt(0) : null
                x: toastWin.visible ? (toastWin.stackExpanded ? Math.round(hoverWrap.x + expandedBar.x) : (slot ? Math.round(hoverWrap.x + toastFlick.x + slot.x) : 0)) : 0
                y: toastWin.visible ? (toastWin.stackExpanded ? Math.round(hoverWrap.y + expandedBar.y) : (slot ? Math.round(hoverWrap.y + toastFlick.y + slot.y) : 0)) : 0
                width: toastWin.visible ? (toastWin.stackExpanded ? Math.round(expandedBar.width) : (slot ? Math.round(slot.width) : 0)) : 0
                height: toastWin.visible ? (toastWin.stackExpanded ? Math.round(expandedBar.height) : (slot ? Math.round(slot.height) : 0)) : 0
            }
            Region {
                readonly property Item slot: (!toastWin.stackExpanded && toastWin.visible && toastRepeater.count > 1) ? toastRepeater.itemAt(1) : null
                x: toastWin.visible ? (toastWin.stackExpanded ? Math.round(hoverWrap.x + toastFlick.x) : (slot ? Math.round(hoverWrap.x + toastFlick.x + slot.x) : 0)) : 0
                y: toastWin.visible ? (toastWin.stackExpanded ? Math.round(hoverWrap.y + toastFlick.y) : (slot ? Math.round(hoverWrap.y + toastFlick.y + slot.y) : 0)) : 0
                width: toastWin.visible ? (toastWin.stackExpanded ? Math.round(toastFlick.width) : (slot ? Math.round(slot.width) : 0)) : 0
                height: toastWin.visible ? (toastWin.stackExpanded ? Math.round(toastFlick.height) : (slot ? Math.round(slot.height) : 0)) : 0
            }
            Region {
                readonly property Item slot: (!toastWin.stackExpanded && toastWin.visible && toastRepeater.count > 2) ? toastRepeater.itemAt(2) : null
                x: (!toastWin.stackExpanded && slot) ? Math.round(hoverWrap.x + toastFlick.x + slot.x) : 0
                y: (!toastWin.stackExpanded && slot) ? Math.round(hoverWrap.y + toastFlick.y + slot.y) : 0
                width: (!toastWin.stackExpanded && slot) ? Math.round(slot.width) : 0
                height: (!toastWin.stackExpanded && slot) ? Math.round(slot.height) : 0
            }
            Region {
                x: 0; y: 0; width: 0; height: 0
            }
        }

        BackgroundEffect.blurRegion: Region {
            Region {
                readonly property Item slot: (!toastWin.stackExpanded && toastWin.visible && ThemeState.useBlur && toastRepeater.count > 0) ? toastRepeater.itemAt(0) : null
                x: (toastWin.visible && ThemeState.useBlur) ? (toastWin.stackExpanded ? Math.round(hoverWrap.x + expandedBar.x) : (slot ? Math.round(hoverWrap.x + toastFlick.x + slot.x) : 0)) : 0
                y: (toastWin.visible && ThemeState.useBlur) ? (toastWin.stackExpanded ? Math.round(hoverWrap.y + expandedBar.y) : (slot ? Math.round(hoverWrap.y + toastFlick.y + slot.y) : 0)) : 0
                width: (toastWin.visible && ThemeState.useBlur) ? (toastWin.stackExpanded ? Math.round(expandedBar.width) : (slot ? Math.round(slot.width) : 0)) : 0
                height: (toastWin.visible && ThemeState.useBlur) ? (toastWin.stackExpanded ? Math.round(expandedBar.height) : (slot ? Math.round(slot.cardHeight) : 0)) : 0
                radius: (toastWin.visible && ThemeState.useBlur) ? (toastWin.stackExpanded ? Math.round(expandedBar.radius) : (slot ? Math.round(slot.cardRadius) : 0)) : 0
            }
            Region {
                readonly property Item slot: (!toastWin.stackExpanded && toastWin.visible && ThemeState.useBlur && toastRepeater.count > 1) ? toastRepeater.itemAt(1) : null
                readonly property var er: toastWin.blurRectForExpandedIndex(0)
                x: toastWin.stackExpanded ? er.x : (slot ? Math.round(hoverWrap.x + toastFlick.x + slot.x) : 0)
                y: toastWin.stackExpanded ? er.y : (slot ? Math.round(hoverWrap.y + toastFlick.y + slot.y) : 0)
                width: toastWin.stackExpanded ? er.w : (slot ? Math.round(slot.width) : 0)
                height: toastWin.stackExpanded ? er.h : (slot ? Math.round(slot.cardHeight) : 0)
                radius: toastWin.stackExpanded ? er.r : (slot ? Math.round(slot.cardRadius) : 0)
            }
            Region {
                readonly property Item slot: (!toastWin.stackExpanded && toastWin.visible && ThemeState.useBlur && toastRepeater.count > 2) ? toastRepeater.itemAt(2) : null
                readonly property var er: toastWin.blurRectForExpandedIndex(1)
                x: toastWin.stackExpanded ? er.x : (slot ? Math.round(hoverWrap.x + toastFlick.x + slot.x) : 0)
                y: toastWin.stackExpanded ? er.y : (slot ? Math.round(hoverWrap.y + toastFlick.y + slot.y) : 0)
                width: toastWin.stackExpanded ? er.w : (slot ? Math.round(slot.width) : 0)
                height: toastWin.stackExpanded ? er.h : (slot ? Math.round(slot.cardHeight) : 0)
                radius: toastWin.stackExpanded ? er.r : (slot ? Math.round(slot.cardRadius) : 0)
            }
            Region {
                readonly property var er: toastWin.blurRectForExpandedIndex(2)
                x: er.x; y: er.y; width: er.w; height: er.h; radius: er.r
            }
            Region {
                readonly property var er: toastWin.blurRectForExpandedIndex(3)
                x: er.x; y: er.y; width: er.w; height: er.h; radius: er.r
            }
            Region {
                readonly property var er: toastWin.blurRectForExpandedIndex(4)
                x: er.x; y: er.y; width: er.w; height: er.h; radius: er.r
            }
            Region {
                readonly property var er: toastWin.blurRectForExpandedIndex(5)
                x: er.x; y: er.y; width: er.w; height: er.h; radius: er.r
            }
            Region {
                readonly property var er: toastWin.blurRectForExpandedIndex(6)
                x: er.x; y: er.y; width: er.w; height: er.h; radius: er.r
            }
        }

        Item {
            id: hoverWrap
            x: toastWin.leftShadowPad
            y: toastWin.topVisualGap
            width: toastWin.cardWidth
            height: toastWin.headerH + toastWin.viewportH

            HoverHandler {
                id: toastHover
            }

            Md3Plate {
                id: expandedBar
                visible: toastWin.stackExpanded
                x: 0
                y: 0
                width: parent.width
                height: ThemeState.sc(38)
                radius: ThemeState.sc(16)
                plateColor: ThemeState.popupBg
                shadowBlur: 18
                shadowSpread: -3
                shadowOffsetY: 4

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: ThemeState.sc(12)
                    anchors.rightMargin: ThemeState.sc(8)
                    spacing: ThemeState.sc(6)

                    Md3Icon {
                        name: "layers"
                        size: ThemeState.sc(16)
                        fill: 1.0
                        color: ThemeState.m3primary
                    }

                    Text {
                        Layout.fillWidth: true
                        text: toastWin.totalCount + " 条实时通知"
                        font.family: ThemeState.uiFont
                        font.pixelSize: ThemeState.sf(11.5)
                        font.weight: Font.DemiBold
                        color: ThemeState.m3onSurface
                        elide: Text.ElideRight
                    }

                    ToastPillBtn {
                        iconName: "expand_less"
                        label: "收起"
                        bgTone: ThemeState.m3secondaryContainer
                        fgTone: ThemeState.m3onSecondaryContainer
                        onClicked: toastWin.stackExpanded = false
                    }

                    ToastPillBtn {
                        iconName: "clear_all"
                        label: "全部关闭"
                        bgTone: ThemeState.wellInCardBg
                        fgTone: ThemeState.m3onSurface
                        onClicked: SystemServices.dismissAllToasts()
                    }
                }
            }

            Flickable {
                id: toastFlick
                x: 0
                y: toastWin.headerH
                width: parent.width
                height: toastWin.viewportH
                contentWidth: width
                contentHeight: toastCol.implicitHeight
                clip: toastWin.stackExpanded && (toastCol.implicitHeight > toastFlick.height)
                interactive: toastWin.stackExpanded && (toastCol.implicitHeight > toastFlick.height)
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: toastCol
                    width: toastFlick.width
                    spacing: ThemeState.sc(12)

                    Repeater {
                        id: toastRepeater
                        model: toastWin.visibleToasts
                        delegate: Item {
                            id: toastSlot
                            required property var modelData
                            required property int index

                            readonly property bool isDeckTop: toastWin.isStacked && index === (toastWin.maxCollapsed - 1)
                            readonly property real cardHeight: toastCard.height
                            readonly property real cardRadius: toastCard.radius

                            Layout.fillWidth: true
                            implicitHeight: toastCard.implicitHeight + (isDeckTop ? toastWin.deckPeekHeight : 0)

                            // Deck Layer 2 (deepest peeking card behind card #3 when >= 5 total toasts)
                            Rectangle {
                                visible: toastSlot.isDeckTop && toastWin.overflowCount >= 2
                                z: 0
                                x: ThemeState.sc(18)
                                width: parent.width - ThemeState.sc(36)
                                y: toastCard.height - ThemeState.sc(10)
                                height: ThemeState.sc(28)
                                radius: ThemeState.sc(18)
                                color: ThemeState.isLight ? ThemeState.m3surfaceHigh : ThemeState.m3surfaceHighest
                                opacity: 0.72
                                border.width: 1
                                border.color: ThemeState.glassBorder
                            }

                            // Deck Layer 1 (first peeking card behind card #3 when >= 4 total toasts)
                            Rectangle {
                                visible: toastSlot.isDeckTop
                                z: 1
                                x: ThemeState.sc(9)
                                width: parent.width - ThemeState.sc(18)
                                y: toastCard.height - ThemeState.sc(16)
                                height: ThemeState.sc(26)
                                radius: ThemeState.sc(20)
                                color: ThemeState.isLight ? ThemeState.m3surfaceContainer : ThemeState.m3surfaceHigh
                                opacity: 0.90
                                border.width: 1
                                border.color: ThemeState.glassBorder
                            }

                            // Clicking the stacked edge expands all active toasts
                            MouseArea {
                                visible: toastSlot.isDeckTop
                                z: 1
                                x: 0
                                y: toastCard.height
                                width: parent.width
                                height: toastWin.deckPeekHeight
                                cursorShape: Qt.PointingHandCursor
                                onClicked: toastWin.stackExpanded = true
                            }

                            Md3Plate {
                                id: toastCard
                                z: 2
                                x: 0
                                y: 0
                                width: parent.width
                                height: implicitHeight
                                implicitHeight: innerCol.implicitHeight + ThemeState.sc(24)
                                radius: ThemeState.sc(22)
                                plateColor: ThemeState.popupBg
                                shadowBlur: 22
                                shadowSpread: -3
                                shadowOffsetY: 5

                                Md3StateLayer {
                                    radius: toastCard.radius
                                    stateColor: ThemeState.m3primary
                                    onClicked: SystemServices.activateNotification(toastSlot.modelData)
                                }

                                ColumnLayout {
                                    id: innerCol
                                    z: 1
                                    anchors.fill: parent
                                    anchors.margins: ThemeState.sc(12)
                                    spacing: ThemeState.sc(4)

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: ThemeState.sc(6)

                                        Rectangle {
                                            width: ThemeState.sc(22)
                                            height: ThemeState.sc(22)
                                            radius: width / 2
                                            color: ThemeState.m3primaryContainer
                                            Md3Icon {
                                                anchors.centerIn: parent
                                                name: "notifications"
                                                size: ThemeState.sc(13)
                                                fill: 1.0
                                                color: ThemeState.m3onPrimaryContainer
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: toastSlot.modelData.appName
                                            font.family: ThemeState.uiFont
                                            font.pixelSize: ThemeState.sf(11)
                                            font.weight: Font.DemiBold
                                            color: ThemeState.m3primary
                                            elide: Text.ElideRight
                                        }

                                        Item {
                                            width: ThemeState.sc(24)
                                            height: ThemeState.sc(24)
                                            Md3Icon {
                                                anchors.centerIn: parent
                                                name: "close"
                                                size: ThemeState.sc(15)
                                                color: ThemeState.m3onSurfaceVariant
                                            }
                                            Md3StateLayer {
                                                radius: ThemeState.sc(12)
                                                stateColor: ThemeState.m3onSurface
                                                onClicked: SystemServices.dismissToast(toastSlot.modelData.notif)
                                            }
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: toastSlot.modelData.summary
                                        font.family: ThemeState.uiFont
                                        font.pixelSize: ThemeState.sf(13)
                                        font.weight: Font.DemiBold
                                        color: ThemeState.m3onSurface
                                        wrapMode: Text.Wrap
                                    }

                                    Text {
                                        visible: toastSlot.modelData.body !== ""
                                        Layout.fillWidth: true
                                        text: toastSlot.modelData.body
                                        font.family: ThemeState.uiFont
                                        font.pixelSize: ThemeState.sf(12)
                                        color: ThemeState.m3onSurfaceVariant
                                        wrapMode: Text.Wrap
                                        maximumLineCount: 3
                                        elide: Text.ElideRight
                                    }

                                    Rectangle {
                                        visible: toastSlot.isDeckTop
                                        Layout.fillWidth: true
                                        Layout.topMargin: ThemeState.sc(4)
                                        height: 1
                                        color: ThemeState.m3outlineVariant
                                    }

                                    RowLayout {
                                        visible: toastSlot.isDeckTop
                                        z: 2
                                        Layout.fillWidth: true
                                        Layout.topMargin: ThemeState.sc(2)
                                        spacing: ThemeState.sc(6)

                                        Md3Icon {
                                            name: "layers"
                                            size: ThemeState.sc(14)
                                            fill: 1.0
                                            color: ThemeState.m3primary
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: "还有 " + toastWin.overflowCount + " 条通知"
                                            font.family: ThemeState.uiFont
                                            font.pixelSize: ThemeState.sf(11)
                                            font.weight: Font.DemiBold
                                            color: ThemeState.m3primary
                                            elide: Text.ElideRight
                                        }

                                        ToastPillBtn {
                                            iconName: "expand_more"
                                            label: "展开"
                                            bgTone: ThemeState.m3secondaryContainer
                                            fgTone: ThemeState.m3onSecondaryContainer
                                            onClicked: toastWin.stackExpanded = true
                                        }

                                        ToastPillBtn {
                                            iconName: "clear_all"
                                            label: "全部关闭"
                                            bgTone: ThemeState.wellInCardBg
                                            fgTone: ThemeState.m3onSurface
                                            onClicked: SystemServices.dismissAllToasts()
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        component ToastPillBtn: Item {
            id: pill
            property string iconName: ""
            property string label: ""
            property color bgTone: ThemeState.m3secondaryContainer
            property color fgTone: ThemeState.m3onSecondaryContainer
            signal clicked()

            implicitHeight: ThemeState.sc(24)
            implicitWidth: pillRow.implicitWidth + ThemeState.sc(12)

            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: pill.bgTone
            }

            RowLayout {
                id: pillRow
                anchors.centerIn: parent
                spacing: ThemeState.sc(3)
                Md3Icon {
                    visible: pill.iconName !== ""
                    name: pill.iconName
                    size: ThemeState.sc(13)
                    color: pill.fgTone
                }
                Text {
                    text: pill.label
                    font.family: ThemeState.uiFont
                    font.pixelSize: ThemeState.sf(10.5)
                    font.weight: Font.DemiBold
                    color: pill.fgTone
                }
            }

            Md3StateLayer {
                radius: height / 2
                stateColor: pill.fgTone
                onClicked: pill.clicked()
            }
        }
    }
}
