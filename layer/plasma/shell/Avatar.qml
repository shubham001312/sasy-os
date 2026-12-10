// Your profile picture in a circle (Profile.picture), with your first letter if there is no picture.
import QtQuick
import QtQuick.Effects

Item {
    id: a
    property real size: 36
    implicitWidth: size; implicitHeight: size
    Rectangle {
        anchors.fill: parent; radius: width / 2; color: Theme.primary
        visible: pic.status !== Image.Ready
        Text { anchors.centerIn: parent; text: Profile.name.charAt(0).toUpperCase(); color: Theme.textOnPrimary
               font.family: Theme.font; font.pixelSize: Math.round(a.size * 0.45); font.weight: Font.DemiBold }
    }
    Image {
        id: pic
        anchors.fill: parent
        source: Profile.picture; cache: false; asynchronous: true; smooth: true; mipmap: true
        // read it large and let the mipmaps shrink it: at 2x the small start-menu picture looked rough (9 Dec)
        sourceSize: Qt.size(Math.max(256, a.size * 4), Math.max(256, a.size * 4))
        fillMode: Image.PreserveAspectCrop
        visible: false
    }
    // the picture and its round mask are drawn at 3x and shrunk, so the edge is smooth
    Rectangle { id: circle; anchors.fill: parent; radius: width / 2; visible: false; layer.enabled: true; layer.smooth: true
                layer.textureSize: Qt.size(Math.ceil(a.size * 3), Math.ceil(a.size * 3)) }
    MultiEffect { anchors.fill: parent; source: pic; maskEnabled: true; maskSource: circle; visible: pic.status === Image.Ready
                  maskThresholdMin: 0.5; maskSpreadAtMin: 1
                  layer.enabled: true; layer.smooth: true; layer.mipmap: true
                  layer.textureSize: Qt.size(Math.ceil(a.size * 3), Math.ceil(a.size * 3)) }
}
