import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"
import "../components"

Item {
    id: clipRoot

    required property var screen
    required property string screenName
    property bool isOpen: false
    property bool hostSettled: false

    property int selectedIndex: 0

    readonly property real preferredWidth: ThemeState.sc(388)
    readonly property real preferredHeight: {
        const list = SystemServices.clipboardHistory || [];
        const maxAvail = (clipRoot.screen ? clipRoot.screen.height : 800) - ThemeState.sc((ThemeState.edgeFor(clipRoot.screenName) === "top" || ThemeState.edgeFor(clipRoot.screenName) === "bottom") ? 96 : 48);
        let est = 0;
        if (list.length === 0) {
            est = ThemeState.sc(120);
        } else if (list.length <= 4 && clipList.contentHeight > 0) {
            est = clipList.contentHeight;
        } else {
            for (let i = 0; i < list.length; i++) {
                const it = list[i];
                const isImg = typeof it === "object" && it !== null && it.kind === "image";
                est += isImg ? ThemeState.sc(156) : ThemeState.sc(56);
                if (i > 0)
                    est += ThemeState.sc(3);
            }
        }
        return Math.min(maxAvail, Math.min(ThemeState.sc(536), Math.max(ThemeState.sc(210), ThemeState.sc(52) + est + ThemeState.sc(38))));
    }
    readonly property int preferredCornerRadius: ThemeState.sc(32)
    readonly property int preferredEdgeOffset: ThemeState.sc(18)

    function activateFocus() {
        navScope.forceActiveFocus();
    }

    function ensureIndexVisible(idx) {
        if (idx >= 0 && idx < clipList.count)
            clipList.positionViewAtIndex(idx, ListView.Contain);
    }

    onIsOpenChanged: {
        if (isOpen) {
            selectedIndex = 0;
            Qt.callLater(() => navScope.forceActiveFocus());
        }
    }

    Component.onCompleted: {
        if (isOpen) {
            selectedIndex = 0;
            Qt.callLater(() => navScope.forceActiveFocus());
        }
    }

    FocusScope {
        id: navScope
        anchors.fill: parent
        focus: clipRoot.isOpen

        Keys.onPressed: event => {
            const list = SystemServices.clipboardHistory || [];
            const n = list.length;
            if (event.key === Qt.Key_Escape) {
                ThemeState.closePopups();
                event.accepted = true;
            } else if (event.key === Qt.Key_Down && n > 0) {
                clipRoot.selectedIndex = (clipRoot.selectedIndex + 1) % n;
                clipRoot.ensureIndexVisible(clipRoot.selectedIndex);
                event.accepted = true;
            } else if (event.key === Qt.Key_Up && n > 0) {
                clipRoot.selectedIndex = (clipRoot.selectedIndex - 1 + n) % n;
                clipRoot.ensureIndexVisible(clipRoot.selectedIndex);
                event.accepted = true;
            } else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && n > 0) {
                const idx = Math.max(0, Math.min(n - 1, clipRoot.selectedIndex));
                SystemServices.activateClipboardItem(list[idx]);
                ThemeState.closePopups();
                event.accepted = true;
            } else if (event.key === Qt.Key_Delete && n > 0) {
                const idx = Math.max(0, Math.min(n - 1, clipRoot.selectedIndex));
                if (list[idx] && list[idx].id)
                    SystemServices.removeClipboardItem(list[idx].id);
                clipRoot.selectedIndex = Math.max(0, Math.min(n - 2, idx));
                event.accepted = true;
            }
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: ThemeState.sc(14)
            spacing: ThemeState.sc(10)

                    // M3 Expressive Hero Header Card (R1 = 18, P1 = 8 => inner R2 = 10)
                    Rectangle {
                        id: headerCard
                        Layout.fillWidth: true
                        Layout.fillHeight: false
                        Layout.preferredHeight: ThemeState.sc(52)
                        height: ThemeState.sc(52)
                        radius: ThemeState.sc(18)
                        color: ThemeState.tileBg

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: ThemeState.sc(8)
                            spacing: ThemeState.sc(10)

                            Rectangle {
                                width: ThemeState.sc(36)
                                height: ThemeState.sc(36)
                                radius: ThemeState.sc(10)
                                color: ThemeState.m3primaryContainer

                                Md3Icon {
                                    anchors.centerIn: parent
                                    name: "content_paste"
                                    size: ThemeState.sc(19)
                                    fill: 1.0
                                    color: ThemeState.m3onPrimaryContainer
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0

                                RowLayout {
                                    spacing: ThemeState.sc(6)
                                    Text {
                                        text: "剪贴板历史"
                                        font.family: ThemeState.uiFont
                                        font.pixelSize: ThemeState.sf(14)
                                        font.weight: Font.Bold
                                        color: ThemeState.m3onSurface
                                    }
                                    Rectangle {
                                        height: ThemeState.sc(18)
                                        implicitWidth: Math.max(ThemeState.sc(20), cCntTxt.implicitWidth + ThemeState.sc(10))
                                        radius: height / 2
                                        color: SystemServices.clipboardHistory.length > 0 ? ThemeState.m3primary : ThemeState.wellInCardBg

                                        Text {
                                            id: cCntTxt
                                            anchors.centerIn: parent
                                            text: String(SystemServices.clipboardHistory.length)
                                            font.family: ThemeState.uiFont
                                            font.pixelSize: ThemeState.sf(10)
                                            font.weight: Font.Bold
                                            color: SystemServices.clipboardHistory.length > 0 ? ThemeState.m3onPrimary : ThemeState.m3onSurfaceVariant
                                        }
                                    }
                                }

                                Text {
                                    text: "Win+V 随时唤起 · ↑/↓ Enter 快速写回"
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(10.5)
                                    color: ThemeState.m3onSurfaceVariant
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            Item {
                                visible: SystemServices.clipboardHistory.length > 0
                                height: ThemeState.sc(36)
                                implicitWidth: clearTxt.implicitWidth + ThemeState.sc(22)

                                Rectangle {
                                    anchors.fill: parent
                                    radius: ThemeState.sc(10)
                                    color: ThemeState.m3secondaryContainer
                                }

                                Text {
                                    id: clearTxt
                                    anchors.centerIn: parent
                                    text: "清空"
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(11.5)
                                    font.weight: Font.DemiBold
                                    color: ThemeState.m3onSecondaryContainer
                                }

                                Md3StateLayer {
                                    radius: ThemeState.sc(10)
                                    stateColor: ThemeState.m3onSecondaryContainer
                                    onClicked: SystemServices.clearClipboardHistory()
                                }
                            }
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Rectangle {
                            visible: SystemServices.clipboardHistory.length === 0
                            anchors.fill: parent
                            radius: ThemeState.sc(18)
                            color: ThemeState.tileBg

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: ThemeState.sc(6)

                                Rectangle {
                                    Layout.alignment: Qt.AlignHCenter
                                    width: ThemeState.sc(42)
                                    height: ThemeState.sc(42)
                                    radius: ThemeState.sc(14)
                                    color: ThemeState.m3secondaryContainer

                                    Md3Icon {
                                        anchors.centerIn: parent
                                        name: "inventory_2"
                                        size: ThemeState.sc(22)
                                        color: ThemeState.m3onSecondaryContainer
                                    }
                                }
                                Text {
                                    Layout.alignment: Qt.AlignHCenter
                                    horizontalAlignment: Text.AlignHCenter
                                    text: "暂无剪贴板记录\n支持自动保存复制的文本与截图/图片"
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(11.5)
                                    lineHeight: 1.35
                                    color: ThemeState.m3onSurfaceVariant
                                }
                            }
                        }

                        ListView {
                            id: clipList
                            visible: SystemServices.clipboardHistory.length > 0
                            anchors.fill: parent
                            clip: true
                            spacing: ThemeState.sc(3)
                            cacheBuffer: 160
                            boundsBehavior: Flickable.StopAtBounds
                            model: SystemServices.clipboardHistory
                            delegate: Rectangle {
                                id: card
                                required property var modelData
                                required property int index

                                readonly property bool isFirst: index === 0
                                readonly property bool isLast: index === clipList.count - 1
                                readonly property real outerR: ThemeState.sc(18)
                                readonly property real jointR: ThemeState.sc(6)

                                readonly property bool isImage: typeof modelData === "object" && modelData !== null && modelData.kind === "image"
                                readonly property string itemId: (typeof modelData === "object" && modelData !== null && modelData.id) ? String(modelData.id) : ""
                                readonly property string itemText: (typeof modelData === "string")
                                    ? modelData
                                    : ((modelData && modelData.text) ? String(modelData.text) : "")
                                readonly property bool keyboardSel: clipRoot.selectedIndex === index

                                width: clipList.width
                                height: isImage
                                    ? ThemeState.sc(156)
                                    : (cTxt.implicitHeight + ThemeState.sc(24))
                                topLeftRadius: isFirst ? outerR : jointR
                                topRightRadius: isFirst ? outerR : jointR
                                bottomLeftRadius: isLast ? outerR : jointR
                                bottomRightRadius: isLast ? outerR : jointR
                                color: keyboardSel ? ThemeState.m3secondaryContainer : ThemeState.tileBg

                                Behavior on color { ColorAnimation { duration: ThemeState.durFastEffects } }

                                HoverHandler {
                                    id: cardHover
                                    onHoveredChanged: if (hovered) clipRoot.selectedIndex = card.index
                                }

                                // Active M3 selection accent pill on left
                                Rectangle {
                                    visible: card.keyboardSel
                                    width: ThemeState.sc(3.5)
                                    height: Math.min(ThemeState.sc(22), parent.height - ThemeState.sc(18))
                                    radius: width / 2
                                    anchors.left: parent.left
                                    anchors.leftMargin: ThemeState.sc(5)
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: ThemeState.m3primary
                                }

                                // Text Item Content
                                Text {
                                    id: cTxt
                                    visible: !card.isImage
                                    anchors.left: parent.left
                                    anchors.right: delBtn.left
                                    anchors.top: parent.top
                                    anchors.leftMargin: ThemeState.sc(14)
                                    anchors.rightMargin: ThemeState.sc(6)
                                    anchors.topMargin: ThemeState.sc(12)
                                    text: card.itemText.replace(/\s+/g, " ").trim()
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(12)
                                    font.weight: card.keyboardSel ? Font.Medium : Font.Normal
                                    color: card.keyboardSel ? ThemeState.m3onSecondaryContainer : ThemeState.m3onSurface
                                    maximumLineCount: 3
                                    elide: Text.ElideRight
                                    wrapMode: Text.Wrap
                                }

                                // Image Item Preview + Metadata Footer (R_inner = max(4, R_card - 8) concentric!)
                                ColumnLayout {
                                    visible: card.isImage
                                    anchors.fill: parent
                                    anchors.margins: ThemeState.sc(8)
                                    spacing: ThemeState.sc(6)

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        topLeftRadius: card.isFirst ? ThemeState.sc(10) : ThemeState.sc(4)
                                        topRightRadius: card.isFirst ? ThemeState.sc(10) : ThemeState.sc(4)
                                        bottomLeftRadius: ThemeState.sc(8)
                                        bottomRightRadius: ThemeState.sc(8)
                                        color: card.keyboardSel ? Qt.rgba(1, 1, 1, ThemeState.isLight ? 0.65 : 0.08) : ThemeState.wellInCardBg
                                        clip: true

                                        Image {
                                            anchors.fill: parent
                                            anchors.margins: ThemeState.sc(4)
                                            source: (card.isImage && card.modelData.path) ? ("file://" + card.modelData.path) : ""
                                            fillMode: Image.PreserveAspectFit
                                            asynchronous: true
                                            cache: false
                                            mipmap: true
                                            smooth: true
                                            sourceSize: Qt.size(480, 260)
                                        }
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        Layout.leftMargin: ThemeState.sc(4)
                                        Layout.rightMargin: ThemeState.sc(26)
                                        spacing: ThemeState.sc(6)

                                        Md3Icon {
                                            name: "image"
                                            size: ThemeState.sc(15)
                                            fill: 1.0
                                            color: ThemeState.m3primary
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                            text: {
                                                if (!card.isImage)
                                                    return "";
                                                const dims = (card.modelData.w && card.modelData.h)
                                                    ? (card.modelData.w + "×" + card.modelData.h)
                                                    : "图像";
                                                const kb = card.modelData.sizeKb ? (" · " + card.modelData.sizeKb + " KB") : "";
                                                const lbl = card.modelData.label ? (card.modelData.label + " · ") : "图片 · ";
                                                return lbl + dims + kb;
                                            }
                                            font.family: ThemeState.uiFont
                                            font.pixelSize: ThemeState.sf(11)
                                            font.weight: Font.Medium
                                            color: ThemeState.m3onSurfaceVariant
                                        }
                                    }
                                }

                                Md3StateLayer {
                                    topLeftRadius: card.topLeftRadius
                                    topRightRadius: card.topRightRadius
                                    bottomLeftRadius: card.bottomLeftRadius
                                    bottomRightRadius: card.bottomRightRadius
                                    stateColor: card.keyboardSel ? ThemeState.m3onSecondaryContainer : ThemeState.m3onSurface
                                    onClicked: {
                                        SystemServices.activateClipboardItem(card.modelData);
                                        ThemeState.closePopups();
                                    }
                                }

                                // Single-item delete button (above card click layer)
                                Item {
                                    id: delBtn
                                    z: 2
                                    visible: card.itemId !== "" && (cardHover.hovered || card.keyboardSel)
                                    width: ThemeState.sc(24)
                                    height: ThemeState.sc(24)
                                    anchors.right: parent.right
                                    anchors.rightMargin: ThemeState.sc(8)
                                    anchors.bottom: card.isImage ? parent.bottom : undefined
                                    anchors.bottomMargin: card.isImage ? ThemeState.sc(6) : 0
                                    anchors.verticalCenter: card.isImage ? undefined : parent.verticalCenter

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: ThemeState.sc(8)
                                        color: card.keyboardSel ? Qt.alpha(ThemeState.m3onSecondaryContainer, 0.12) : ThemeState.wellInCardBg
                                    }
                                    Md3Icon {
                                        anchors.centerIn: parent
                                        name: "close"
                                        size: ThemeState.sc(13)
                                        color: ThemeState.m3onSurfaceVariant
                                    }
                                    Md3StateLayer {
                                        radius: ThemeState.sc(8)
                                        stateColor: ThemeState.m3error
                                        onClicked: SystemServices.removeClipboardItem(card.itemId)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
