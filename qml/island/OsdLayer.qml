import QtQuick
import QtQuick.Layouts
import IslandBackend

Item {
    id: root

    readonly property var userConfig: UserConfig

    property string iconText: ""
    property real progress: -1
    property string customText: ""
    property var configSource: null
    readonly property var activeConfig: configSource || userConfig
    property string iconFontFamily: activeConfig.iconFontFamily
    property string textFontFamily: activeConfig.textFontFamily
    property string heroFontFamily: activeConfig.heroFontFamily
    property string slideDirection: "none"
    property real transitionProgress: 0
    readonly property bool showProgress: progress >= 0
    readonly property bool showText: progress < 0 && customText !== ""
    property bool showCondition: false
    property real hiddenLeftPadding: 16
    property real hiddenRightPadding: 16
    readonly property real clampedProgress: slideDirection === "right"
        ? Math.max(0, Math.min(1, transitionProgress))
        : (slideDirection === "left"
            ? Math.max(0, Math.min(1, -transitionProgress))
            : 0)
    readonly property real revealProgress: slideDirection === "none" ? 1 : (1 - clampedProgress)
    readonly property real contentX: slideDirection === "right"
        ? (width + hiddenRightPadding) * clampedProgress
        : (slideDirection === "left"
            ? -(width + hiddenLeftPadding) * clampedProgress
            : 0)

    anchors.fill: parent
    clip: true
    opacity: showCondition ? revealProgress : 0

    Behavior on opacity {
        enabled: slideDirection === "none"

        NumberAnimation {
            duration: showCondition ? 90 : 120
            easing.type: Easing.OutCubic
        }
    }

    Item {
        x: contentX
        width: parent.width
        height: parent.height
        visible: showProgress

        // Left: Crisp white MacBook Pro OLED OSD icon
        Text {
            id: osdIcon

            anchors.left: parent.left
            anchors.leftMargin: 20
            anchors.verticalCenter: parent.verticalCenter
            text: iconText
            color: "#ffffff"
            font.pixelSize: 18
            font.family: iconFontFamily
        }

        // Right: 10-segment MacBook Pro OLED progress bar (10% per segment)
        RowLayout {
            id: segmentsTrack

            readonly property int segmentCount: 10
            readonly property real clampedVal: Math.max(0, Math.min(1, root.progress))
            readonly property real exactFilled: clampedVal * segmentCount

            anchors.left: osdIcon.right
            anchors.leftMargin: 16
            anchors.right: parent.right
            anchors.rightMargin: 20
            anchors.verticalCenter: parent.verticalCenter
            height: 7
            spacing: 4

            Repeater {
                model: segmentsTrack.segmentCount

                delegate: Rectangle {
                    required property int index

                    readonly property real fillFraction: Math.max(0, Math.min(1, segmentsTrack.exactFilled - index))

                    Layout.fillWidth: true
                    Layout.preferredHeight: 7
                    radius: 2
                    color: Qt.rgba(1, 1, 1, 0.20)

                    Rectangle {
                        anchors.fill: parent
                        radius: parent.radius
                        color: "#ffffff"
                        opacity: parent.fillFraction
                    }
                }
            }
        }
    }

    Item {
        x: contentX
        width: parent.width
        height: parent.height
        visible: showText

        Row {
            anchors.centerIn: parent
            spacing: 14

            Text {
                text: iconText
                color: "white"
                font.pixelSize: userConfig.iconFontSize
                font.family: iconFontFamily
                anchors.verticalCenter: parent.verticalCenter
            }

            Text {
                text: customText
                color: "white"
                font.pixelSize: userConfig.bodyFontSize
                font.family: textFontFamily
                font.weight: Font.DemiBold
                font.letterSpacing: -0.15
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }
}
