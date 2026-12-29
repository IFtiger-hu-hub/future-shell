import QtQuick
import "../../tray/theme"
import "../../tray/components"
import "../../dock" as DockMod
import "../../shared"

// M3 Expressive Multi-View Weather Workstation Card (2x3)
// Supports switching right on the desktop between: 7日预报 | 逐时预报 | 气象详情 + manual refresh.
Rectangle {
    id: root
    property int widgetCols: 2
    property int widgetRows: 3
    property bool previewMode: false
    property string viewTab: "daily"     // "daily" | "hourly" | "metrics"

    radius: 28
    color: ThemeState.isLight ? ThemeState.m3surfaceLowest : ThemeState.m3surfaceHigh

    readonly property var meta: DockMod.WidgetService.currentMeta
    readonly property var forecastDays: {
        const list = DockMod.WidgetService.dailyList || [];
        if (list.length > 0)
            return list.slice(0, 4);
        return [
            { day: "今天", code: 1, min: 16, max: 24, pop: 10 },
            { day: "明天", code: 0, min: 15, max: 25, pop: 0 },
            { day: "后天", code: 61, min: 14, max: 21, pop: 75 },
            { day: "周日", code: 2, min: 15, max: 23, pop: 20 }
        ];
    }
    readonly property var hourlyItems: {
        const list = DockMod.WidgetService.hourlyList || [];
        if (list.length > 0)
            return list.slice(0, 6);
        return [
            { time: "现在", temp: 22, code: 1, is_day: 1 },
            { time: "14:00", temp: 23, code: 0, is_day: 1 },
            { time: "16:00", temp: 24, code: 0, is_day: 1 },
            { time: "18:00", temp: 21, code: 2, is_day: 0 },
            { time: "20:00", temp: 19, code: 2, is_day: 0 },
            { time: "22:00", temp: 18, code: 1, is_day: 0 }
        ];
    }

    Column {
        anchors.fill: parent
        anchors.margins: 13
        spacing: 7

        // 1. Top Hero: City + Refresh + Big Temp + Weather Scallop Badge
        Item {
            width: parent.width
            height: 70

            Column {
                anchors.left: parent.left
                anchors.top: parent.top
                spacing: 0

                Row {
                    spacing: 4

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: DockMod.WidgetService.weatherReady ? DockMod.WidgetService.cityName : "本地天气"
                        font.family: ThemeState.uiFont
                        font.pixelSize: 11
                        font.weight: Font.Bold
                        color: ThemeState.m3primary
                    }

                    Item {
                        width: 16
                        height: 16
                        anchors.verticalCenter: parent.verticalCenter

                        Md3Icon {
                            id: refIcon
                            anchors.centerIn: parent
                            name: "refresh"
                            size: 13
                            color: ThemeState.m3onSurfaceVariant

                            RotationAnimator {
                                target: refIcon
                                from: 0
                                to: 360
                                duration: 900
                                loops: Animation.Infinite
                                running: DockMod.WidgetService.weatherLoading && !root.previewMode
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            enabled: !root.previewMode
                            cursorShape: Qt.PointingHandCursor
                            onClicked: DockMod.WidgetService.refreshWeather(true)
                        }
                    }
                }

                Text {
                    text: DockMod.WidgetService.weatherReady ? (Math.round(DockMod.WidgetService.currentTemp) + "°") : "22°"
                    font.family: ThemeState.uiFont
                    font.features: ({ "tnum": 1 })
                    font.pixelSize: 36
                    font.weight: Font.Bold
                    lineHeight: 0.94
                    color: ThemeState.m3onSurface
                }

                Text {
                    text: DockMod.WidgetService.weatherReady
                        ? (root.meta.label + " · " + Math.round(DockMod.WidgetService.todayMin) + "°~" + Math.round(DockMod.WidgetService.todayMax) + "°")
                        : "多云 · 16°~24°"
                    font.family: ThemeState.uiFont
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: ThemeState.m3onSurfaceVariant
                }
            }

            Item {
                anchors.right: parent.right
                anchors.top: parent.top
                width: 48
                height: 48

                M3ExpressiveShape {
                    anchors.fill: parent
                    shapeKind: "scallop8"
                    lobeDepth: 0.08
                    fillColor: ThemeState.m3primaryContainer
                }

                Md3Icon {
                    anchors.centerIn: parent
                    name: root.meta.icon
                    size: 26
                    fill: 1.0
                    color: root.meta.tint
                }
            }
        }

        // 2. View Switcher Tabs: 多日 | 逐时 | 详情
        Row {
            width: parent.width
            height: 22
            spacing: 5

            Repeater {
                model: [
                    { key: "daily",   label: "多日" },
                    { key: "hourly",  label: "逐时" },
                    { key: "metrics", label: "指标" }
                ]
                Rectangle {
                    required property var modelData
                    readonly property bool sel: root.viewTab === modelData.key
                    width: (parent.width - 10) / 3
                    height: 22
                    radius: 11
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
                        onClicked: root.viewTab = modelData.key
                    }
                }
            }
        }

        // 3. Multi-View Content Stage
        Rectangle {
            width: parent.width
            height: Math.max(96, root.height - 132)
            radius: 18
            color: ThemeState.m3surfaceContainer

            // View A: 4-Day Forecast
            Column {
                visible: root.viewTab === "daily"
                anchors.fill: parent
                anchors.margins: 10
                spacing: 5

                Repeater {
                    model: root.forecastDays
                    Item {
                        required property var modelData
                        width: parent.width
                        height: Math.max(20, (parent.height - 15) / 4)

                        readonly property var dMeta: DockMod.WidgetService.weatherMeta(modelData.code, true)
                        readonly property int popVal: Number(modelData.pop) || 0

                        Text {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: String(modelData.day || modelData.weekday || "今日")
                            font.family: ThemeState.uiFont
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            color: ThemeState.m3onSurface
                        }

                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Md3Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                name: dMeta.icon
                                size: 15
                                fill: 1.0
                                color: dMeta.tint
                            }
                            Text {
                                visible: popVal >= 20
                                anchors.verticalCenter: parent.verticalCenter
                                text: popVal + "%"
                                font.family: ThemeState.uiFont
                                font.pixelSize: 9
                                font.weight: Font.Bold
                                color: ThemeState.m3primary
                            }
                        }

                        Text {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: Math.round(Number(modelData.min) || 0) + "° / " + Math.round(Number(modelData.max) || 0) + "°"
                            font.family: ThemeState.uiFont
                            font.features: ({ "tnum": 1 })
                            font.pixelSize: 11
                            font.weight: Font.Bold
                            color: ThemeState.m3onSurface
                        }
                    }
                }
            }

            // View B: Hourly Forecast (2x3 compact grid)
            Grid {
                visible: root.viewTab === "hourly"
                anchors.fill: parent
                anchors.margins: 8
                columns: 3
                columnSpacing: 4
                rowSpacing: 4

                Repeater {
                    model: root.hourlyItems
                    Rectangle {
                        required property var modelData
                        readonly property var hMeta: DockMod.WidgetService.weatherMeta(modelData.code, modelData.is_day !== 0)
                        width: (parent.width - 8) / 3
                        height: (parent.height - 4) / 2
                        radius: 12
                        color: ThemeState.isLight ? ThemeState.m3surfaceLowest : ThemeState.m3surfaceHigh

                        Column {
                            anchors.centerIn: parent
                            spacing: 1

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: String(modelData.time || "")
                                font.family: ThemeState.uiFont
                                font.pixelSize: 9
                                font.weight: Font.Medium
                                color: ThemeState.m3onSurfaceVariant
                            }
                            Md3Icon {
                                anchors.horizontalCenter: parent.horizontalCenter
                                name: hMeta.icon
                                size: 15
                                fill: 1.0
                                color: hMeta.tint
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: Math.round(Number(modelData.temp) || 0) + "°"
                                font.family: ThemeState.uiFont
                                font.features: ({ "tnum": 1 })
                                font.pixelSize: 11
                                font.weight: Font.Bold
                                color: ThemeState.m3onSurface
                            }
                        }
                    }
                }
            }

            // View C: Detailed Metrics (Apparent Temp, Humidity, Wind, Range)
            Grid {
                visible: root.viewTab === "metrics"
                anchors.fill: parent
                anchors.margins: 8
                columns: 2
                columnSpacing: 6
                rowSpacing: 6

                Repeater {
                    model: [
                        { label: "体感温度", val: (DockMod.WidgetService.weatherReady ? Math.round(DockMod.WidgetService.apparentTemp) : 21) + "°C", icon: "thermostat" },
                        { label: "相对湿度", val: (DockMod.WidgetService.weatherReady ? DockMod.WidgetService.humidity : 56) + "%", icon: "water_drop" },
                        { label: "实时风速", val: (DockMod.WidgetService.weatherReady ? DockMod.WidgetService.windSpeed : 3.2) + " km/h", icon: "air" },
                        { label: "更新时间", val: (DockMod.WidgetService.updatedAtText || "刚刚"), icon: "schedule" }
                    ]
                    Rectangle {
                        required property var modelData
                        width: (parent.width - 6) / 2
                        height: (parent.height - 6) / 2
                        radius: 12
                        color: ThemeState.isLight ? ThemeState.m3surfaceLowest : ThemeState.m3surfaceHigh

                        Column {
                            anchors.centerIn: parent
                            spacing: 2

                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                spacing: 3
                                Md3Icon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: modelData.icon
                                    size: 12
                                    color: ThemeState.m3primary
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.label
                                    font.family: ThemeState.uiFont
                                    font.pixelSize: 9
                                    color: ThemeState.m3onSurfaceVariant
                                }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: modelData.val
                                font.family: ThemeState.uiFont
                                font.features: ({ "tnum": 1 })
                                font.pixelSize: 12
                                font.weight: Font.Bold
                                color: ThemeState.m3onSurface
                            }
                        }
                    }
                }
            }
        }
    }
}
