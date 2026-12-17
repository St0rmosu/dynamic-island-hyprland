import IslandBackend
import QtQuick

Item {
    id: root

    readonly property var userConfig: UserConfig
    property string lyricText: ""
    property var cavaLevels: []
    property string timeText: ""
    property color accentColor: StyleTokens.accent
    property var configSource: null
    readonly property var activeConfig: configSource || userConfig
    property string textFontFamily: activeConfig.textFontFamily
    property string timeFontFamily: activeConfig.timeFontFamily
    property bool showCondition: false
    property bool showSecondaryText: true
    property bool recordingActive: false
    property bool isInteractive: false
    property real transitionProgress: 0
    Behavior on transitionProgress {
        enabled: !root.isInteractive
        NumberAnimation {
            duration: 280
            easing.type: Easing.OutCubic
        }
    }
    property int textPixelSize: userConfig.bodyFontSize
    property int timePixelSize: textPixelSize + 3
    property real minimumWidth: 220
    property real maximumWidth: 1600
    property real horizontalPadding: 14
    property real visualSpacing: 14
    property real hiddenLeftPadding: 18
    property real hiddenRightPadding: 16
    property string activeLyricText: lyricText
    property string previousLyricText: ""
    property real lyricChangeProgress: 1
    property int recordingDotSpacing: 6
    property real marqueeOffset: 0
    readonly property real clampedProgress: Math.max(0, Math.min(1, transitionProgress))
    readonly property bool lyricMostlyVisible: clampedProgress > 0.92
    readonly property real textWidth: Math.max(0, width - horizontalPadding * 2)
    readonly property real contentGroupWidth: Math.ceil(lyricMetrics.advanceWidth) + visualSpacing + cavaBars.implicitWidth
    readonly property real groupMargin: Math.max(0, (textWidth - contentGroupWidth) / 2)
    readonly property real lyricViewportWidth: Math.max(0, textWidth - groupMargin * 2 - cavaBars.implicitWidth - visualSpacing)
    readonly property real lyricOverflow: Math.max(0, Math.ceil(lyricMetrics.advanceWidth) - lyricViewportWidth)
    readonly property real centeredX: horizontalPadding
    readonly property real lyricHiddenLeftX: -textWidth - hiddenLeftPadding
    readonly property real timeHiddenRightX: width + hiddenRightPadding
    readonly property real lyricEntryDistance: Math.max(0, centeredX - lyricHiddenLeftX)
    readonly property real timeExitDistance: Math.max(0, timeHiddenRightX - centeredX)
    readonly property real dragDistance: Math.max(lyricEntryDistance, timeExitDistance)
    readonly property real lyricX: centeredX - (1 - clampedProgress) * dragDistance
    readonly property real recordingGroupShift: (root.recordingActive && root.showSecondaryText && root.timeText !== "") ? (((timeRecordingIndicator ? timeRecordingIndicator.implicitWidth : 10) + recordingDotSpacing) / 2) : 0
    readonly property real timeX: centeredX + recordingGroupShift + clampedProgress * dragDistance
    readonly property real lyricBaselineY: lyricBaselineGuide.y + lyricBaselineGuide.baselineOffset
    readonly property real timeBaselineY: timeBaselineGuide.y + timeBaselineGuide.baselineOffset
    readonly property real visibleTimeWidth: Math.min(textWidth, Math.max(0, timeMetrics.advanceWidth))
    readonly property real centeredClockLeftX: timeX + (textWidth - visibleTimeWidth) / 2
    readonly property real timeRecordingDotX: Math.max(10, centeredClockLeftX - recordingDotSpacing - (timeRecordingIndicator ? timeRecordingIndicator.implicitWidth : 10))
    readonly property real lyricPadding: horizontalPadding * 2 + cavaBars.implicitWidth + visualSpacing
    readonly property real preferredWidth: Math.max(minimumWidth, Math.min(maximumWidth, Math.ceil(lyricMetrics.advanceWidth) + lyricPadding))

    onActiveLyricTextChanged: {
        marqueeOffset = 0;
        marqueeAnimation.restart();
    }

    onLyricTextChanged: {
        if (lyricText === activeLyricText)
            return ;

        if (activeLyricText === "" || !lyricMostlyVisible) {
            lyricChangeAnimation.stop();
            previousLyricText = "";
            activeLyricText = lyricText;
            lyricChangeProgress = 1;
            return ;
        }
        previousLyricText = activeLyricText;
        activeLyricText = lyricText;
        lyricChangeProgress = 0;
        lyricChangeAnimation.restart();
    }
    onShowConditionChanged: {
        if (showCondition)
            return ;

        lyricChangeAnimation.stop();
        previousLyricText = "";
        activeLyricText = lyricText;
        lyricChangeProgress = 1;
    }
    onTransitionProgressChanged: {
        if (lyricMostlyVisible)
            return ;

        lyricChangeAnimation.stop();
        previousLyricText = "";
        activeLyricText = lyricText;
        lyricChangeProgress = 1;
    }
    anchors.fill: parent
    clip: true
    opacity: showCondition ? 1 : 0

    TextMetrics {
        id: lyricMetrics

        font.family: textFontFamily
        font.pixelSize: textPixelSize
        font.weight: Font.DemiBold
        font.letterSpacing: -0.15
        text: activeLyricText !== "" ? activeLyricText : lyricText
    }

    TextMetrics {
        id: timeMetrics

        font.family: timeFontFamily
        font.pixelSize: timePixelSize
        font.weight: Font.Bold
        font.features: { "tnum": 1 }
        text: timeText
    }

    Text {
        id: lyricBaselineGuide

        anchors.verticalCenter: parent.verticalCenter
        text: "Ag国"
        opacity: 0
        font.pixelSize: textPixelSize
        font.family: textFontFamily
        font.weight: Font.DemiBold
        font.letterSpacing: -0.15
        wrapMode: Text.NoWrap
    }

    Text {
        id: timeBaselineGuide

        anchors.verticalCenter: parent.verticalCenter
        text: "00:00"
        opacity: 0
        font.pixelSize: timePixelSize
        font.family: timeFontFamily
        font.weight: Font.Bold
        font.letterSpacing: -0.25
        wrapMode: Text.NoWrap
    }

    SequentialAnimation {
        id: lyricChangeAnimation

        NumberAnimation {
            target: root
            property: "lyricChangeProgress"
            from: 0
            to: 1
            duration: 260
            easing.type: Easing.OutCubic
        }

        ScriptAction {
            script: root.previousLyricText = ""
        }

    }

    SequentialAnimation {
        id: marqueeAnimation

        running: root.lyricOverflow > 0 && root.lyricChangeProgress >= 1
        loops: Animation.Infinite

        PauseAnimation { duration: 1200 }
        NumberAnimation {
            target: root
            property: "marqueeOffset"
            to: root.lyricOverflow + 8
            duration: Math.max(1200, root.lyricOverflow * 28)
            easing.type: Easing.InOutQuad
        }
        PauseAnimation { duration: 1500 }
        NumberAnimation {
            target: root
            property: "marqueeOffset"
            to: 0
            duration: Math.max(800, root.lyricOverflow * 16)
            easing.type: Easing.InOutQuad
        }
    }

    Item {
        id: lyricContent

        x: root.lyricX
        width: root.textWidth
        height: parent.height
        opacity: root.clampedProgress

        Item {
            id: lyricViewport

            anchors.left: parent.left
            anchors.leftMargin: root.groupMargin
            anchors.right: cavaBars.left
            anchors.rightMargin: root.visualSpacing
            height: parent.height
            clip: true

            Text {
                visible: root.previousLyricText !== ""
                x: 0
                y: root.lyricBaselineY - baselineOffset - 14 * root.lyricChangeProgress
                width: parent.width
                text: root.previousLyricText
                color: "white"
                opacity: 1 - root.lyricChangeProgress
                font.pixelSize: root.textPixelSize
                font.family: root.textFontFamily
                font.weight: Font.DemiBold
                font.letterSpacing: -0.15
                horizontalAlignment: Text.AlignLeft
                elide: Text.ElideNone
                wrapMode: Text.NoWrap
            }

            Text {
                visible: root.activeLyricText !== ""
                x: root.lyricOverflow > 0 ? -root.marqueeOffset : 0
                y: root.lyricBaselineY - baselineOffset + (root.previousLyricText !== "" ? 12 * (1 - root.lyricChangeProgress) : 0)
                width: implicitWidth
                text: root.activeLyricText
                color: "white"
                opacity: root.previousLyricText !== "" ? root.lyricChangeProgress : 1
                font.pixelSize: root.textPixelSize
                font.family: root.textFontFamily
                font.weight: Font.DemiBold
                font.letterSpacing: -0.15
                horizontalAlignment: Text.AlignLeft
                elide: Text.ElideNone
                wrapMode: Text.NoWrap
            }

        }

        SwipeCavaBars {
            id: cavaBars

            anchors.right: parent.right
            anchors.rightMargin: root.groupMargin
            anchors.verticalCenter: parent.verticalCenter
            levels: root.cavaLevels
            barCount: 5
            barWidth: 3
            barSpacing: 3
            minimumBarHeight: 4
            barColor: "white"
        }

    }

    FlipClockText {
        id: flipClock
        visible: root.timeText !== "" && root.showSecondaryText
        x: root.timeX
        width: root.textWidth
        height: parent.height
        anchors.verticalCenter: parent.verticalCenter
        timeText: root.timeText
        color: root.accentColor
        opacity: 1 - root.clampedProgress
        fontPixelSize: root.timePixelSize
        fontFamily: root.timeFontFamily
        fontWeight: Font.Bold
        fontLetterSpacing: -0.25
    }

    RecordingIndicator {
        id: timeRecordingIndicator

        accentColor: root.accentColor
        active: root.recordingActive && root.showSecondaryText && root.timeText !== ""
        contentOpacity: 1 - root.clampedProgress
        x: root.timeRecordingDotX
        anchors.verticalCenter: parent.verticalCenter
    }

    Behavior on opacity {
        NumberAnimation {
            duration: showCondition ? 220 : 140
            easing.type: Easing.InOutQuad
        }

    }

}
