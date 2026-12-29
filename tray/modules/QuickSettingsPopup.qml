import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../theme"
import "../services"
import "../components"

Item {
    id: qsRoot

    required property var screen
    required property string screenName
    property bool isOpen: false
    property bool hostSettled: false

    property string expandSection: "" // "" | "wifi" | "bt"

    readonly property bool horizontalBar: ThemeState.edgeFor(qsRoot.screenName) === "top" || ThemeState.edgeFor(qsRoot.screenName) === "bottom"
    readonly property real basePopupW: ThemeState.sc(404)
    readonly property real maxPopupW: Math.max(260, (qsRoot.screen ? qsRoot.screen.width : 1280) - ThemeState.sc(84))
    readonly property real preferredWidth: Math.min(maxPopupW, basePopupW)
    readonly property real preferredHeight: Math.min(
        (qsRoot.screen ? qsRoot.screen.height : 800) - ThemeState.sc(horizontalBar ? 96 : 48),
        Math.max(ThemeState.sc(200), contentCol.implicitHeight + ThemeState.sc(28))
    )
    readonly property int preferredCornerRadius: ThemeState.sc(32)
    readonly property int preferredEdgeOffset: ThemeState.sc(18)

    onIsOpenChanged: {
        if (isOpen) {
            SystemServices.refreshWifi();
            SystemServices.refreshBrightness();
            SystemServices.refreshPowerProfile();
        } else {
            expandSection = "";
        }
    }
    Component.onCompleted: {
        if (isOpen) {
            SystemServices.refreshWifi();
            SystemServices.refreshBrightness();
            SystemServices.refreshPowerProfile();
        }
    }

    Flickable {
        anchors.fill: parent
        anchors.margins: ThemeState.sc(14)
        contentWidth: width
        contentHeight: contentCol.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: contentCol
            width: parent.width
            spacing: ThemeState.sc(10)

                    // 1. M3 Expressive Hero Header Card (R1 = 18, P1 = 8 => inner action buttons R2 = 10)
                    Rectangle {
                        Layout.fillWidth: true
                        height: ThemeState.sc(60)
                        radius: ThemeState.sc(18)
                        color: ThemeState.tileBg

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: ThemeState.sc(14)
                            anchors.rightMargin: ThemeState.sc(8)
                            spacing: ThemeState.sc(8)

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: -ThemeState.sc(2)

                                Text {
                                    text: SystemServices.timeText
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(25)
                                    font.weight: Font.Bold
                                    color: ThemeState.m3onSurface
                                }

                                Text {
                                    text: SystemServices.dateText
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(11.5)
                                    font.weight: Font.DemiBold
                                    color: ThemeState.m3primary
                                }
                            }

                            Rectangle {
                                visible: SystemServices.hasBattery
                                radius: ThemeState.sc(10)
                                height: ThemeState.sc(38)
                                implicitWidth: batRow.implicitWidth + ThemeState.sc(16)
                                color: SystemServices.batteryCharging ? ThemeState.m3tertiaryContainer : ThemeState.wellInCardBg

                                RowLayout {
                                    id: batRow
                                    anchors.centerIn: parent
                                    spacing: ThemeState.sc(4)
                                    Md3Icon {
                                        name: SystemServices.batteryIcon
                                        size: ThemeState.sc(16)
                                        fill: SystemServices.batteryCharging ? 1.0 : 0.0
                                        color: SystemServices.batteryCharging ? ThemeState.m3onTertiaryContainer : ThemeState.m3primary
                                    }
                                    Text {
                                        text: SystemServices.batteryPercent + "%"
                                        font.family: ThemeState.uiFont
                                        font.pixelSize: ThemeState.sf(12)
                                        font.weight: Font.Bold
                                        color: SystemServices.batteryCharging ? ThemeState.m3onTertiaryContainer : ThemeState.m3onSurface
                                    }
                                }
                            }

                            CircleActionBtn {
                                iconName: "lock"
                                size: ThemeState.sc(38)
                                cornerR: ThemeState.sc(10)
                                bgTone: ThemeState.m3secondaryContainer
                                fgTone: ThemeState.m3onSecondaryContainer
                                onClicked: SystemServices.lockScreen()
                            }
                            CircleActionBtn {
                                iconName: "power_settings_new"
                                size: ThemeState.sc(38)
                                cornerR: ThemeState.sc(10)
                                bgTone: ThemeState.m3errorContainer
                                fgTone: ThemeState.m3onErrorContainer
                                onClicked: SystemServices.openPowerMenu()
                            }
                        }
                    }

                    // 2. 2x2 M3 Expressive Quick Setting Tiles (Active = vibrant m3primary stadium pill; Inactive = concentric tonal card)
                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        rowSpacing: ThemeState.sc(8)
                        columnSpacing: ThemeState.sc(8)

                        ExpandableTile {
                            iconName: SystemServices.wifiIcon
                            title: "Wi-Fi"
                            subtitle: SystemServices.wifiEnabled ? (SystemServices.wifiSsid || "未连接") : "已关闭"
                            active: SystemServices.wifiEnabled
                            expanded: qsRoot.expandSection === "wifi"
                            outerCorner: "tl"
                            onToggled: SystemServices.toggleWifi()
                            onExpandClicked: {
                                qsRoot.expandSection = (qsRoot.expandSection === "wifi" ? "" : "wifi");
                                if (qsRoot.expandSection === "wifi")
                                    SystemServices.refreshWifi();
                            }
                        }

                        ExpandableTile {
                            iconName: SystemServices.btIcon
                            title: "蓝牙"
                            subtitle: SystemServices.btEnabled ? (SystemServices.btDeviceName || "已开启") : "已关闭"
                            active: SystemServices.btEnabled
                            expanded: qsRoot.expandSection === "bt"
                            outerCorner: "tr"
                            onToggled: SystemServices.toggleBluetooth()
                            onExpandClicked: qsRoot.expandSection = (qsRoot.expandSection === "bt" ? "" : "bt")
                        }

                        SimpleTile {
                            iconName: "bedtime"
                            title: "护眼模式"
                            subtitle: ThemeState.nightLight ? "暖色滤蓝光" : "已关闭"
                            active: ThemeState.nightLight
                            outerCorner: "bl"
                            onClicked: SystemServices.toggleNightLight()
                        }

                        SimpleTile {
                            iconName: "do_not_disturb_on"
                            title: "勿扰模式"
                            subtitle: ThemeState.dnd ? "已静音弹窗" : "正常接收"
                            active: ThemeState.dnd
                            outerCorner: "br"
                            onClicked: ThemeState.setSetting("dnd", !ThemeState.dnd)
                        }
                    }

                    // Expandable Wi-Fi Sub-Card (R1 = 18, P1 = 6 => inner row R2 = 12 concentric!)
                    Rectangle {
                        visible: qsRoot.expandSection === "wifi" && SystemServices.wifiEnabled
                        Layout.fillWidth: true
                        implicitHeight: wifiListCol.implicitHeight + ThemeState.sc(12)
                        radius: ThemeState.sc(18)
                        color: ThemeState.tileBg

                        ColumnLayout {
                            id: wifiListCol
                            anchors.fill: parent
                            anchors.margins: ThemeState.sc(6)
                            spacing: ThemeState.sc(3)

                            Repeater {
                                model: SystemServices.wifiList
                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    height: ThemeState.sc(38)
                                    radius: ThemeState.sc(12)
                                    color: modelData.active ? ThemeState.m3secondaryContainer : "transparent"

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: ThemeState.sc(10)
                                        anchors.rightMargin: ThemeState.sc(10)
                                        spacing: ThemeState.sc(8)

                                        Md3Icon {
                                            name: modelData.signal >= 70 ? "signal_wifi_4_bar" : (modelData.signal >= 40 ? "network_wifi_3_bar" : "network_wifi_1_bar")
                                            size: ThemeState.sc(16)
                                            color: modelData.active ? ThemeState.m3onSecondaryContainer : ThemeState.m3primary
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.ssid
                                            font.family: ThemeState.uiFont
                                            font.pixelSize: ThemeState.sf(12)
                                            font.weight: modelData.active ? Font.DemiBold : Font.Normal
                                            elide: Text.ElideRight
                                            color: modelData.active ? ThemeState.m3onSecondaryContainer : ThemeState.m3onSurface
                                        }
                                        Md3Icon {
                                            visible: (modelData.security || "") !== ""
                                            name: "lock"
                                            size: ThemeState.sc(13)
                                            color: ThemeState.m3onSurfaceVariant
                                        }
                                        Text {
                                            text: modelData.signal + "%"
                                            font.family: ThemeState.uiFont
                                            font.pixelSize: ThemeState.sf(11)
                                            color: ThemeState.m3onSurfaceVariant
                                        }
                                    }

                                    Md3StateLayer {
                                        radius: ThemeState.sc(12)
                                        stateColor: modelData.active ? ThemeState.m3onSecondaryContainer : ThemeState.m3onSurface
                                        onClicked: SystemServices.connectWifi(modelData.ssid)
                                    }
                                }
                            }
                        }
                    }

                    // Expandable Bluetooth Devices Sub-Card (R1 = 18, P1 = 6 => inner row R2 = 12 concentric!)
                    Rectangle {
                        visible: qsRoot.expandSection === "bt" && SystemServices.btEnabled
                        Layout.fillWidth: true
                        implicitHeight: btListCol.implicitHeight + ThemeState.sc(12)
                        radius: ThemeState.sc(18)
                        color: ThemeState.tileBg

                        ColumnLayout {
                            id: btListCol
                            anchors.fill: parent
                            anchors.margins: ThemeState.sc(6)
                            spacing: ThemeState.sc(3)

                            Text {
                                visible: SystemServices.btDevices.length === 0
                                Layout.fillWidth: true
                                Layout.margins: ThemeState.sc(6)
                                horizontalAlignment: Text.AlignHCenter
                                text: "暂无已配对蓝牙设备"
                                font.family: ThemeState.uiFont
                                font.pixelSize: ThemeState.sf(12)
                                color: ThemeState.m3onSurfaceVariant
                            }

                            Repeater {
                                model: SystemServices.btDevices
                                delegate: Rectangle {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    height: ThemeState.sc(38)
                                    radius: ThemeState.sc(12)
                                    color: modelData.connected ? ThemeState.m3secondaryContainer : "transparent"

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: ThemeState.sc(10)
                                        anchors.rightMargin: ThemeState.sc(10)
                                        spacing: ThemeState.sc(8)

                                        Md3Icon {
                                            name: modelData.connected ? "bluetooth_connected" : "bluetooth"
                                            size: ThemeState.sc(16)
                                            fill: modelData.connected ? 1.0 : 0.0
                                            color: modelData.connected ? ThemeState.m3onSecondaryContainer : ThemeState.m3onSurfaceVariant
                                        }
                                        Text {
                                            Layout.fillWidth: true
                                            text: modelData.name || "未知设备"
                                            font.family: ThemeState.uiFont
                                            font.pixelSize: ThemeState.sf(12)
                                            font.weight: modelData.connected ? Font.DemiBold : Font.Normal
                                            elide: Text.ElideRight
                                            color: modelData.connected ? ThemeState.m3onSecondaryContainer : ThemeState.m3onSurface
                                        }
                                        Text {
                                            visible: modelData.connected && modelData.batteryAvailable
                                            text: modelData.batteryAvailable ? Math.round(modelData.battery * 100) + "%" : ""
                                            font.family: ThemeState.uiFont
                                            font.pixelSize: ThemeState.sf(11)
                                            color: ThemeState.m3onSecondaryContainer
                                        }
                                    }

                                    Md3StateLayer {
                                        radius: ThemeState.sc(12)
                                        stateColor: modelData.connected ? ThemeState.m3onSecondaryContainer : ThemeState.m3onSurface
                                        onClicked: SystemServices.toggleBtDevice(modelData)
                                    }
                                }
                            }
                        }
                    }

                    // 2b. Power Performance Mode Segmented Switcher (R1 = 18, P1 = 4 => pill R2 = 14 concentric!)
                    Rectangle {
                        visible: SystemServices.hasPowerProfiles
                        Layout.fillWidth: true
                        height: ThemeState.sc(40)
                        radius: ThemeState.sc(18)
                        color: ThemeState.tileBg

                        readonly property var modeDefs: [
                            { key: "power-saver", label: "省电", icon: "energy_savings_leaf" },
                            { key: "balanced", label: "平衡", icon: "balance" },
                            { key: "performance", label: "性能", icon: "bolt" }
                        ]
                        readonly property int activeIdx: Math.max(0, ["power-saver", "balanced", "performance"].indexOf(SystemServices.powerProfile))

                        Md3LiquidSegIndicator {
                            anchors.fill: parent
                            anchors.margins: ThemeState.sc(4)
                            count: 3
                            activeIndex: parent.activeIdx
                            pillRadius: ThemeState.sc(14)
                            pillColor: SystemServices.powerProfile === "performance"
                                ? ThemeState.m3primary
                                : (SystemServices.powerProfile === "power-saver" ? ThemeState.m3tertiaryContainer : ThemeState.m3secondaryContainer)
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: ThemeState.sc(4)
                            spacing: 2

                            Repeater {
                                model: parent.parent.modeDefs
                                delegate: Item {
                                    required property var modelData
                                    readonly property bool selected: SystemServices.powerProfile === modelData.key
                                    readonly property bool isPerf: modelData.key === "performance" && selected
                                    readonly property bool isSaver: modelData.key === "power-saver" && selected
                                    readonly property color fgColor: selected
                                        ? (isPerf ? ThemeState.m3onPrimary : (isSaver ? ThemeState.m3onTertiaryContainer : ThemeState.m3onSecondaryContainer))
                                        : ThemeState.m3onSurfaceVariant
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true

                                    RowLayout {
                                        anchors.centerIn: parent
                                        spacing: ThemeState.sc(4)
                                        Md3Icon {
                                            name: modelData.icon
                                            size: ThemeState.sc(15)
                                            fill: selected ? 1.0 : 0.0
                                            color: fgColor
                                        }
                                        Text {
                                            text: modelData.label
                                            font.family: ThemeState.uiFont
                                            font.pixelSize: ThemeState.sf(11)
                                            font.weight: selected ? Font.DemiBold : Font.Medium
                                            color: fgColor
                                        }
                                    }

                                    Md3StateLayer {
                                        radius: ThemeState.sc(14)
                                        stateColor: fgColor
                                        onClicked: SystemServices.setPowerProfile(modelData.key)
                                    }
                                }
                            }
                        }
                    }

                    // 3. M3 Expressive Grouped Sliders Stack (Outer caps = 18 concentric, inner stack joints = 6)
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: ThemeState.sc(3)

                        Repeater {
                            id: dispSlidersRep
                            model: SystemServices.displayBrightnessList
                            delegate: Md3Slider {
                                required property var modelData
                                required property int index
                                Layout.fillWidth: true
                                throttleMs: 70
                                topRadius: index === 0 ? ThemeState.sc(18) : ThemeState.sc(6)
                                bottomRadius: ThemeState.sc(6)
                                icon: modelData.internal ? "brightness_6" : "desktop_windows"
                                label: modelData.internal
                                    ? "内置屏幕亮度"
                                    : ("外接显示器 · " + (modelData.label || "Display"))
                                value: SystemServices.displayRatios[modelData.id] !== undefined
                                    ? SystemServices.displayRatios[modelData.id]
                                    : (modelData.ratio !== undefined ? modelData.ratio : 1.0)
                                onMoved: v => SystemServices.setDisplayBrightness(modelData.id, v)
                            }
                        }

                        Md3Slider {
                            visible: SystemServices.displayBrightnessList.length === 0 && SystemServices.hasBacklight
                            Layout.fillWidth: true
                            topRadius: ThemeState.sc(18)
                            bottomRadius: ThemeState.sc(6)
                            icon: "brightness_6"
                            label: "屏幕亮度"
                            value: SystemServices.brightness
                            onMoved: v => SystemServices.setBrightness(v)
                        }

                        Md3Slider {
                            Layout.fillWidth: true
                            topRadius: (SystemServices.displayBrightnessList.length > 0 || SystemServices.hasBacklight)
                                ? ThemeState.sc(6)
                                : ThemeState.sc(18)
                            bottomRadius: ThemeState.sc(18)
                            icon: SystemServices.volumeIcon
                            iconClickable: true
                            label: SystemServices.muted ? "音频已静音" : "媒体音量"
                            value: Math.min(1.0, SystemServices.volume)
                            onMoved: v => SystemServices.setVolume(v)
                            onIconClicked: SystemServices.toggleMute()
                        }
                    }

                    // 4. MPRIS Media Card (R1 = 18, P1 = 8 => album art & play squircle R2 = 10 concentric!)
                    Rectangle {
                        visible: SystemServices.activePlayer !== null
                        Layout.fillWidth: true
                        height: ThemeState.sc(68)
                        radius: ThemeState.sc(18)
                        color: ThemeState.m3secondaryContainer

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: ThemeState.sc(8)
                            spacing: ThemeState.sc(10)

                            Rectangle {
                                width: ThemeState.sc(52)
                                height: ThemeState.sc(52)
                                radius: ThemeState.sc(10)
                                color: ThemeState.m3primaryContainer
                                clip: true

                                Md3Icon {
                                    anchors.centerIn: parent
                                    visible: artImg.status !== Image.Ready
                                    name: "music_note"
                                    size: ThemeState.sc(22)
                                    fill: 1.0
                                    color: ThemeState.m3onPrimaryContainer
                                }

                                Image {
                                    id: artImg
                                    anchors.fill: parent
                                    source: SystemServices.activePlayer ? (SystemServices.activePlayer.trackArtUrl || "") : ""
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: false
                                    sourceSize: Qt.size(104, 104)
                                    smooth: true
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                Text {
                                    Layout.fillWidth: true
                                    text: SystemServices.activePlayer ? (SystemServices.activePlayer.trackTitle || SystemServices.activePlayer.identity || "媒体播放") : ""
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(13)
                                    font.weight: Font.Bold
                                    color: ThemeState.m3onSecondaryContainer
                                    elide: Text.ElideRight
                                }
                                Text {
                                    Layout.fillWidth: true
                                    text: SystemServices.activePlayer ? (SystemServices.activePlayer.trackArtist || "") : ""
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(11)
                                    color: ThemeState.m3onSecondaryContainer
                                    opacity: 0.82
                                    elide: Text.ElideRight
                                }
                            }

                            CircleActionBtn {
                                iconName: "skip_previous"
                                size: ThemeState.sc(32)
                                cornerR: ThemeState.sc(9)
                                bgTone: Qt.rgba(1, 1, 1, ThemeState.isLight ? 0.45 : 0.08)
                                fgTone: ThemeState.m3onSecondaryContainer
                                onClicked: if (SystemServices.activePlayer) SystemServices.activePlayer.previous()
                            }
                            CircleActionBtn {
                                iconName: (SystemServices.activePlayer && SystemServices.activePlayer.isPlaying) ? "pause" : "play_arrow"
                                highlighted: true
                                size: ThemeState.sc(38)
                                cornerR: ThemeState.sc(10)
                                onClicked: if (SystemServices.activePlayer) SystemServices.activePlayer.togglePlaying()
                            }
                            CircleActionBtn {
                                iconName: "skip_next"
                                size: ThemeState.sc(32)
                                cornerR: ThemeState.sc(9)
                                bgTone: Qt.rgba(1, 1, 1, ThemeState.isLight ? 0.45 : 0.08)
                                fgTone: ThemeState.m3onSecondaryContainer
                                onClicked: if (SystemServices.activePlayer) SystemServices.activePlayer.next()
                            }
                        }
                    }
                }
            }

        component CircleActionBtn: Item {
            id: cBtn
            property string iconName: ""
            property bool highlighted: false
            property int size: 34
            property real cornerR: size / 2
            property color bgTone: ThemeState.wellInCardBg
            property color fgTone: ThemeState.m3onSurface
            signal clicked()

            width: size
            height: size

            Rectangle {
                anchors.fill: parent
                radius: cBtn.cornerR
                color: cBtn.highlighted ? ThemeState.m3primary : cBtn.bgTone
            }

            Md3Icon {
                anchors.centerIn: parent
                name: cBtn.iconName
                size: Math.round(cBtn.size * 0.5)
                fill: cBtn.highlighted ? 1.0 : 0.0
                color: cBtn.highlighted ? ThemeState.m3onPrimary : cBtn.fgTone
            }

            Md3StateLayer {
                radius: cBtn.cornerR
                stateColor: cBtn.highlighted ? ThemeState.m3onPrimary : cBtn.fgTone
                onClicked: cBtn.clicked()
            }
        }

        component ExpandableTile: Rectangle {
            id: etile
            property string iconName: ""
            property string title: ""
            property string subtitle: ""
            property bool active: false
            property bool expanded: false
            property string outerCorner: "" // "tl" | "tr" | "bl" | "br"
            signal toggled()
            signal expandClicked()

            readonly property real pillR: height * 0.5
            readonly property real capR: ThemeState.sc(18)
            readonly property real inR: ThemeState.sc(12)

            Layout.fillWidth: true
            height: ThemeState.sc(66)
            topLeftRadius: active ? pillR : (outerCorner === "tl" ? capR : inR)
            topRightRadius: active ? pillR : (outerCorner === "tr" ? capR : inR)
            bottomLeftRadius: active ? pillR : (outerCorner === "bl" ? capR : inR)
            bottomRightRadius: active ? pillR : (outerCorner === "br" ? capR : inR)
            color: active ? ThemeState.m3primary : ThemeState.tileBg

            Behavior on topLeftRadius { NumberAnimation { duration: ThemeState.durFastSpatial; easing.type: Easing.BezierSpline; easing.bezierCurve: ThemeState.curveFastSpatial } }
            Behavior on topRightRadius { NumberAnimation { duration: ThemeState.durFastSpatial; easing.type: Easing.BezierSpline; easing.bezierCurve: ThemeState.curveFastSpatial } }
            Behavior on bottomLeftRadius { NumberAnimation { duration: ThemeState.durFastSpatial; easing.type: Easing.BezierSpline; easing.bezierCurve: ThemeState.curveFastSpatial } }
            Behavior on bottomRightRadius { NumberAnimation { duration: ThemeState.durFastSpatial; easing.type: Easing.BezierSpline; easing.bezierCurve: ThemeState.curveFastSpatial } }
            Behavior on color { ColorAnimation { duration: ThemeState.durFastEffects } }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: ThemeState.sc(10)
                anchors.rightMargin: ThemeState.sc(42)
                spacing: ThemeState.sc(9)

                Rectangle {
                    width: ThemeState.sc(40)
                    height: ThemeState.sc(40)
                    radius: etile.active ? (width * 0.5) : ThemeState.sc(10)
                    color: etile.active ? ThemeState.m3primaryContainer : ThemeState.wellInCardBg

                    Behavior on radius { NumberAnimation { duration: ThemeState.durFastSpatial } }

                    Md3Icon {
                        anchors.centerIn: parent
                        name: etile.iconName
                        size: ThemeState.sc(19)
                        fill: etile.active ? 1.0 : 0.0
                        color: etile.active ? ThemeState.m3onPrimaryContainer : ThemeState.m3onSurfaceVariant
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        Layout.fillWidth: true
                        text: etile.title
                        font.family: ThemeState.uiFont
                        font.pixelSize: ThemeState.sf(12.5)
                        font.weight: Font.Bold
                        color: etile.active ? ThemeState.m3onPrimary : ThemeState.m3onSurface
                    }
                    Text {
                        Layout.fillWidth: true
                        text: etile.subtitle
                        font.family: ThemeState.uiFont
                        font.pixelSize: ThemeState.sf(11)
                        elide: Text.ElideRight
                        color: etile.active ? ThemeState.m3onPrimary : ThemeState.m3onSurfaceVariant
                        opacity: etile.active ? 0.90 : 0.85
                    }
                }
            }

            Rectangle {
                x: parent.width - ThemeState.sc(36)
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: ThemeState.sc(24)
                color: etile.active ? Qt.alpha(ThemeState.m3onPrimary, 0.24) : ThemeState.m3outlineVariant
                opacity: 0.7
            }

            Md3StateLayer {
                anchors.fill: parent
                anchors.rightMargin: ThemeState.sc(36)
                topLeftRadius: etile.topLeftRadius
                bottomLeftRadius: etile.bottomLeftRadius
                topRightRadius: ThemeState.sc(4)
                bottomRightRadius: ThemeState.sc(4)
                stateColor: etile.active ? ThemeState.m3onPrimary : ThemeState.m3onSurface
                onClicked: etile.toggled()
            }

            Item {
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.right: parent.right
                width: ThemeState.sc(35)

                Md3Icon {
                    anchors.centerIn: parent
                    name: "keyboard_arrow_down"
                    size: ThemeState.sc(18)
                    rotation: etile.expanded ? 180 : 0
                    color: etile.active ? ThemeState.m3onPrimary : ThemeState.m3onSurfaceVariant
                    Behavior on rotation {
                        NumberAnimation { duration: ThemeState.durStandard; easing.type: Easing.BezierSpline; easing.bezierCurve: ThemeState.curveStandard }
                    }
                }

                Md3StateLayer {
                    topLeftRadius: ThemeState.sc(4)
                    bottomLeftRadius: ThemeState.sc(4)
                    topRightRadius: etile.topRightRadius
                    bottomRightRadius: etile.bottomRightRadius
                    stateColor: etile.active ? ThemeState.m3onPrimary : ThemeState.m3onSurface
                    onClicked: etile.expandClicked()
                }
            }
        }

        component SimpleTile: Rectangle {
            id: stile
            property string iconName: ""
            property string title: ""
            property string subtitle: ""
            property bool active: false
            property string outerCorner: ""
            signal clicked()

            readonly property real pillR: height * 0.5
            readonly property real capR: ThemeState.sc(18)
            readonly property real inR: ThemeState.sc(12)

            Layout.fillWidth: true
            height: ThemeState.sc(66)
            topLeftRadius: active ? pillR : (outerCorner === "tl" ? capR : inR)
            topRightRadius: active ? pillR : (outerCorner === "tr" ? capR : inR)
            bottomLeftRadius: active ? pillR : (outerCorner === "bl" ? capR : inR)
            bottomRightRadius: active ? pillR : (outerCorner === "br" ? capR : inR)
            color: active ? ThemeState.m3primary : ThemeState.tileBg

            Behavior on topLeftRadius { NumberAnimation { duration: ThemeState.durFastSpatial; easing.type: Easing.BezierSpline; easing.bezierCurve: ThemeState.curveFastSpatial } }
            Behavior on topRightRadius { NumberAnimation { duration: ThemeState.durFastSpatial; easing.type: Easing.BezierSpline; easing.bezierCurve: ThemeState.curveFastSpatial } }
            Behavior on bottomLeftRadius { NumberAnimation { duration: ThemeState.durFastSpatial; easing.type: Easing.BezierSpline; easing.bezierCurve: ThemeState.curveFastSpatial } }
            Behavior on bottomRightRadius { NumberAnimation { duration: ThemeState.durFastSpatial; easing.type: Easing.BezierSpline; easing.bezierCurve: ThemeState.curveFastSpatial } }
            Behavior on color { ColorAnimation { duration: ThemeState.durFastEffects } }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: ThemeState.sc(10)
                anchors.rightMargin: ThemeState.sc(10)
                spacing: ThemeState.sc(9)

                Rectangle {
                    width: ThemeState.sc(40)
                    height: ThemeState.sc(40)
                    radius: stile.active ? (width * 0.5) : ThemeState.sc(10)
                    color: stile.active ? ThemeState.m3primaryContainer : ThemeState.wellInCardBg

                    Behavior on radius { NumberAnimation { duration: ThemeState.durFastSpatial } }

                    Md3Icon {
                        anchors.centerIn: parent
                        name: stile.iconName
                        size: ThemeState.sc(19)
                        fill: stile.active ? 1.0 : 0.0
                        color: stile.active ? ThemeState.m3onPrimaryContainer : ThemeState.m3onSurfaceVariant
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Text {
                        Layout.fillWidth: true
                        text: stile.title
                        font.family: ThemeState.uiFont
                        font.pixelSize: ThemeState.sf(12.5)
                        font.weight: Font.Bold
                        color: stile.active ? ThemeState.m3onPrimary : ThemeState.m3onSurface
                    }
                    Text {
                        Layout.fillWidth: true
                        text: stile.subtitle
                        font.family: ThemeState.uiFont
                        font.pixelSize: ThemeState.sf(11)
                        elide: Text.ElideRight
                        color: stile.active ? ThemeState.m3onPrimary : ThemeState.m3onSurfaceVariant
                        opacity: stile.active ? 0.90 : 0.85
                    }
                }
            }

            Md3StateLayer {
                topLeftRadius: stile.topLeftRadius
                topRightRadius: stile.topRightRadius
                bottomLeftRadius: stile.bottomLeftRadius
                bottomRightRadius: stile.bottomRightRadius
                stateColor: stile.active ? ThemeState.m3onPrimary : ThemeState.m3onSurface
                onClicked: stile.clicked()
            }
        }
    }
