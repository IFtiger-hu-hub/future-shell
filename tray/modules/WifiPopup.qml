import QtQuick
import QtQuick.Layouts
import "../theme"
import "../services"
import "../components"

Item {
    id: wifiRoot

    required property var screen
    required property string screenName
    property bool isOpen: false
    property bool hostSettled: false

    property string passwordSsid: ""
    property string passwordDraft: ""
    property bool showPassword: false

    readonly property bool horizontalBar: ThemeState.edgeFor(wifiRoot.screenName) === "top" || ThemeState.edgeFor(wifiRoot.screenName) === "bottom"
    readonly property real basePopupW: ThemeState.sc(344)
    readonly property real maxPopupW: Math.max(260, (wifiRoot.screen ? wifiRoot.screen.width : 1280) - ThemeState.sc(84))
    readonly property real preferredWidth: Math.min(maxPopupW, basePopupW)
    readonly property real preferredHeight: Math.min(
        (wifiRoot.screen ? wifiRoot.screen.height : 800) - ThemeState.sc(horizontalBar ? 96 : 48),
        Math.max(ThemeState.sc(168), contentCol.implicitHeight + ThemeState.sc(28))
    )
    readonly property int preferredCornerRadius: ThemeState.sc(28)
    readonly property int preferredEdgeOffset: ThemeState.sc(18)

    onIsOpenChanged: {
        if (isOpen) {
            SystemServices.wifiError = "";
            SystemServices.refreshWifi(true);
        } else {
            passwordSsid = "";
            passwordDraft = "";
            showPassword = false;
        }
    }
    Component.onCompleted: {
        if (isOpen)
            SystemServices.refreshWifi(true);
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

            // Header
            RowLayout {
                Layout.fillWidth: true
                spacing: ThemeState.sc(8)

                Rectangle {
                    width: ThemeState.sc(34)
                    height: ThemeState.sc(34)
                    radius: ThemeState.sc(12)
                    color: SystemServices.wifiEnabled ? ThemeState.m3primaryContainer : ThemeState.wellBg
                    Md3Icon {
                        anchors.centerIn: parent
                        name: SystemServices.wifiIcon
                        size: ThemeState.sc(18)
                        color: SystemServices.wifiEnabled ? ThemeState.m3onPrimaryContainer : ThemeState.m3onSurfaceVariant
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Text {
                        text: "无线网络"
                        font.family: ThemeState.uiFont
                        font.pixelSize: ThemeState.sf(15)
                        font.weight: Font.Bold
                        color: ThemeState.m3onSurface
                    }
                    Text {
                        text: SystemServices.wifiConnectingSsid !== ""
                            ? ("正在连接 " + SystemServices.wifiConnectingSsid + "...")
                            : (SystemServices.wifiEnabled ? (SystemServices.wifiSsid || "未连接") : "已关闭")
                        font.family: ThemeState.uiFont
                        font.pixelSize: ThemeState.sf(11)
                        color: ThemeState.m3onSurfaceVariant
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }

                // Rescan
                Rectangle {
                    visible: SystemServices.wifiEnabled
                    width: ThemeState.sc(32)
                    height: ThemeState.sc(32)
                    radius: ThemeState.sc(16)
                    color: ThemeState.wellBg
                    Md3Icon {
                        anchors.centerIn: parent
                        name: "refresh"
                        size: ThemeState.sc(16)
                        color: ThemeState.m3onSurface
                    }
                    Md3StateLayer {
                        radius: ThemeState.sc(16)
                        stateColor: ThemeState.m3onSurface
                        onClicked: SystemServices.refreshWifi(true)
                    }
                }

                // Open full QuickSettings
                Rectangle {
                    width: ThemeState.sc(32)
                    height: ThemeState.sc(32)
                    radius: ThemeState.sc(16)
                    color: ThemeState.wellBg
                    Md3Icon {
                        anchors.centerIn: parent
                        name: "tune"
                        size: ThemeState.sc(16)
                        color: ThemeState.m3onSurface
                    }
                    Md3StateLayer {
                        radius: ThemeState.sc(16)
                        stateColor: ThemeState.m3onSurface
                        onClicked: ThemeState.togglePopup("quicksettings", wifiRoot.screenName)
                    }
                }

                Md3Switch {
                    checked: SystemServices.wifiEnabled
                    onToggled: SystemServices.toggleWifi()
                }
            }

            // Error banner
            Rectangle {
                visible: SystemServices.wifiError !== ""
                Layout.fillWidth: true
                implicitHeight: errText.implicitHeight + ThemeState.sc(14)
                radius: ThemeState.sc(12)
                color: ThemeState.m3errorContainer
                Text {
                    id: errText
                    anchors.fill: parent
                    anchors.margins: ThemeState.sc(7)
                    text: SystemServices.wifiError
                    font.family: ThemeState.uiFont
                    font.pixelSize: ThemeState.sf(11.5)
                    color: ThemeState.m3onErrorContainer
                    wrapMode: Text.Wrap
                }
            }

            // Network list
            ColumnLayout {
                visible: SystemServices.wifiEnabled
                Layout.fillWidth: true
                spacing: ThemeState.sc(6)

                Repeater {
                    model: SystemServices.wifiList
                    delegate: ColumnLayout {
                        id: netDelegate
                        required property var modelData
                        readonly property bool isActive: modelData.active === true
                        readonly property bool isSecured: (modelData.security || "") !== "" && (modelData.security || "") !== "--"
                        readonly property bool isExpandingPw: wifiRoot.passwordSsid === modelData.ssid
                        Layout.fillWidth: true
                        spacing: ThemeState.sc(6)

                        Rectangle {
                            Layout.fillWidth: true
                            height: ThemeState.sc(46)
                            radius: ThemeState.sc(14)
                            color: isActive ? ThemeState.m3primaryContainer : ThemeState.tileBg

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: ThemeState.sc(12)
                                anchors.rightMargin: ThemeState.sc(10)
                                spacing: ThemeState.sc(10)

                                Md3Icon {
                                    name: modelData.signal >= 75 ? "signal_wifi_4_bar"
                                        : (modelData.signal >= 50 ? "network_wifi_3_bar"
                                        : (modelData.signal >= 25 ? "network_wifi_2_bar" : "network_wifi_1_bar"))
                                    size: ThemeState.sc(18)
                                    color: isActive ? ThemeState.m3onPrimaryContainer : ThemeState.m3primary
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0
                                    Text {
                                        text: modelData.ssid
                                        font.family: ThemeState.uiFont
                                        font.pixelSize: ThemeState.sf(13)
                                        font.weight: isActive ? Font.Bold : Font.Medium
                                        color: isActive ? ThemeState.m3onPrimaryContainer : ThemeState.m3onSurface
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                    Text {
                                        text: isActive ? "已连接 · 点击断开" : (isSecured ? (modelData.security + " · " + modelData.signal + "%") : ("开放网络 · " + modelData.signal + "%"))
                                        font.family: ThemeState.uiFont
                                        font.pixelSize: ThemeState.sf(10.5)
                                        color: isActive ? ThemeState.m3onPrimaryContainer : ThemeState.m3onSurfaceVariant
                                        opacity: isActive ? 0.82 : 1.0
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                }

                                Md3Icon {
                                    visible: isSecured && !isActive
                                    name: "lock"
                                    size: ThemeState.sc(14)
                                    color: ThemeState.m3onSurfaceVariant
                                }

                                Md3Icon {
                                    visible: isActive
                                    name: "check_circle"
                                    size: ThemeState.sc(18)
                                    fill: 1.0
                                    color: ThemeState.m3onPrimaryContainer
                                }
                            }

                            Md3StateLayer {
                                radius: ThemeState.sc(14)
                                stateColor: isActive ? ThemeState.m3onPrimaryContainer : ThemeState.m3onSurface
                                onClicked: {
                                    if (isActive) {
                                        SystemServices.disconnectWifi(modelData.ssid);
                                        wifiRoot.passwordSsid = "";
                                    } else if (isSecured) {
                                        if (wifiRoot.passwordSsid === modelData.ssid) {
                                            wifiRoot.passwordSsid = "";
                                        } else {
                                            wifiRoot.passwordSsid = modelData.ssid;
                                            wifiRoot.passwordDraft = "";
                                            wifiRoot.showPassword = false;
                                        }
                                    } else {
                                        SystemServices.connectWifi(modelData.ssid);
                                    }
                                }
                            }
                        }

                        // Inline password entry right under the selected network (Eidos-inspired)
                        Rectangle {
                            id: pwRow
                            visible: isExpandingPw
                            Layout.fillWidth: true
                            height: ThemeState.sc(42)
                            radius: ThemeState.sc(12)
                            color: ThemeState.wellBg
                            border.width: 1
                            border.color: ThemeState.m3primary
                            onVisibleChanged: {
                                if (visible) {
                                    pwInput.text = wifiRoot.passwordDraft;
                                    Qt.callLater(() => pwInput.forceActiveFocus());
                                }
                            }

                            function submitPassword() {
                                Qt.inputMethod.commit();
                                const s = modelData.ssid;
                                const pw = pwInput.text;
                                wifiRoot.passwordSsid = "";
                                wifiRoot.passwordDraft = "";
                                pwInput.text = "";
                                SystemServices.connectWifiWithPassword(s, pw);
                            }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: ThemeState.sc(10)
                                anchors.rightMargin: ThemeState.sc(6)
                                spacing: ThemeState.sc(6)

                                TextInput {
                                    id: pwInput
                                    Layout.fillWidth: true
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: ThemeState.sf(12.5)
                                    color: ThemeState.m3onSurface
                                    echoMode: wifiRoot.showPassword ? TextInput.Normal : TextInput.Password
                                    selectByMouse: true
                                    clip: true
                                    onTextChanged: {
                                        if (netDelegate.isExpandingPw)
                                            wifiRoot.passwordDraft = text;
                                    }
                                    onAccepted: pwRow.submitPassword()
                                    Component.onCompleted: {
                                        if (netDelegate.isExpandingPw) {
                                            text = wifiRoot.passwordDraft;
                                            Qt.callLater(() => pwInput.forceActiveFocus());
                                        }
                                    }

                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "输入密码（留空使用已保存）"
                                        font.family: ThemeState.uiFont
                                        font.pixelSize: ThemeState.sf(11.5)
                                        color: ThemeState.m3onSurfaceVariant
                                        visible: pwInput.text.length === 0
                                    }
                                }

                                Rectangle {
                                    width: ThemeState.sc(28)
                                    height: ThemeState.sc(28)
                                    radius: ThemeState.sc(14)
                                    color: "transparent"
                                    Md3Icon {
                                        anchors.centerIn: parent
                                        name: wifiRoot.showPassword ? "visibility_off" : "visibility"
                                        size: ThemeState.sc(16)
                                        color: ThemeState.m3onSurfaceVariant
                                    }
                                    Md3StateLayer {
                                        radius: ThemeState.sc(14)
                                        stateColor: ThemeState.m3onSurface
                                        onClicked: wifiRoot.showPassword = !wifiRoot.showPassword
                                    }
                                }

                                Rectangle {
                                    height: ThemeState.sc(28)
                                    implicitWidth: connectLabel.implicitWidth + ThemeState.sc(16)
                                    radius: ThemeState.sc(14)
                                    color: ThemeState.m3primary
                                    Text {
                                        id: connectLabel
                                        anchors.centerIn: parent
                                        text: "连接"
                                        font.family: ThemeState.uiFont
                                        font.pixelSize: ThemeState.sf(11.5)
                                        font.weight: Font.Bold
                                        color: ThemeState.m3onPrimary
                                    }
                                    Md3StateLayer {
                                        radius: ThemeState.sc(14)
                                        stateColor: ThemeState.m3onPrimary
                                        onClicked: pwRow.submitPassword()
                                    }
                                }
                            }
                        }
                    }
                }

                Text {
                    visible: SystemServices.wifiList.length === 0
                    Layout.fillWidth: true
                    Layout.topMargin: ThemeState.sc(8)
                    Layout.bottomMargin: ThemeState.sc(8)
                    horizontalAlignment: Text.AlignHCenter
                    text: "暂无可用无线网络，点右上角刷新"
                    font.family: ThemeState.uiFont
                    font.pixelSize: ThemeState.sf(12)
                    color: ThemeState.m3onSurfaceVariant
                }
            }
        }
    }
}
