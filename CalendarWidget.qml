// Month calendar for Notification Center, like the macOS Calendar widget:
// today's date in large type, the month with today marked, and buttons
// to move between months. Week days and their order follow the locale.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Rectangle {
    id: widget

    required property var theme
    property date today: new Date()
    property int month: today.getMonth()
    property int year: today.getFullYear()
    readonly property bool showingToday: month === today.getMonth() && year === today.getFullYear()
    readonly property var locale: Texts.dateLocale

    implicitHeight: layout.implicitHeight + 24
    radius: 18
    color: theme.raised
    border.color: "#12ffffff"

    function shift(months: int): void {
        const date = new Date(year, month + months, 1)
        month = date.getMonth()
        year = date.getFullYear()
    }

    function capitalize(text: string): string {
        return text.charAt(0).toLocaleUpperCase() + text.slice(1)
    }

    // Keep "today" right if the panel stays open past midnight.
    Timer {
        interval: 60000
        running: true
        repeat: true
        onTriggered: {
            const now = new Date()
            if (now.toDateString() !== widget.today.toDateString()) {
                const followed = widget.showingToday
                widget.today = now
                if (followed) {
                    widget.month = now.getMonth()
                    widget.year = now.getFullYear()
                }
            }
        }
    }

    ColumnLayout {
        id: layout
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 12
        spacing: 6

        // Today, large, as the widget's title; another month shows just its
        // name, so the weekday never belongs to a different month.
        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Label {
                visible: widget.showingToday
                text: widget.today.getDate()
                color: widget.theme.accent
                font.family: widget.theme.font
                font.pixelSize: 30
                font.weight: Font.DemiBold
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Label {
                    Layout.fillWidth: true
                    visible: widget.showingToday
                    text: widget.capitalize(widget.locale.dayName(widget.today.getDay(), Locale.LongFormat))
                    color: widget.theme.text
                    font.family: widget.theme.font
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Label {
                    Layout.fillWidth: true
                    text: widget.capitalize(widget.locale.standaloneMonthName(widget.month, Locale.LongFormat))
                        + " " + widget.year
                    color: widget.showingToday ? widget.theme.muted : widget.theme.text
                    font.family: widget.theme.font
                    font.pixelSize: widget.showingToday ? 12 : 15
                    font.weight: widget.showingToday ? Font.Normal : Font.DemiBold
                    elide: Text.ElideRight
                }
            }

            NavButton {
                visible: !widget.showingToday
                text: Texts.tr("Today")
                tip: Texts.tr("Today")
                onClicked: {
                    widget.month = widget.today.getMonth()
                    widget.year = widget.today.getFullYear()
                }
            }
            NavButton { text: "‹"; tip: Texts.tr("Previous Month"); onClicked: widget.shift(-1) }
            NavButton { text: "›"; tip: Texts.tr("Next Month"); onClicked: widget.shift(1) }
        }

        DayOfWeekRow {
            Layout.fillWidth: true
            locale: widget.locale
            delegate: Label {
                required property string shortName
                text: shortName.charAt(0).toLocaleUpperCase() + shortName.slice(1, 3)
                horizontalAlignment: Text.AlignHCenter
                color: widget.theme.muted
                font.family: widget.theme.font
                font.pixelSize: 10
                font.weight: Font.DemiBold
            }
        }

        MonthGrid {
            id: grid
            Layout.fillWidth: true
            month: widget.month
            year: widget.year
            locale: widget.locale
            spacing: 0

            // Scroll to change the month.
            WheelHandler {
                onWheel: event => widget.shift(event.angleDelta.y > 0 ? -1 : 1)
            }

            delegate: Item {
                id: cell
                required property int day
                required property int month
                required property bool today
                implicitWidth: 30
                implicitHeight: 26
                Accessible.role: Accessible.StaticText
                Accessible.name: day + (today ? ", " + Texts.tr("Today") : "")

                Rectangle {
                    anchors.centerIn: parent
                    width: 24
                    height: 24
                    radius: 12
                    color: widget.theme.accent
                    visible: cell.today
                }
                Label {
                    anchors.centerIn: parent
                    text: cell.day
                    color: cell.today ? "#101825" : widget.theme.text
                    opacity: cell.month === grid.month ? 1 : 0.3
                    font.family: widget.theme.font
                    font.pixelSize: 12
                    font.weight: cell.today ? Font.DemiBold : Font.Normal
                }
            }
        }
    }

    component NavButton: Button {
        id: button
        property string tip
        horizontalPadding: text.length > 1 ? 10 : 0
        implicitWidth: text.length > 1 ? implicitContentWidth + 20 : 26
        implicitHeight: 26
        Accessible.name: tip
        ToolTip.visible: hovered && text.length === 1
        ToolTip.delay: 600
        ToolTip.text: tip
        contentItem: Label {
            text: button.text
            color: widget.theme.text
            font.family: widget.theme.font
            font.pixelSize: button.text.length > 1 ? 11 : 17
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: height / 2
            color: button.hovered || button.down ? "#26ffffff" : "transparent"
        }
    }
}
