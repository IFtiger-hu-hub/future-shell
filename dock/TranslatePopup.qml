import QtQuick
import "../shared"

PopoverPlate {
    id: root

    property var dockView: null
    property bool opened: false

    readonly property int baseWidth: 376
    readonly property int baseHeight: 392
    readonly property int minPopupWidth: 320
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

    function _syncSourceText() {
        const candidate = (TranslateService.hasPendingSelection && TranslateService.selectionText !== "")
            ? TranslateService.selectionText
            : TranslateService.inputText;
        if (candidate && candidate !== "" && srcEdit.text !== candidate)
            srcEdit.text = candidate;
    }

    onOpenedChanged: {
        if (opened)
            _syncSourceText();
    }

    Component.onCompleted: {
        if (opened)
            _syncSourceText();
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

        // 1. Editorial Top Header
        Item {
            id: headerBar
            width: parent.width
            height: 30

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: "划词翻译"
                color: Theme.text
                font.family: Theme.uiFont
                font.pixelSize: 15
                font.weight: Font.Bold
                renderType: Text.QtRendering
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                WidgetInkTabs {
                    anchors.verticalCenter: parent.verticalCenter
                    tabHeight: 26
                    horizontalPadding: 10
                    pixelSize: 11
                    tabs: [
                        { id: "auto", title: "自动" },
                        { id: "zh", title: "译中" },
                        { id: "en", title: "译英" }
                    ]
                    currentIndex: TranslateService.targetLang === "zh" ? 1 : (TranslateService.targetLang === "en" ? 2 : 0)
                    onSelected: (idx, item) => {
                        TranslateService.setTargetLang(item.id);
                        if (srcEdit.text.trim() !== "")
                            TranslateService.translateText(srcEdit.text);
                    }
                }

                WidgetPinButton {
                    anchors.verticalCenter: parent.verticalCenter
                    dockView: root.dockView
                    buttonSize: 28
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

            // 2. Source Text Area (clean recessed surface, zero heavy wireframe border)
            Rectangle {
                id: srcBox
                width: parent.width
                height: Math.max(84, Math.round((parent.height - 68) * 0.40))
                radius: 16
                color: Theme.wellInCard
                border.width: srcEdit.activeFocus ? 1.5 : 0
                border.color: root.inkBg

                Flickable {
                    anchors.fill: parent
                    anchors.margins: 14
                    contentHeight: srcEdit.implicitHeight
                    clip: true

                    TextEdit {
                        id: srcEdit
                        width: parent.width
                        color: Theme.text
                        wrapMode: TextEdit.Wrap
                        font.family: Theme.uiFont
                        font.pixelSize: 13
                        renderType: Text.QtRendering
                    }

                    Text {
                        text: "在任意应用选中文字自动取词，或在此输入/粘贴文本…"
                        color: Theme.textMuted
                        wrapMode: Text.Wrap
                        width: parent.width
                        font.family: Theme.uiFont
                        font.pixelSize: 12
                        visible: srcEdit.text === "" && !srcEdit.activeFocus
                    }
                }
            }

            // 3. Action Strip
            Item {
                width: parent.width
                height: 32

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: TranslateService.loading
                        ? "正在翻译…"
                        : (TranslateService.sourceName !== "" ? ("引擎 · " + TranslateService.sourceName) : "点击「翻译」发送请求")
                    color: Theme.textMuted
                    font.family: Theme.uiFont
                    font.pixelSize: 11
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Rectangle {
                        visible: TranslateService.selectionText !== ""
                        height: 30
                        width: fillRow.implicitWidth + 16
                        radius: 15
                        color: fillHover.hovered ? Theme.wellInCard : "transparent"
                        border.width: 1
                        border.color: root.ringOutline

                        Row {
                            id: fillRow
                            anchors.centerIn: parent
                            spacing: 4
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "content_paste_go"
                                font.family: Theme.symbolFont
                                font.pixelSize: 14
                                color: Theme.textMuted
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "填入选中"
                                color: Theme.text
                                font.family: Theme.uiFont
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                renderType: Text.QtRendering
                            }
                        }

                        HoverHandler { id: fillHover; cursorShape: Qt.PointingHandCursor }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                srcEdit.text = TranslateService.selectionText;
                                TranslateService.translateText(srcEdit.text);
                            }
                        }
                    }

                    Rectangle {
                        height: 30
                        width: 68
                        radius: 15
                        color: trBtnHover.hovered ? Qt.rgba(root.inkBg.r, root.inkBg.g, root.inkBg.b, 0.86) : root.inkBg

                        Text {
                            anchors.centerIn: parent
                            text: "翻译"
                            color: root.inkFg
                            font.family: Theme.uiFont
                            font.pixelSize: 12
                            font.weight: Font.Bold
                            renderType: Text.QtRendering
                        }

                        HoverHandler { id: trBtnHover; cursorShape: Qt.PointingHandCursor }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: TranslateService.translateText(srcEdit.text)
                        }
                    }
                }
            }

            Rectangle { width: parent.width; height: 1; color: root.hairlineCol }

            // 4. Clean Editorial Translation Result Area directly on canvas
            Item {
                width: parent.width
                height: Math.max(84, Math.round(parent.height - srcBox.height - 68))

                Flickable {
                    anchors.fill: parent
                    anchors.rightMargin: 38
                    contentHeight: resText.implicitHeight
                    clip: true

                    FadeText {
                        id: resText
                        width: parent.width
                        wrapMode: Text.Wrap
                        text: TranslateService.lastError !== ""
                            ? ("错误：" + TranslateService.lastError)
                            : (TranslateService.translatedText !== "" ? TranslateService.translatedText : "译文将显示在这里")
                        color: TranslateService.lastError !== ""
                            ? Theme.danger
                            : (TranslateService.translatedText !== "" ? Theme.text : Theme.textMuted)
                        font.family: Theme.uiFont
                        font.pixelSize: 14
                        font.weight: TranslateService.translatedText !== "" ? Font.Medium : Font.Normal
                        lineHeight: 1.35
                        renderType: Text.QtRendering
                    }
                }

                Rectangle {
                    visible: TranslateService.translatedText !== ""
                    width: 30
                    height: 30
                    radius: 15
                    anchors.right: parent.right
                    anchors.top: parent.top
                    color: copyHover.hovered ? Theme.wellInCard : "transparent"
                    border.width: 1
                    border.color: root.ringOutline

                    Text {
                        anchors.centerIn: parent
                        text: "content_copy"
                        font.family: Theme.symbolFont
                        font.pixelSize: 15
                        color: Theme.text
                    }

                    HoverHandler { id: copyHover; cursorShape: Qt.PointingHandCursor }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: TranslateService.copyResult()
                    }
                }
            }
        }
    }
}
