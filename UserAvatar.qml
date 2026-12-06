import QtQuick
import QtQuick.Controls
import QtQuick.Effects

// A user's picture in a circle, or the first letter of the name when there
// is none. It tries each of `sources` in turn: `pmmac avatar IMAGE` sets
// ~/.face and /var/lib/AccountsService/icons/USER, the places display
// managers usually read.
Rectangle {
    id: avatar
    required property var theme
    property string userName
    property list<string> sources: []
    property int index: 0

    implicitWidth: 72
    implicitHeight: 72
    radius: width / 2
    color: "#b42b4946"
    border.color: theme.accent

    onSourcesChanged: index = 0

    Label {
        anchors.centerIn: parent
        visible: picture.status !== Image.Ready
        text: (avatar.userName || "?").slice(0, 1).toUpperCase()
        color: avatar.theme.text
        font.family: avatar.theme.font
        font.pixelSize: Math.round(avatar.height * 0.45)
        font.weight: Font.DemiBold
    }

    Image {
        id: picture
        anchors.fill: parent
        anchors.margins: 1
        source: avatar.index < avatar.sources.length
            ? "file://" + avatar.sources[avatar.index].split("/").map(encodeURIComponent).join("/") : ""
        sourceSize.width: 256
        sourceSize.height: 256
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        visible: false
        onStatusChanged: {
            if (status === Image.Error && avatar.index < avatar.sources.length)
                avatar.index++
        }
    }

    MultiEffect {
        anchors.fill: picture
        source: picture
        visible: picture.status === Image.Ready
        maskEnabled: true
        maskSource: mask
    }

    Item {
        id: mask
        anchors.fill: picture
        layer.enabled: true
        visible: false
        Rectangle { anchors.fill: parent; radius: width / 2 }
    }
}
