import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import ".."

// Hover the bar clock: local time in the regions that use Claude/OpenAI most
// for work, plus an estimate of when shared API capacity is busiest (slowest
// tokens/sec). Data comes from scripts/world-clocks.py.
PanelWindow {
    id: root
    visible: Globals.clockOpen
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }

    margins {
        top: Theme.popupTopInset
        left: Theme.popupLeftInset
    }

    WlrLayershell.namespace: "qs-clock"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // NOTE: must not be named "data" (shadows the window's content property).
    property var info: ({})

    readonly property string loadLabel: {
        if (root.info.in_peak)
            return "Peak · slow tok/s"
        const n = root.info.now_norm || 0
        if (n >= 0.8)
            return "Busy"
        return "Quiet · fast tok/s"
    }

    function applyPayload(raw: string): void {
        const t = raw.trim()
        if (!t.length)
            return
        try {
            root.info = JSON.parse(t)
        } catch (e) {
            root.info = { ok: false }
        }
    }

    Process {
        id: clockProc
        command: [Globals.scriptsDir + "/world-clocks.py"]
        stdout: StdioCollector {
            onStreamFinished: root.applyPayload(text)
        }
    }

    // Minute resolution is enough; refresh every 20 s while visible.
    Timer {
        interval: 20000
        running: root.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: clockProc.running = true
    }

    onVisibleChanged: visible ? card.playIn() : card.resetOut()

    MouseArea {
        anchors.fill: parent
        onClicked: Globals.clockOpen = false
    }

    component Label: Text {
        color: Theme.popupMuted
        font.family: Theme.fontFamily
        font.pixelSize: 11
    }

    component Value: Text {
        color: Theme.popupText
        font.family: Theme.fontFamily
        font.pixelSize: 11
        font.weight: Font.Medium
    }

    PopupCard {
        id: card
        anchors.fill: parent
        cardWidth: 340
        topMargin: Globals.clockPopupTopMargin
        rightMargin: Globals.clockPopupRightMargin
        animateIn: true
        onClosed: Globals.clockOpen = false
        onCardHover: inside => Globals.setClockHover(inside)

        // API load estimate (next 24 h, Stockholm hours)
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: loadCol.implicitHeight + 20
            radius: 14
            color: Theme.popupTile
            border.width: 1
            border.color: Theme.popupBorder

            ColumnLayout {
                id: loadCol
                anchors.fill: parent
                anchors.margins: 10
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    Label {
                        Layout.fillWidth: true
                        text: "Claude / OpenAI load"
                    }
                    Value {
                        text: root.info.ok ? root.loadLabel : "--"
                        color: root.info.in_peak ? Theme.alert : Theme.popupText
                    }
                }

                Row {
                    id: bars
                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    spacing: 2
                    readonly property var pts: root.info.curve || []
                    readonly property real barW: pts.length ? (width - spacing * (pts.length - 1)) / pts.length : 0

                    Repeater {
                        model: bars.pts

                        Item {
                            required property var modelData
                            required property int index
                            width: bars.barW
                            height: bars.height

                            Rectangle {
                                anchors.bottom: parent.bottom
                                width: parent.width
                                height: Math.max(2, parent.height * modelData.norm)
                                radius: 2
                                color: index === 0 ? Theme.popupAccent
                                     : modelData.peak ? Qt.rgba(1, 0.3, 0.3, 0.75)
                                     : Qt.rgba(1, 1, 1, 0.30 + 0.4 * modelData.norm)
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Repeater {
                        model: [0, 6, 12, 18, 23]
                        Label {
                            required property var modelData
                            Layout.fillWidth: modelData !== 23
                            horizontalAlignment: modelData === 23 ? Text.AlignRight : Text.AlignLeft
                            font.pixelSize: 9
                            text: {
                                const p = (root.info.curve || [])[modelData]
                                return p ? String(p.hour).padStart(2, "0") : ""
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Label { Layout.fillWidth: true; text: "Peak · slowest (weekdays)" }
                    Value { text: (root.info.slow_window || "--") + " local"; color: Theme.alert }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Label { Layout.fillWidth: true; text: "Fastest (weekdays)" }
                    Value { text: (root.info.fast_window || "--") + " local" }
                }
                Label {
                    visible: !!root.info.weekend
                    text: "Weekend: load runs well below weekday peaks"
                    font.pixelSize: 10
                }
            }
        }

        // Clocks
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: clockRows.implicitHeight + 20
            radius: 14
            color: Theme.popupTile
            border.width: 1
            border.color: Theme.popupBorder

            ColumnLayout {
                id: clockRows
                anchors.fill: parent
                anchors.margins: 10
                spacing: 7

                Repeater {
                    model: root.info.clocks || []

                    RowLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: 8
                        opacity: modelData.working ? 1 : 0.6

                        Rectangle {
                            implicitWidth: 6
                            implicitHeight: 6
                            radius: 3
                            color: modelData.working ? "#34c759" : Qt.rgba(1, 1, 1, 0.25)
                        }
                        Label {
                            Layout.fillWidth: true
                            text: modelData.label
                            color: Theme.popupText
                            elide: Text.ElideRight
                        }
                        Label {
                            text: modelData.rel + "h"
                            font.pixelSize: 10
                        }
                        Label {
                            visible: modelData.day !== 0
                            text: modelData.weekday
                            font.pixelSize: 10
                        }
                        Value {
                            Layout.preferredWidth: 38
                            horizontalAlignment: Text.AlignRight
                            text: modelData.time
                            font.features: { "tnum": 1 }
                        }
                    }
                }
            }
        }
    }
}
