import QtQuick
import "../../tray/theme"
import "../../tray/services"
import "../../tray/components"
import "../../dock" as DockMod

// M3 Expressive Categorized Clipboard Desktop Widget (3x2)
Rectangle {
    id: root
    property int widgetCols: 3
    property int widgetRows: 2
    property bool previewMode: false
    property string activeCategory: "all"

    radius: 28
    color: ThemeState.isLight ? ThemeState.m3surfaceLowest : ThemeState.m3surfaceHigh

    readonly property var catTabs: [
        { key: "all",        label: "全部" },
        { key: "pinned",     label: "收藏" },
        { key: "text",       label: "文本" },
        { key: "link",       label: "链接" },
        { key: "image",      label: "图片" },
        { key: "code_color", label: "代码" }
    ]

    function itemCat(it) {
        if (!it || typeof it !== "object")
            return "text";
        if (it.kind === "image" || it.category === "image")
            return "image";
        return String(it.category || "text");
    }

    readonly property var filteredClips: {
        const list = SystemServices.clipboardHistory || [];
        const cat = root.activeCategory;
        const out = [];
        for (let i = 0; i < list.length; i++) {
            const it = list[i];
            if (!it)
                continue;
            const c = root.itemCat(it);
            if (cat === "pinned" && !it.pinned)
                continue;
            if (cat === "code_color" && c !== "code" && c !== "color")
                continue;
            if (cat !== "all" && cat !== "pinned" && cat !== "code_color" && c !== cat)
                continue;
            out.push(it);
            if (out.length >= 3)
                break;
        }
        return out;
    }

    Column {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 6

        // Top Title + Open Full Panel Button
        Item {
            width: parent.width
            height: 22

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5

                Md3Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "content_paste"
                    size: 16
                    fill: 1.0
                    color: ThemeState.m3primary
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "智能剪贴板"
                    font.family: ThemeState.uiFont
                    font.pixelSize: 13
                    font.weight: Font.Bold
                    color: ThemeState.m3onSurface
                }
            }

            Rectangle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: openTxt.implicitWidth + 14
                height: 20
                radius: 10
                color: ThemeState.m3secondaryContainer

                Text {
                    id: openTxt
                    anchors.centerIn: parent
                    text: "搜索 / 全部"
                    font.family: ThemeState.uiFont
                    font.pixelSize: 10
                    font.weight: Font.Bold
                    color: ThemeState.m3onSecondaryContainer
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: !root.previewMode
                    cursorShape: Qt.PointingHandCursor
                    onClicked: ThemeState.openBarPopup("clipboard", ThemeState.effectivePrimary)
                }
            }
        }

        // Category Filter Pills
        Row {
            width: parent.width
            height: 22
            spacing: 4

            Repeater {
                model: root.catTabs
                Rectangle {
                    required property var modelData
                    readonly property bool sel: root.activeCategory === modelData.key
                    height: 20
                    width: Math.floor((parent.width - 20) / 6)
                    radius: 10
                    color: sel ? ThemeState.m3primary : ThemeState.m3surfaceContainer

                    Text {
                        anchors.centerIn: parent
                        text: modelData.label
                        font.family: ThemeState.uiFont
                        font.pixelSize: 10
                        font.weight: sel ? Font.Bold : Font.Medium
                        color: sel ? ThemeState.m3onPrimary : ThemeState.m3onSurfaceVariant
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: !root.previewMode
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.activeCategory = modelData.key
                    }
                }
            }
        }

        // Empty state
        Rectangle {
            visible: root.filteredClips.length === 0
            width: parent.width
            height: Math.max(60, root.height - 84)
            radius: 16
            color: ThemeState.m3surfaceContainer

            Text {
                anchors.centerIn: parent
                text: root.activeCategory === "pinned" ? "暂无收藏项（点右侧图钉可收藏）" : "该分类下暂无剪贴板记录"
                font.family: ThemeState.uiFont
                font.pixelSize: 11
                color: ThemeState.m3onSurfaceVariant
            }
        }

        // Items List (up to 3 items with category badge, swatch/thumb, link open & pin)
        Column {
            visible: root.filteredClips.length > 0
            width: parent.width
            spacing: 5

            Repeater {
                model: root.filteredClips
                Rectangle {
                    id: rowCard
                    required property var modelData
                    readonly property string cat: root.itemCat(modelData)
                    readonly property bool isPinned: !!(modelData && modelData.pinned)
                    width: parent.width
                    height: 35
                    radius: 12
                    color: ThemeState.m3surfaceContainer

                    // Main click to copy
                    MouseArea {
                        anchors.fill: parent
                        enabled: !root.previewMode && !!(rowCard.modelData && rowCard.modelData.id)
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            SystemServices.activateClipboardItem(rowCard.modelData);
                            DockMod.Config.toast("已写回剪贴板");
                        }
                    }

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 7

                        // Category / Color Swatch / Image Thumbnail indicator
                        Item {
                            width: 22
                            height: 22
                            anchors.verticalCenter: parent.verticalCenter

                            Rectangle {
                                visible: rowCard.cat === "color"
                                anchors.fill: parent
                                radius: 7
                                color: (rowCard.cat === "color" && rowCard.modelData.colorHex) ? rowCard.modelData.colorHex : ThemeState.m3primary
                                border.width: 1
                                border.color: ThemeState.m3outlineVariant
                            }

                            Rectangle {
                                visible: rowCard.cat === "image"
                                anchors.fill: parent
                                radius: 6
                                color: ThemeState.m3primaryContainer
                                clip: true

                                Image {
                                    anchors.fill: parent
                                    source: (rowCard.cat === "image" && rowCard.modelData.path) ? ("file://" + rowCard.modelData.path) : ""
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: false
                                    mipmap: false
                                    smooth: true
                                    sourceSize: Qt.size(48, 48)
                                }
                            }

                            Rectangle {
                                visible: rowCard.cat !== "color" && rowCard.cat !== "image"
                                anchors.fill: parent
                                radius: 7
                                color: rowCard.cat === "link"
                                    ? ThemeState.m3tertiaryContainer
                                    : (rowCard.cat === "code" ? ThemeState.m3secondaryContainer : ThemeState.m3primaryContainer)

                                Md3Icon {
                                    anchors.centerIn: parent
                                    name: rowCard.cat === "link" ? "link" : (rowCard.cat === "code" ? "code" : "notes")
                                    size: 13
                                    color: rowCard.cat === "link"
                                        ? ThemeState.m3onTertiaryContainer
                                        : (rowCard.cat === "code" ? ThemeState.m3onSecondaryContainer : ThemeState.m3onPrimaryContainer)
                                }
                            }
                        }

                        // Preview text
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.max(40, parent.width - (rowCard.cat === "link" ? 80 : 56))
                            elide: rowCard.cat === "link" ? Text.ElideMiddle : Text.ElideRight
                            maximumLineCount: 1
                            text: {
                                if (rowCard.cat === "image")
                                    return "[图片] " + String(rowCard.modelData.preview || "截图");
                                const s = String(rowCard.modelData.preview || rowCard.modelData.text || "").replace(/\s+/g, " ").trim();
                                return s !== "" ? s : "[空内容]";
                            }
                            font.family: (rowCard.cat === "code" || rowCard.cat === "color") ? "JetBrainsMonoNL NFM, monospace" : ThemeState.uiFont
                            font.pixelSize: 11
                            font.weight: Font.Medium
                            color: ThemeState.m3onSurface
                        }

                        // Open Link quick button
                        Rectangle {
                            visible: rowCard.cat === "link" && !!(rowCard.modelData && rowCard.modelData.url)
                            width: 20
                            height: 20
                            radius: 6
                            anchors.verticalCenter: parent.verticalCenter
                            color: ThemeState.m3primaryContainer

                            Md3Icon {
                                anchors.centerIn: parent
                                name: "open_in_new"
                                size: 12
                                color: ThemeState.m3onPrimaryContainer
                            }
                            MouseArea {
                                anchors.fill: parent
                                enabled: !root.previewMode
                                cursorShape: Qt.PointingHandCursor
                                onClicked: SystemServices.openClipboardUrl(rowCard.modelData.url)
                            }
                        }

                        // Pin / Favorite quick button
                        Rectangle {
                            width: 20
                            height: 20
                            radius: 6
                            anchors.verticalCenter: parent.verticalCenter
                            color: rowCard.isPinned ? ThemeState.m3primary : "transparent"

                            Md3Icon {
                                anchors.centerIn: parent
                                name: "keep"
                                size: 12
                                fill: rowCard.isPinned ? 1.0 : 0.0
                                color: rowCard.isPinned ? ThemeState.m3onPrimary : ThemeState.m3onSurfaceVariant
                            }
                            MouseArea {
                                anchors.fill: parent
                                enabled: !root.previewMode && !!(rowCard.modelData && rowCard.modelData.id)
                                cursorShape: Qt.PointingHandCursor
                                onClicked: SystemServices.togglePinClipboardItem(rowCard.modelData.id)
                            }
                        }
                    }
                }
            }
        }
    }
}
