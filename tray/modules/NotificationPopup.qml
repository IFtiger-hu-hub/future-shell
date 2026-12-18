import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"
import "../components"

Item {
    id: notifRoot

    required property var screen
    required property string screenName
    property bool isOpen: false
    property bool hostSettled: false

    readonly property real preferredWidth: ThemeState.sc(384)
    readonly property real preferredHeight: {
        const cnt = SystemServices.notificationsCount;
        const est = cnt === 0
            ? ThemeState.sc(118)
            : ((cnt <= 4 && notifList.contentHeight > 0)
                ? notifList.contentHeight
                : Math.min(ThemeState.sc(430), cnt * ThemeState.sc(84)));
        return Math.min(ThemeState.sc(520), Math.max(ThemeState.sc(210), ThemeState.sc(52) + est + ThemeState.sc(38)));
    }
    readonly property int preferredCornerRadius: ThemeState.sc(32)
    readonly property int preferredEdgeOffset: ThemeState.sc(18)

    function formatRelTime(ts) {
        if (!ts)
            return "";
        const diffMin = Math.floor((Date.now() - Number(ts)) / 60000);
        if (diffMin < 1)
            return "刚刚";
        if (diffMin < 60)
            return diffMin + " 分钟前";
        const d = new Date(Number(ts));
        return String(d.getHours()).padStart(2, "0") + ":" + String(d.getMinutes()).padStart(2, "0");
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
                                name: ThemeState.dnd ? "notifications_off" : "notifications"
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
                                    text: "通知中心"
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(14)
                                    font.weight: Font.Bold
                                    color: ThemeState.m3onSurface
                                }
                                Rectangle {
                                    height: ThemeState.sc(18)
                                    implicitWidth: Math.max(ThemeState.sc(20), cntTxt.implicitWidth + ThemeState.sc(10))
                                    radius: height / 2
                                    color: SystemServices.notificationsCount > 0 ? ThemeState.m3primary : ThemeState.wellInCardBg

                                    Text {
                                        id: cntTxt
                                        anchors.centerIn: parent
                                        text: String(SystemServices.notificationsCount)
                                        font.family: ThemeState.uiFont
                                        font.pixelSize: ThemeState.sf(10)
                                        font.weight: Font.Bold
                                        color: SystemServices.notificationsCount > 0 ? ThemeState.m3onPrimary : ThemeState.m3onSurfaceVariant
                                    }
                                }
                            }

                            Text {
                                text: ThemeState.dnd ? "勿扰模式已开启" : (SystemServices.notificationsCount > 0 ? "点击消息可直接唤起对应应用" : "所有消息已读")
                                font.family: ThemeState.uiFont
                                font.pixelSize: ThemeState.sf(10.5)
                                color: ThemeState.m3onSurfaceVariant
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        Item {
                            visible: SystemServices.notificationsCount > 0
                            height: ThemeState.sc(36)
                            implicitWidth: clearRow.implicitWidth + ThemeState.sc(18)

                            Rectangle {
                                anchors.fill: parent
                                radius: ThemeState.sc(10)
                                color: ThemeState.m3secondaryContainer
                            }

                            RowLayout {
                                id: clearRow
                                anchors.centerIn: parent
                                spacing: ThemeState.sc(4)
                                Md3Icon {
                                    name: "clear_all"
                                    size: ThemeState.sc(16)
                                    color: ThemeState.m3onSecondaryContainer
                                }
                                Text {
                                    text: "清空"
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(11.5)
                                    font.weight: Font.DemiBold
                                    color: ThemeState.m3onSecondaryContainer
                                }
                            }

                            Md3StateLayer {
                                radius: ThemeState.sc(10)
                                stateColor: ThemeState.m3onSecondaryContainer
                                onClicked: SystemServices.clearAllNotifications()
                            }
                        }
                    }
                }

                // M3 Grouped Notification Stack (Outer group corners = 18 concentric, inner stack joints = 6, 3px tonal gap)
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    Rectangle {
                        visible: SystemServices.notificationsCount === 0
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
                                    name: "notifications_paused"
                                    size: ThemeState.sc(22)
                                    color: ThemeState.m3onSecondaryContainer
                                }
                            }
                            Text {
                                Layout.alignment: Qt.AlignHCenter
                                text: "暂无通知消息"
                                font.family: ThemeState.uiFont
                                font.pixelSize: ThemeState.sf(12)
                                font.weight: Font.Medium
                                color: ThemeState.m3onSurfaceVariant
                            }
                        }
                    }

                    ListView {
                        id: notifList
                        visible: SystemServices.notificationsCount > 0
                        anchors.fill: parent
                        clip: true
                        spacing: ThemeState.sc(3)
                        cacheBuffer: 160
                        boundsBehavior: Flickable.StopAtBounds
                        model: SystemServices.notificationsModel
                        delegate: Rectangle {
                            id: notifCard
                            required property var modelData
                            required property int index

                            readonly property bool isFirst: index === 0
                            readonly property bool isLast: index === notifList.count - 1
                            readonly property real outerR: ThemeState.sc(18)
                            readonly property real jointR: ThemeState.sc(6)

                            width: notifList.width
                            height: nRow.implicitHeight + ThemeState.sc(20)
                            topLeftRadius: isFirst ? outerR : jointR
                            topRightRadius: isFirst ? outerR : jointR
                            bottomLeftRadius: isLast ? outerR : jointR
                            bottomRightRadius: isLast ? outerR : jointR
                            color: ThemeState.tileBg

                            Behavior on color { ColorAnimation { duration: ThemeState.durFastEffects } }

                            HoverHandler { id: cardHover }

                            RowLayout {
                                id: nRow
                                anchors.fill: parent
                                anchors.margins: ThemeState.sc(10)
                                spacing: ThemeState.sc(10)

                                // Concentric leading app badge (R = max(6, corner - 10) => 8 on cap, 6 on joint)
                                Rectangle {
                                    Layout.alignment: Qt.AlignTop
                                    width: ThemeState.sc(34)
                                    height: ThemeState.sc(34)
                                    topLeftRadius: notifCard.isFirst ? ThemeState.sc(8) : ThemeState.sc(6)
                                    bottomLeftRadius: notifCard.isLast ? ThemeState.sc(8) : ThemeState.sc(6)
                                    topRightRadius: ThemeState.sc(8)
                                    bottomRightRadius: ThemeState.sc(8)
                                    color: ThemeState.m3secondaryContainer

                                    Md3Icon {
                                        anchors.centerIn: parent
                                        name: "notifications"
                                        size: ThemeState.sc(17)
                                        fill: 1.0
                                        color: ThemeState.m3onSecondaryContainer
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: ThemeState.sc(3)

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: ThemeState.sc(6)

                                        Text {
                                            Layout.fillWidth: true
                                            text: notifCard.modelData.appName || "系统通知"
                                            font.family: ThemeState.uiFont
                                            font.pixelSize: ThemeState.sf(11)
                                            font.weight: Font.DemiBold
                                            color: ThemeState.m3primary
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            text: notifRoot.formatRelTime(notifCard.modelData.ts)
                                            font.family: ThemeState.uiFont
                                            font.pixelSize: ThemeState.sf(10)
                                            color: ThemeState.m3onSurfaceVariant
                                        }

                                        Item {
                                            width: ThemeState.sc(22)
                                            height: ThemeState.sc(22)
                                        }
                                    }

                                    Text {
                                        visible: (notifCard.modelData.summary || "") !== ""
                                        Layout.fillWidth: true
                                        text: notifCard.modelData.summary || ""
                                        font.family: ThemeState.uiFont
                                        font.pixelSize: ThemeState.sf(12.5)
                                        font.weight: Font.DemiBold
                                        color: ThemeState.m3onSurface
                                        wrapMode: Text.Wrap
                                    }

                                    Text {
                                        visible: (notifCard.modelData.body || "") !== ""
                                        Layout.fillWidth: true
                                        text: notifCard.modelData.body || ""
                                        font.family: ThemeState.uiFont
                                        font.pixelSize: ThemeState.sf(11.5)
                                        color: ThemeState.m3onSurfaceVariant
                                        wrapMode: Text.Wrap
                                        maximumLineCount: 3
                                        elide: Text.ElideRight
                                    }
                                }
                            }

                            Md3StateLayer {
                                topLeftRadius: notifCard.topLeftRadius
                                topRightRadius: notifCard.topRightRadius
                                bottomLeftRadius: notifCard.bottomLeftRadius
                                bottomRightRadius: notifCard.bottomRightRadius
                                stateColor: ThemeState.m3primary
                                onClicked: SystemServices.activateNotification(notifCard.modelData)
                            }

                            Item {
                                z: 2
                                width: ThemeState.sc(22)
                                height: ThemeState.sc(22)
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.topMargin: ThemeState.sc(10)
                                anchors.rightMargin: ThemeState.sc(10)

                                Rectangle {
                                    anchors.fill: parent
                                    radius: ThemeState.sc(7)
                                    color: cardHover.hovered ? ThemeState.wellInCardBg : "transparent"
                                }
                                Md3Icon {
                                    anchors.centerIn: parent
                                    name: "close"
                                    size: ThemeState.sc(14)
                                    color: ThemeState.m3onSurfaceVariant
                                }
                                Md3StateLayer {
                                    radius: ThemeState.sc(7)
                                    stateColor: ThemeState.m3error
                                    onClicked: SystemServices.dismissNotification(notifCard.modelData)
                                }
                            }
                        }
                    }
                }
            }
        }
