import QtQuick
import "../shared"

PopoverPlate {
    id: root

    property var dockView: null
    property bool opened: false

    width: 372
    height: 376
    radius: 22

    onOpenedChanged: {
        if (opened && TranslateService.hasPendingSelection && TranslateService.selectionText !== "") {
            srcEdit.text = TranslateService.selectionText;
        }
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
                        text: "translate"
                        font.family: Theme.symbolFont
                        font.pixelSize: 16
                        color: Theme.accent
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "划词翻译"
                        color: Theme.text
                        font.family: Theme.uiFont
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        font.hintingPreference: Font.PreferNoHinting
                        renderType: Text.QtRendering
                    }
                }
            }

            // Language segmented pill
            Rectangle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                height: 32
                width: 132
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
                            { id: "auto", label: "自动" },
                            { id: "zh", label: "译中" },
                            { id: "en", label: "译英" }
                        ]
                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool active: TranslateService.targetLang === modelData.id
                            width: (parent.width - 4) / 3
                            height: parent.height
                            radius: 7
                            color: active ? Theme.accent : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: modelData.label
                                color: active ? "#FFFFFF" : Theme.textMuted
                                font.family: Theme.uiFont
                                font.pixelSize: 11
                                font.weight: active ? Font.DemiBold : Font.Medium
                                font.hintingPreference: Font.PreferNoHinting
                                renderType: Text.QtRendering
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    TranslateService.setTargetLang(modelData.id);
                                    if (srcEdit.text.trim() !== "")
                                        TranslateService.translateText(srcEdit.text);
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

            // 2. Source Text Card
            Rectangle {
                width: parent.width
                height: 110
                radius: 14
                color: Theme.cardBg
                border.width: 1
                border.color: srcEdit.activeFocus ? Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.45) : Theme.cardBorder

                Flickable {
                    anchors.fill: parent
                    anchors.margins: 12
                    contentHeight: srcEdit.implicitHeight
                    clip: true

                    TextEdit {
                        id: srcEdit
                        width: parent.width
                        color: Theme.text
                        wrapMode: TextEdit.Wrap
                        font.family: Theme.uiFont
                        font.pixelSize: 12
                        font.hintingPreference: Font.PreferNoHinting
                        renderType: Text.QtRendering
                    }

                    Text {
                        text: "在任意应用选中文字自动取词，或在此输入/粘贴文本…"
                        color: Theme.textMuted
                        wrapMode: Text.Wrap
                        width: parent.width
                        font.family: Theme.uiFont
                        font.pixelSize: 11
                        visible: srcEdit.text === "" && !srcEdit.activeFocus
                    }
                }
            }

            // 3. Action Strip
            Item {
                width: parent.width
                height: 30

                Text {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: TranslateService.loading
                        ? "正在翻译…"
                        : (TranslateService.sourceName !== "" ? ("引擎 · " + TranslateService.sourceName) : "点击「翻译」才发送请求")
                    color: Theme.textMuted
                    font.family: Theme.uiFont
                    font.pixelSize: 11
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6

                    Rectangle {
                        visible: TranslateService.selectionText !== ""
                        height: 28
                        width: fillRow.implicitWidth + 14
                        radius: 9
                        color: fillHover.hovered ? Theme.pillHover : Theme.pillBg
                        border.width: 1
                        border.color: Theme.pillBorder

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
                                font.hintingPreference: Font.PreferNoHinting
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
                        height: 28
                        width: 64
                        radius: 9
                        color: Theme.accent

                        Text {
                            anchors.centerIn: parent
                            text: "翻译"
                            color: "#FFFFFF"
                            font.family: Theme.uiFont
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            font.hintingPreference: Font.PreferNoHinting
                            renderType: Text.QtRendering
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: TranslateService.translateText(srcEdit.text)
                        }
                    }
                }
            }

            // 4. Translation Result Card
            Rectangle {
                width: parent.width
                height: Math.max(96, parent.height - 160)
                radius: 14
                color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, Theme.glassLight ? 0.08 : 0.14)
                border.width: 1
                border.color: Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, Theme.glassLight ? 0.18 : 0.28)

                Flickable {
                    anchors.fill: parent
                    anchors.margins: 12
                    anchors.rightMargin: 44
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
                        font.pixelSize: 13
                        font.hintingPreference: Font.PreferNoHinting
                        renderType: Text.QtRendering
                    }
                }

                Rectangle {
                    visible: TranslateService.translatedText !== ""
                    width: 28
                    height: 28
                    radius: 8
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.top: parent.top
                    anchors.topMargin: 8
                    color: copyHover.hovered ? Theme.pillHover : Theme.pillBg
                    border.width: 1
                    border.color: Theme.pillBorder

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
