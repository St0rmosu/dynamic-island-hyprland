import IslandBackend
import Qt5Compat.GraphicalEffects
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.SystemTray
import Quickshell.Wayland
import "qml/common"
import "qml/connectivity"
import "qml/controlcenter"
import "qml/island"
import "qml/workspace"

PanelWindow {
    id: root

    readonly property string homeDir: Quickshell.env("HOME") || "/home/" + (Quickshell.env("USER") || "user")
    property var shellRootController: null
    property var dynamicConfig: null
    readonly property var i18n: I18n
    readonly property var polkitAgent: shellRootController ? shellRootController.polkitAgent : null
    property string overviewPhase: "closed"
    property bool overviewPreloading: false
    readonly property bool overviewPreparing: overviewPhase === "preparing"
    readonly property bool overviewVisible: overviewPhase === "preparing" || overviewPhase === "opening" || overviewPhase === "open"
    readonly property bool overviewMounted: overviewPhase !== "closed" || overviewPreloading
    readonly property bool overviewLoaderActive: !compositorIsNiri
    readonly property bool overviewDataReady: overviewLoader.item ? !!overviewLoader.item.overviewDataReady : true
    readonly property bool overviewWallpaperReady: true
    readonly property bool overviewVisualReady: overviewLoader.status === Loader.Ready
    readonly property bool overviewContentVisible: (overviewPhase === "opening" || overviewPhase === "open") && overviewVisualReady
    readonly property bool compositorIsNiri: CompositorBackend.compositor === "niri"
    readonly property int compositorRevision: CompositorBackend.revision
    readonly property string screenOutputName: screen && screen.name !== undefined ? String(screen.name) : ""
    readonly property var hyprlandIntegration: hyprlandIntegrationLoader.item
    readonly property var hyprMonitor: hyprlandIntegration ? hyprlandIntegration.monitor : null
    readonly property string hyprMonitorName: hyprlandIntegration ? hyprlandIntegration.monitorName : ""
    readonly property string compositorOutputName: compositorIsNiri ? screenOutputName : hyprMonitorName
    readonly property bool monitorFocused: {
        compositorRevision;
        return compositorIsNiri ? CompositorBackend.isOutputFocused(screenOutputName) : (hyprlandIntegration ? hyprlandIntegration.monitorFocused : false);
    }
    readonly property bool connectivityPromptActive: controlCenterLoader.item ? controlCenterLoader.item.hasConnectivityPrompt : false
    readonly property var controlCenterRef: controlCenterLoader.item
    readonly property int currentMonitorWorkspaceId: {
        compositorRevision;
        return compositorIsNiri ? CompositorBackend.activeWorkspaceIndexForOutput(screenOutputName) : (hyprlandIntegration ? hyprlandIntegration.workspaceId : 1);
    }
    readonly property bool screenRecordingActive: shellRootController && shellRootController.screenRecordingActive !== undefined ? !!shellRootController.screenRecordingActive : false
    readonly property bool lyricsActive: islandContainer ? islandContainer.restingState === "lyrics" : false
    property bool autoHideVisible: false
    property bool autoHidePointerInside: false
    property bool autoHideForcedHidden: false
    property string autoHideRevealSource: "none"
    property bool screenshotSnippingActive: false
    property bool screenshotSnippingSattyMode: false
    property string screenshotSnippingStatusText: I18n.tr("Clicca finestra o trascina")
    property bool screenshotFlyAnimationActive: false
    property bool screenshotImageLanded: false
    property bool screenshotCapturing: false
    readonly property bool isScreenshotModeActive: root.screenshotCapturing || root.screenshotSnippingActive || (islandContainer && islandContainer.islandState === "screenshot_editor")
    readonly property bool modalExpandedActive: isScreenshotModeActive || (islandContainer && (islandContainer.islandState === "control_center" || islandContainer.islandState === "settings_app" || islandContainer.islandState === "power_menu" || islandContainer.islandState === "notification_center" || islandContainer.islandState === "wallpaper_picker" || islandContainer.islandState === "theme_picker" || islandContainer.islandState === "application_launcher" || islandContainer.islandState === "clipboard" || islandContainer.islandState === "file_shelf" || islandContainer.islandState === "screen_share_picker" || islandContainer.islandState === "expanded"))
    readonly property alias islandContainer: islandContainer
    readonly property alias hoverCollapseDelayTimer: hoverCollapseDelayTimer
    readonly property var userConfig: UserConfig
    property string awwwWallpaperPath: ""
    readonly property real capsuleWindowHeight: {
        if (islandContainer.islandState === "settings_app" || islandContainer.settingsAppLayerVisible)
            return root.screen ? root.screen.height : 1080;

        if (root.screenshotSnippingActive || root.screenshotFlyAnimationActive || islandContainer.islandState === "screenshot_editor")
            return root.screen ? root.screen.height : 1080;

        const shadowPad = Math.max(52, ((dynamicConfig && dynamicConfig.shadowRadius > 0) ? dynamicConfig.shadowRadius : 20) + 28);
        var targetH = Math.max(mainCapsule.targetHeight, mainCapsule.height);
        if (islandContainer.islandState === "control_center")
            targetH = Math.max(targetH, 540);

        if (islandContainer.islandState === "power_menu" || islandContainer.powerMenuLayerVisible || root.powerMenuRetracting)
            targetH = Math.max(targetH, 160);

        if (islandContainer.islandState === "application_launcher" || islandContainer.applicationLauncherLayerVisible)
            targetH = Math.max(targetH, 446);

        var h = Math.ceil(effectiveIslandTopMargin + targetH + shadowPad);
        if (islandContainer.islandState === "control_center" && trayFloatingIsland && trayFloatingIsland.visible) {
            h = Math.max(h, Math.ceil(effectiveIslandTopMargin + targetH + 8 + 38 + shadowPad));
            if (trayFloatingIsland.menuVisible)
                h = Math.max(h, Math.ceil(trayFloatingIsland.menuY + trayFloatingIsland.menuHeight + shadowPad));

        }
        if (themeFloatingIsland && (themeFloatingIsland.activeState || themeFloatingIsland.visible))
            h = Math.max(h, Math.ceil(effectiveIslandTopMargin + targetH + 10 + 38 + shadowPad));

        return h;
    }
    readonly property real connectivityDetailWindowHeight: root.anyConnectivityDetailMounted ? Math.ceil(effectiveIslandTopMargin + root.connectivityDetailHeight + 20) : 0
    readonly property real overviewWindowHeight: root.overviewVisible ? Math.ceil(effectiveIslandTopMargin + root.overviewCapsuleHeight + 12) : 0
    readonly property real musicFloatingIslandHeight: (musicFloatingIsland && musicFloatingIsland.visible) ? Math.ceil(effectiveIslandTopMargin + (musicFloatingIsland.isExpanded ? musicFloatingIsland.expandedHeight : musicFloatingIsland.compactHeight) + 40) : 0
    readonly property real headphonesFloatingIslandHeight: (headphonesFloatingIsland && headphonesFloatingIsland.visible) ? Math.ceil(effectiveIslandTopMargin + (headphonesFloatingIsland.isExpanded ? headphonesFloatingIsland.expandedHeight : headphonesFloatingIsland.compactHeight) + 40) : 0
    readonly property real callFloatingIslandHeight: (callFloatingIsland && callFloatingIsland.visible) ? Math.ceil(effectiveIslandTopMargin + (callFloatingIsland.isExpanded ? callFloatingIsland.expandedHeight : callFloatingIsland.compactHeight) + 40) : 0
    readonly property real themeFloatingIslandHeight: (themeFloatingIsland && (themeFloatingIsland.activeState || themeFloatingIsland.visible)) ? Math.ceil(effectiveIslandTopMargin + Math.max(mainCapsule.targetHeight, mainCapsule.height) + 10 + 38 + 40) : 0
    readonly property real requestedWindowHeight: Math.max(root.notificationCenterWindowHeight, root.capsuleWindowHeight, root.connectivityDetailWindowHeight, root.overviewWindowHeight, Math.ceil(root.controlCenterWindowHeight), root.musicFloatingIslandHeight, root.headphonesFloatingIslandHeight, root.callFloatingIslandHeight, root.themeFloatingIslandHeight)
    // Grow the layer surface immediately, but keep the old extent while the
    // capsule finishes its collapse animation. A later expansion interrupts
    // the pending shrink instead of letting a stale timer clip new content.
    property real retainedWindowHeight: 0
    readonly property real effectiveIslandWidth: {
        if (dynamicConfig && dynamicConfig.islandWidth > 0)
            return dynamicConfig.islandWidth;

        let v = cfgVal("islandWidth", userConfig ? userConfig.islandWidth : 140);
        return (v !== undefined && !isNaN(Number(v)) && Number(v) > 0) ? Number(v) : 140;
    }
    readonly property real effectiveIslandHeight: {
        if (dynamicConfig && dynamicConfig.islandHeight > 0)
            return dynamicConfig.islandHeight;

        let v = cfgVal("islandHeight", userConfig ? userConfig.islandHeight : 40);
        return (v !== undefined && !isNaN(Number(v)) && Number(v) > 0) ? Number(v) : 40;
    }
    readonly property real effectiveIslandTopMargin: {
        if (dynamicConfig && dynamicConfig.islandTopMargin >= 0)
            return dynamicConfig.islandTopMargin;

        let v = cfgVal("islandTopMargin", userConfig ? userConfig.islandTopMargin : 8);
        return (v !== undefined && !isNaN(Number(v)) && Number(v) >= 0) ? Number(v) : 8;
    }
    readonly property real effectiveIslandBackgroundOpacity: {
        if (dynamicConfig && dynamicConfig.islandBackgroundOpacity !== undefined)
            return dynamicConfig.islandBackgroundOpacity;

        let v = cfgVal("islandBackgroundOpacity", userConfig ? userConfig.islandBackgroundOpacity : 92);
        return (v !== undefined && !isNaN(Number(v))) ? Math.max(0, Math.min(100, Number(v))) : 92;
    }
    readonly property real effectiveIslandPositionX: {
        if (dynamicConfig && dynamicConfig.islandPositionX !== undefined)
            return dynamicConfig.islandPositionX;

        let v = cfgVal("islandPositionX", userConfig ? userConfig.islandPositionX : 50);
        return (v !== undefined && !isNaN(Number(v))) ? Number(v) : 50;
    }
    readonly property bool lockIslandCenter: (dynamicConfig && dynamicConfig.lockIslandCenter !== undefined) ? dynamicConfig.lockIslandCenter : true
    readonly property bool autoBalanceSatellites: {
        if (lockIslandCenter)
            return false;

        let v = cfgVal("autoBalanceSatellites", userConfig ? userConfig.autoBalanceSatellites : true);
        return (v !== undefined) ? Boolean(v) : true;
    }
    readonly property bool satelliteBalancingAllowedState: {
        if (!islandContainer)
            return false;

        switch (islandContainer.islandState) {
        case "normal":
        case "lyrics":
        case "custom":
        case "split":
        case "long_capsule":
        case "charging":
        case "silent_ring":
            return true;
        default:
            return false;
        }
    }
    readonly property bool anySatelliteExpanded: {
        return Boolean((musicFloatingIsland && musicFloatingIsland.isExpanded) || (headphonesFloatingIsland && headphonesFloatingIsland.isExpanded) || (callFloatingIsland && callFloatingIsland.isExpanded));
    }
    readonly property bool satelliteBalancingActive: autoBalanceSatellites && !root.overviewVisible && satelliteBalancingAllowedState && !anySatelliteExpanded
    readonly property real satelliteLeftExtent: {
        if (!satelliteBalancingActive)
            return 0;

        var ext = 0;
        try {
            var musicActive = Boolean(musicFloatingIsland && musicFloatingIsland.visible && !musicFloatingIsland.isExpanded && musicFloatingIsland.opacity > 0.05);
            if (musicActive)
                ext += (Number(musicFloatingIsland.width) || 38) + 7;
            var shelfActive = Boolean(fileShelfBubble && fileShelfBubble.visible && fileShelfBubble.opacity > 0.05);
            if (shelfActive)
                ext += (Number(fileShelfBubble.width) || 36) + 7;
            var wsLeftActive = Boolean(workspaceFloatingIsland && workspaceFloatingIsland.positionSide === "left" && workspaceFloatingIsland.visible && workspaceFloatingIsland.opacity > 0.05);
            if (wsLeftActive)
                ext += (Number(workspaceFloatingIsland.width) || 0) + 7;
        } catch (e) {
        }
        return ext;
    }
    readonly property real satelliteRightExtent: {
        if (!satelliteBalancingActive)
            return 0;

        var ext = 0;
        try {
            var hpActive = Boolean(headphonesFloatingIsland && headphonesFloatingIsland.visible && !headphonesFloatingIsland.isExpanded && headphonesFloatingIsland.opacity > 0.05);
            var callActive = Boolean(callFloatingIsland && callFloatingIsland.visible && !callFloatingIsland.isExpanded && callFloatingIsland.opacity > 0.05);
            var timerActive = Boolean(timerBubble && timerBubble.visible && timerBubble.reveal > 0.05);
            var wsRightActive = Boolean(workspaceFloatingIsland && workspaceFloatingIsland.positionSide !== "left" && workspaceFloatingIsland.visible && workspaceFloatingIsland.opacity > 0.05);
            if (hpActive)
                ext += (Number(headphonesFloatingIsland.width) || 38) + 7;
            if (callActive)
                ext += (Number(callFloatingIsland.width) || 38) + 7;
            if (timerActive)
                ext += (Number(timerBubble.width) || 34) + 7;
            if (wsRightActive)
                ext += (Number(workspaceFloatingIsland.width) || 0) + 7;
        } catch (e) {
        }
        return ext;
    }
    readonly property real satelliteBalanceOffset: (satelliteLeftExtent - satelliteRightExtent) / 2
    property real animatedBalanceOffset: satelliteBalanceOffset
    readonly property real effectiveIslandExclusiveZone: {
        if (dynamicConfig && dynamicConfig.islandExclusiveZone !== undefined && dynamicConfig.islandExclusiveZone >= 0)
            return dynamicConfig.islandExclusiveZone;

        let v = cfgVal("islandExclusiveZone", userConfig ? userConfig.islandExclusiveZone : 48);
        let num = Number(v);
        return (!isNaN(num) && num >= 0) ? num : (root.effectiveIslandHeight + root.effectiveIslandTopMargin);
    }
    readonly property real effectiveIslandCornerRadius: {
        if (dynamicConfig && dynamicConfig.islandCornerRadius > 0)
            return dynamicConfig.islandCornerRadius;

        let v = cfgVal("islandCornerRadius", 0);
        return (v !== undefined && !isNaN(Number(v)) && Number(v) > 0) ? Number(v) : (effectiveIslandHeight / 2);
    }
    readonly property string iconFontFamily: (dynamicConfig && dynamicConfig.iconFontFamily !== "") ? dynamicConfig.iconFontFamily : cfgVal("iconFontFamily", userConfig ? userConfig.iconFontFamily : "JetBrainsMono Nerd Font")
    readonly property string textFontFamily: (dynamicConfig && dynamicConfig.textFontFamily !== "") ? dynamicConfig.textFontFamily : cfgVal("textFontFamily", userConfig ? userConfig.textFontFamily : "Google Sans Flex")
    readonly property string heroFontFamily: (dynamicConfig && dynamicConfig.heroFontFamily !== "") ? dynamicConfig.heroFontFamily : cfgVal("heroFontFamily", userConfig ? userConfig.heroFontFamily : "Google Sans Flex")
    readonly property string timeFontFamily: (dynamicConfig && dynamicConfig.timeFontFamily !== "") ? dynamicConfig.timeFontFamily : cfgVal("timeFontFamily", userConfig ? userConfig.timeFontFamily : "Google Sans Flex")
    // ── Monitor Resolution & Proportional Font Scaling ───────────────
    readonly property real screenScaleFactor: {
        if (!root.screen)
            return 1;

        const minDim = Math.min(root.screen.width, root.screen.height);
        return Math.max(1, minDim / 1080);
    }
    readonly property int autoClockFontSize: Math.round(Math.max(16, effectiveIslandHeight * 0.44) * screenScaleFactor)
    readonly property int autoBodyFontSize: Math.round(Math.max(14, effectiveIslandHeight * 0.36) * screenScaleFactor)
    readonly property int autoTitleFontSize: Math.round(Math.max(16, effectiveIslandHeight * 0.4) * screenScaleFactor)
    readonly property int autoIconFontSize: Math.round(Math.max(16, effectiveIslandHeight * 0.4) * screenScaleFactor)
    readonly property int bodyFontSize: (dynamicConfig && dynamicConfig.bodyFontSize) ? dynamicConfig.bodyFontSize : autoBodyFontSize
    readonly property int titleFontSize: (dynamicConfig && dynamicConfig.titleFontSize) ? dynamicConfig.titleFontSize : autoTitleFontSize
    readonly property int iconFontSize: (dynamicConfig && dynamicConfig.iconFontSize) ? dynamicConfig.iconFontSize : autoIconFontSize
    readonly property int clockFontSize: (dynamicConfig && dynamicConfig.clockFontSize) ? dynamicConfig.clockFontSize : autoClockFontSize
    readonly property string defaultSplitIcon: "\ud83c\udfa7"
    readonly property string notificationStatusIcon: "\uf0f3"
    readonly property real overviewWindowCornerRadius: 12
    readonly property int dynamicIslandAcceptedButtons: userConfig.mouseButtonsMask([1, 2, userConfig.dynamicIslandPrimaryButton, userConfig.dynamicIslandSecondaryButton])
    readonly property int configuredHoverExpandAction: {
        let action = undefined;
        if (dynamicConfig && dynamicConfig.hoverExpandAction !== undefined)
            action = Number(dynamicConfig.hoverExpandAction);
        else if (localUserConfigFile.parsedData && localUserConfigFile.parsedData.hoverExpandAction !== undefined)
            action = Number(localUserConfigFile.parsedData.hoverExpandAction);
        else if (userConfig && userConfig.hoverExpandAction !== undefined)
            action = Number(userConfig.hoverExpandAction);
        return (action === undefined || isNaN(action)) ? 2 : Math.max(0, Math.min(2, Math.round(action)));
    }
    readonly property real baseExclusiveZone: effectiveIslandExclusiveZone
    readonly property bool hoverExpandEnabled: {
        if (dynamicConfig && dynamicConfig.hoverExpandEnabled !== undefined)
            return Boolean(dynamicConfig.hoverExpandEnabled);

        if (localUserConfigFile.parsedData && localUserConfigFile.parsedData.hoverExpandEnabled !== undefined)
            return Boolean(localUserConfigFile.parsedData.hoverExpandEnabled);

        if (userConfig && userConfig.hoverExpandEnabled !== undefined)
            return Boolean(userConfig.hoverExpandEnabled);

        return true;
    }
    readonly property bool topGestureInputActive: false
    readonly property bool autoHideRuntimeEnabled: !shellRootController || shellRootController.islandAutoHideRuntimeEnabled === undefined || !!shellRootController.islandAutoHideRuntimeEnabled
    readonly property bool autoHideEnabled: ((dynamicConfig && dynamicConfig.autoHideEnabled !== undefined) ? dynamicConfig.autoHideEnabled : Boolean(cfgVal("islandAutoHideEnabled", userConfig ? userConfig.islandAutoHideEnabled : false))) && autoHideRuntimeEnabled
    readonly property bool autoHideRestingState: islandContainer.islandState === "normal" || islandContainer.islandState === "custom" || islandContainer.islandState === "lyrics"
    readonly property bool autoHideCanHideNow: autoHideEnabled && autoHideRestingState && !root.overviewVisible && !root.connectivityPromptActive && !root.anyConnectivityDetailMounted
    readonly property bool autoHideMustShow: !autoHideRestingState || root.overviewVisible || root.connectivityPromptActive || root.anyConnectivityDetailMounted
    readonly property bool autoHideTargetVisible: !autoHideForcedHidden && (autoHideMustShow || !autoHideEnabled || autoHideVisible)
    readonly property bool autoHideSuppressesTransientReveal: (autoHideEnabled || autoHideForcedHidden) && !autoHideTargetVisible
    property real autoHideProgress: autoHideTargetVisible ? 1 : 0
    readonly property bool exclusiveZoneTargetActive: (!autoHideEnabled && autoHideTargetVisible) || (autoHideRevealSource === "edge" && autoHideTargetVisible) || islandContainer.notificationLayerVisible || islandContainer.reloadLayerVisible || root.notificationRetracting || root.reloadRetracting
    property real exclusiveZoneProgress: exclusiveZoneTargetActive ? 1 : 0
    readonly property real autoHideRevealWidth: Math.min(root.width, Math.max(root.effectiveIslandWidth + 120, 240))
    readonly property real autoHideRevealHeight: autoHideEnabled ? 10 : 0
    readonly property real autoHideRevealX: Math.max(0, Math.min(root.width - autoHideRevealWidth, root.width * root.effectiveIslandPositionX / 100 - autoHideRevealWidth / 2))
    readonly property real topGestureInputX: autoHideEnabled ? autoHideRevealX : 0
    readonly property real topGestureInputWidth: topGestureInputActive ? (autoHideEnabled ? autoHideRevealWidth : root.width) : 0
    readonly property real topGestureInputHeight: topGestureInputActive ? (autoHideEnabled ? autoHideRevealHeight : root.baseExclusiveZone) : 0
    readonly property real overviewCapsuleWidth: islandContainer.overviewView ? islandContainer.overviewView.width : 760
    readonly property real overviewCapsuleHeight: islandContainer.overviewView ? islandContainer.overviewView.height : 308
    readonly property real overviewCapsuleRadius: islandContainer.overviewView ? islandContainer.overviewView.largeWorkspaceRadius + islandContainer.overviewView.outerPadding : 44
    readonly property color overviewCapsuleColor: islandContainer.overviewView ? islandContainer.overviewView.cardColor : StyleTokens.overviewCard
    readonly property color overviewCapsuleBorderColor: islandContainer.overviewView ? islandContainer.overviewView.cardBorderColor : StyleTokens.overviewBorder
    property bool wifiConnectivityDetailOpen: false
    property bool wifiConnectivityDetailMounted: false
    property bool bluetoothConnectivityDetailOpen: false
    property bool bluetoothConnectivityDetailMounted: false
    property bool powerConnectivityDetailOpen: false
    property bool powerConnectivityDetailMounted: false
    readonly property bool anyConnectivityDetailMounted: wifiConnectivityDetailMounted || bluetoothConnectivityDetailMounted || powerConnectivityDetailMounted
    readonly property real connectivityDetailHeight: 404
    property bool controlCenterMounted: false
    property bool powerMenuRetracting: false
    property bool wallpaperPickerRetracting: false
    property bool notificationRetracting: false
    property bool screenshotPreviewRetracting: false
    property bool reloadRetracting: false
    readonly property real controlCenterMaximumExtraHeight: controlCenterLoader.item ? controlCenterLoader.item.controlCenterMaximumExtraHeight : 120
    readonly property real controlCenterWindowHeight: islandContainer.controlCenterLayerVisible ? root.effectiveIslandTopMargin + (controlCenterLoader.item ? controlCenterLoader.item.controlCenterPreferredHeight : 540) + 60 : 0
    readonly property real notificationCenterWindowHeight: islandContainer.notificationCenterLayerVisible ? root.effectiveIslandTopMargin + (notificationCenterLoader.item ? notificationCenterLoader.item.contentHeight : 400) + 6 : 0
    readonly property real connectivityDetailGap: 16
    readonly property int connectivityDetailAnimationDuration: 360
    readonly property string effectiveWallpaperPath: {
        if (root.awwwWallpaperPath !== "")
            return root.awwwWallpaperPath;

        if (walWallpaperFile.wallpaperPath !== "")
            return walWallpaperFile.wallpaperPath;

        if (pywalColors.wallpaper !== "")
            return pywalColors.wallpaper;

        if (root.wallpaperPickerActiveWallpaper !== "")
            return root.wallpaperPickerActiveWallpaper;

        if (currentWallpaperFile.wallpaperPath !== "")
            return currentWallpaperFile.wallpaperPath;

        if (userConfig && userConfig.wallpaperPath && userConfig.wallpaperPath !== "")
            return userConfig.wallpaperPath;

        if (dynamicConfig && dynamicConfig.wallpaperPath && dynamicConfig.wallpaperPath !== "")
            return dynamicConfig.wallpaperPath;

        return "";
    }
    readonly property string effectiveWallpaperUrl: {
        const wp = root.effectiveWallpaperPath;
        if (wp === "")
            return "";

        return wp.startsWith("file://") ? wp : ("file://" + encodeURI(wp));
    }
    readonly property string overviewWallpaperSource: {
        if (overviewWallpaperCache.effectiveSource !== "")
            return overviewWallpaperCache.effectiveSource;

        return root.effectiveWallpaperUrl;
    }
    property string wallpaperPickerActiveWallpaper: userConfig.wallpaperPath
    readonly property color themeAccent: {
        if (dynamicConfig && dynamicConfig.effectiveAccentColor)
            return dynamicConfig.effectiveAccentColor;

        if (irisColors && irisColors.accentHex !== "")
            return irisColors.accentHex;

        if (matugenColors && matugenColors.accentHex !== "")
            return matugenColors.accentHex;

        if (wallustColors && wallustColors.accentHex !== "")
            return wallustColors.accentHex;

        return pywalColors.walAccent;
    }
    readonly property color themeBg: {
        if (irisColors && irisColors.bgHex !== "")
            return irisColors.bgHex;

        if (matugenColors && matugenColors.bgHex !== "")
            return matugenColors.bgHex;

        if (wallustColors && wallustColors.bgHex !== "")
            return wallustColors.bgHex;

        return "#1e3a6c";
    }
    readonly property color themeSurface: {
        if (irisColors && irisColors.surfaceHex !== "")
            return irisColors.surfaceHex;

        if (matugenColors && matugenColors.surfaceHex !== "")
            return matugenColors.surfaceHex;

        if (wallustColors && wallustColors.surfaceHex !== "")
            return wallustColors.surfaceHex;

        return "#264988";
    }
    readonly property color themeFg: {
        if (irisColors && irisColors.fgHex !== "")
            return irisColors.fgHex;

        if (matugenColors && matugenColors.fgHex !== "")
            return matugenColors.fgHex;

        if (wallustColors && wallustColors.fgHex !== "")
            return wallustColors.fgHex;

        return "#ffffff";
    }
    readonly property color themeDim: {
        if (irisColors && irisColors.dimHex !== "")
            return irisColors.dimHex;

        return Qt.rgba(root.themeFg.r, root.themeFg.g, root.themeFg.b, 0.62);
    }
    readonly property color themeRed: (irisColors && irisColors.redHex !== "") ? irisColors.redHex : "#c29770"
    readonly property color themeGreen: (irisColors && irisColors.greenHex !== "") ? irisColors.greenHex : "#54b699"
    readonly property color themeYellow: (irisColors && irisColors.yellowHex !== "") ? irisColors.yellowHex : "#c29770"
    readonly property color themeBlue: (irisColors && irisColors.blueHex !== "") ? irisColors.blueHex : "#84a1e6"
    readonly property var irisColorPalette: [themeAccent, themeRed, themeGreen, themeYellow, themeBlue, "#ffffff", "#000000"]
    property bool hasFingerprintSensor: {
        if (dynamicConfig && dynamicConfig.hasFingerprintReader !== undefined)
            return !!dynamicConfig.hasFingerprintReader;

        if (userConfig && userConfig.hasFingerprintReader !== undefined)
            return !!userConfig.hasFingerprintReader;

        return false;
    }
    property bool hasFaceUnlock: {
        if (dynamicConfig && dynamicConfig.hasFaceUnlock !== undefined)
            return !!dynamicConfig.hasFaceUnlock;

        if (userConfig && userConfig.hasFaceUnlock !== undefined)
            return !!userConfig.hasFaceUnlock;

        return false;
    }

    function requestPowerMenuClose() {
        if (root.powerMenuRetracting)
            return ;

        root.powerMenuRetracting = true;
        powerMenuRetractTimer.restart();
    }

    function requestWallpaperPickerClose() {
        root.wallpaperPickerRetracting = false;
        islandContainer.smartRestoreState();
    }

    function requestNotificationClose() {
        if (root.notificationRetracting)
            return ;

        root.notificationRetracting = true;
        notificationRetractTimer.restart();
    }

    function requestScreenshotPreviewClose() {
        if (root.screenshotPreviewRetracting)
            return ;

        root.screenshotPreviewRetracting = true;
        screenshotPreviewRetractTimer.restart();
    }

    function requestReloadClose() {
        if (root.reloadRetracting)
            return ;

        root.reloadRetracting = true;
        reloadRetractTimer.restart();
    }

    function refreshWallpaperSources() {
        if (walWallpaperFile)
            walWallpaperFile.reload();

        if (pywalColors)
            pywalColors.reload();

        if (currentWallpaperFile)
            currentWallpaperFile.reload();

        if (awwwQueryProc && !awwwQueryProc.running)
            awwwQueryProc.running = true;

    }

    function reconcileWindowHeight() {
        if (root.requestedWindowHeight >= root.retainedWindowHeight) {
            windowShrinkTimer.stop();
            root.retainedWindowHeight = root.requestedWindowHeight;
            return ;
        }
        windowShrinkTimer.restart();
    }

    function cfgVal(key, fallback) {
        if (localUserConfigFile.parsedData && localUserConfigFile.parsedData[key] !== undefined)
            return localUserConfigFile.parsedData[key];

        if (userConfig && userConfig[key] !== undefined)
            return userConfig[key];

        return fallback;
    }

    function setAutoHideRevealSource(source) {
        if (source === undefined || source === null)
            return ;

        const nextSource = String(source);
        autoHideRevealSource = nextSource === "edge" || nextSource === "state" || nextSource === "manual" ? nextSource : "manual";
    }

    function showAutoHiddenIsland(source) {
        setAutoHideRevealSource(source);
        autoHideForcedHidden = false;
        autoHideHideTimer.stop();
        autoHideVisible = true;
    }

    function scheduleAutoHide() {
        if (!autoHideEnabled) {
            autoHideHideTimer.stop();
            autoHideVisible = true;
            return ;
        }
        if (!autoHideCanHideNow) {
            autoHideHideTimer.stop();
            showAutoHiddenIsland("state");
            return ;
        }
        if (autoHidePointerInside) {
            autoHideHideTimer.stop();
            return ;
        }
        autoHideHideTimer.interval = (dynamicConfig && dynamicConfig.autoHideDelayMs > 0) ? dynamicConfig.autoHideDelayMs : Math.max(100, Math.min(10000, userConfig.islandAutoHideDelayMs));
        autoHideHideTimer.restart();
    }

    function hideAutoHiddenIsland(force) {
        if (force === undefined)
            force = false;

        autoHideHideTimer.stop();
        if (force) {
            autoHideForcedHidden = true;
            autoHideRevealSource = "none";
            autoHideVisible = false;
            return ;
        }
        if (!autoHideEnabled) {
            if (autoHideMustShow)
                return ;

            autoHideForcedHidden = true;
            autoHideRevealSource = "none";
            autoHideVisible = false;
            return ;
        }
        if (!autoHideCanHideNow || autoHidePointerInside)
            return ;

        autoHideForcedHidden = false;
        autoHideRevealSource = "none";
        autoHideVisible = false;
    }

    function toggleAutoHiddenIsland() {
        if (autoHideTargetVisible && !autoHideForcedHidden)
            hideIslandWindow();
        else
            showIslandWindow();
    }

    function showIslandWindow() {
        autoHideForcedHidden = false;
        autoHideVisible = true;
        islandContainer.smartRestoreState();
        showAutoHiddenIsland("manual");
    }

    function hideIslandWindow() {
        autoHidePointerInside = false;
        islandContainer.smartRestoreState();
        hideAutoHiddenIsland(true);
    }

    function toggleIslandWindow() {
        if (islandContainer && islandContainer.islandState !== "normal" && islandContainer.islandState !== "custom" && islandContainer.islandState !== "lyrics") {
            islandContainer.hoverExpandedActive = false;
            islandContainer.smartRestoreState();
            return ;
        }
        toggleAutoHiddenIsland();
    }

    function refreshAutoHideWindow() {
        if (autoHideEnabled)
            scheduleAutoHide();
        else
            showAutoHiddenIsland("manual");
    }

    function beginOverviewOpening() {
        if (!overviewPreparing)
            return ;

        if (overviewLoader.status !== Loader.Ready || !overviewVisualReady)
            return ;

        overviewPreloading = false;
        overviewPhase = "opening";
        overviewRevealTimer.restart();
        root.focusOverview();
    }

    function prepareOverview() {
        if (compositorIsNiri)
            return ;

        if (overviewPhase !== "closed")
            return ;

        root.refreshWallpaperSources();
        overviewUnloadGraceTimer.stop();
        overviewPreloading = true;
        overviewPreloadExpireTimer.restart();
    }

    function cancelPreparedOverview() {
        if (compositorIsNiri)
            return ;

        if (overviewPhase !== "closed")
            return ;

        overviewPreloadExpireTimer.stop();
        overviewPreloading = false;
    }

    function openOverview() {
        if (compositorIsNiri)
            return ;

        if (overviewPhase !== "closed")
            return ;

        root.refreshWallpaperSources();
        overviewUnloadGraceTimer.stop();
        overviewPreloadExpireTimer.stop();
        overviewPreloading = true;
        overviewPhase = "preparing";
        if (overviewLoader.status === Loader.Ready)
            beginOverviewOpening();

    }

    function closeOverview() {
        if (compositorIsNiri)
            return ;

        if (!overviewMounted)
            return ;

        if (overviewLoader.status === Loader.Ready)
            overviewUnloadGraceTimer.restart();

        overviewRevealTimer.stop();
        overviewPreloadExpireTimer.stop();
        islandContainer.restoreRestingCapsule(true);
        overviewPreloading = false;
        overviewPhase = "closed";
    }

    function closeOverviewEverywhere() {
        if (shellRootController && shellRootController.closeOverviewAll) {
            shellRootController.closeOverviewAll();
            return ;
        }
        closeOverview();
    }

    function setConnectivityDetailVisible(kind, open) {
        if (!islandContainer.controlCenterLayerVisible && open)
            showControlCenterWindow();

        if (controlCenterLoader.item) {
            if (kind === "wifi" || kind === "bluetooth") {
                if (controlCenterLoader.item.setConnectivityPanelOpen)
                    controlCenterLoader.item.setConnectivityPanelOpen(kind, open);
            } else {
                if (open && controlCenterLoader.item.openModuleDetail)
                    controlCenterLoader.item.openModuleDetail(kind);
                else if (!open && controlCenterLoader.item.closeConnectivityPanels)
                    controlCenterLoader.item.closeConnectivityPanels();
            }
        }

    }

    function closeAllConnectivityDetails() {
        if (controlCenterLoader.item && controlCenterLoader.item.closeConnectivityPanels)
            controlCenterLoader.item.closeConnectivityPanels();

    }

    function openOverviewEverywhere() {
        if (shellRootController && shellRootController.openOverviewAll) {
            shellRootController.openOverviewAll();
            return ;
        }
        openOverview();
    }

    function prepareOverviewEverywhere() {
        if (shellRootController && shellRootController.prepareOverviewAll) {
            shellRootController.prepareOverviewAll();
            return ;
        }
        prepareOverview();
    }

    function cancelPreparedOverviewEverywhere() {
        if (shellRootController && shellRootController.cancelPreparedOverviewAll) {
            shellRootController.cancelPreparedOverviewAll();
            return ;
        }
        cancelPreparedOverview();
    }

    function toggleOverviewEverywhere() {
        if (compositorIsNiri)
            return ;

        if (shellRootController && shellRootController.toggleOverviewAll) {
            shellRootController.toggleOverviewAll();
            return ;
        }
        if (overviewMounted)
            closeOverviewEverywhere();
        else
            openOverviewEverywhere();
    }

    function prewarmWallpaperCache() {
        overviewWallpaperCache.prewarm();
    }

    function handleWallpaperApplySucceeded(filePath) {
        wallpaperPickerActiveWallpaper = filePath;
        if (dynamicConfig)
            dynamicConfig.set("wallpaperPath", filePath);

        if (shellRootController && shellRootController.refreshOverviewWallpaperCaches)
            shellRootController.refreshOverviewWallpaperCaches(filePath);
        else
            prewarmWallpaperCache();
        refreshWallpaperSources();
    }

    function showReload(failed, errorString) {
        islandContainer.showReloadCapsule(failed, errorString);
    }

    function showNotification(appName, summary, body, icon, customColor) {
        console.log("[DynamicIsland] window.showNotification called! appName:", appName, "summary:", summary, "body:", body);
        islandContainer.showNotificationCapsule(appName, summary, body, icon, customColor);
    }

    function showScreenshotPreview(filePath) {
        root.screenshotImageLanded = true;
        islandContainer.showScreenshotPreviewCapsule(filePath);
    }

    function startScreenshotSnipping() {
        if (root.screenshotSnippingActive) {
            cancelScreenshotSnipping();
            return ;
        }
        root.screenshotSnippingActive = true;
        root.screenshotSnippingSattyMode = false;
        root.screenshotSnippingStatusText = I18n.tr("Clicca finestra o trascina");
        if (root.shellRootController && root.shellRootController.notifySnipStarted)
            root.shellRootController.notifySnipStarted();

        islandContainer.showScreenshotSnippingCapsule();
    }

    function cancelScreenshotSnipping() {
        root.screenshotSnippingActive = false;
        root.screenshotSnippingSattyMode = false;
        root.screenshotFlyAnimationActive = false;
        screenshotCaptureProc.running = false;
        if (root.shellRootController && root.shellRootController.notifySnipCancelled)
            root.shellRootController.notifySnipCancelled();

        islandContainer.smartRestoreState();
    }

    function handleScreenshotImageLanded() {
        if (!screenshotCaptureProc.running)
            root.screenshotImageLanded = true;
        else
            screenshotCaptureProc.landPending = true;
    }

    function executeSnip(x, y, w, h, isSatty) {
        root.screenshotSnippingActive = false;
        if (w <= 2 || h <= 2) {
            root.screenshotFlyAnimationActive = false;
            islandContainer.smartRestoreState();
            return ;
        }
        const sw = root.screen ? root.screen.width : 1920;
        const sh = root.screen ? root.screen.height : 1080;
        x = Math.max(0, Math.round(x));
        y = Math.max(0, Math.round(y));
        w = Math.max(1, Math.min(Math.round(w), sw - x));
        h = Math.max(1, Math.min(Math.round(h), sh - y));
        const monX = root.hyprMonitor ? root.hyprMonitor.x : 0;
        const monY = root.hyprMonitor ? root.hyprMonitor.y : 0;
        const scale = (root.hyprMonitor && root.hyprMonitor.scale) ? root.hyprMonitor.scale : 1;
        const gx = Math.round((monX + x) * scale);
        const gy = Math.round((monY + y) * scale);
        const gw = Math.round(w * scale);
        const gh = Math.round(h * scale);
        const geom = `${gx},${gy} ${gw}x${gh}`;
        const d = new Date();
        const pad = (n) => {
            return String(n).padStart(2, "0");
        };
        const dir = root.homeDir + "/Pictures/Screenshots";
        const file = dir + "/Screenshot_" + d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate()) + "-" + pad(d.getHours()) + pad(d.getMinutes()) + pad(d.getSeconds()) + ".png";
        root.screenshotFlyAnimationActive = false;
        root.screenshotImageLanded = false;
        const asp = Math.max(0.4, Math.min(6, w / h));
        let targetCapsuleW = 380;
        if (asp >= 1.6)
            targetCapsuleW = 400;
        else if (asp >= 1.1)
            targetCapsuleW = 360;
        else if (asp >= 0.8)
            targetCapsuleW = 320;
        else
            targetCapsuleW = 280;
        const capsuleCenterX = root.lockIslandCenter ? (root.width / 2) : (root.width * root.effectiveIslandPositionX / 100);
        const targetW = targetCapsuleW - 24;
        const targetH = Math.max(50, Math.min(220, Math.round(targetW / asp)));
        const targetX = capsuleCenterX - targetW / 2;
        const targetY = root.effectiveIslandTopMargin + 52;
        islandContainer.updateScreenshotAspect(w, h);
        screenshotCaptureProc.targetFile = file;
        screenshotCaptureProc.isSattyMode = isSatty;
        screenshotCaptureProc.landPending = false;
        screenshotCaptureProc.pendingSnipX = x;
        screenshotCaptureProc.pendingSnipY = y;
        screenshotCaptureProc.pendingSnipW = w;
        screenshotCaptureProc.pendingSnipH = h;
        screenshotCaptureProc.pendingTargetX = targetX;
        screenshotCaptureProc.pendingTargetY = targetY;
        screenshotCaptureProc.pendingTargetW = targetW;
        screenshotCaptureProc.pendingTargetH = targetH;
        // Nascondi completamente l'isola durante lo scatto di grim per non fotografare nessuna notch o overlay!
        root.screenshotCapturing = true;
        if (root.shellRootController)
            root.shellRootController.screenshotCapturing = true;

        // sleep 0.08 assicura che il compositor Wayland abbia completato il frame nascondendo l'overlay prima dello scatto
        const captureCmd = `sleep 0.08 && mkdir -p '${dir}' && grim -l 0 -g '${geom}' '${file}' && (wl-copy < '${file}' >/dev/null 2>&1 &)`;
        screenshotCaptureProc.command = ["bash", "-c", captureCmd];
        screenshotCaptureProc.running = false;
        screenshotCaptureProc.running = true;
    }

    function openScreenshotEditor(filePath) {
        islandContainer.showScreenshotEditorCapsule(filePath);
    }

    function showCharging(capacity, isCharging) {
        if (!islandContainer.hasBattery)
            return ;

        islandContainer.showChargingCapsule(capacity, isCharging);
    }

    function showLowBattery(capacity) {
        if (!islandContainer.hasBattery)
            return ;

        islandContainer.showLowBatteryCapsule(capacity);
    }

    function showSilentRing(isMuted) {
        islandContainer.showSilentRingCapsule(isMuted);
    }

    function showDiscordCall(callerName, subtitle, avatarUrl) {
        islandContainer.showDiscordCallCapsule(callerName, subtitle, avatarUrl);
    }

    function showDiscordOngoingCall(callerName, subtitle, avatarUrl) {
        islandContainer.abortSideTransientMode();
        islandContainer.clearTransientCapsule();
        islandContainer.discordCallerName = callerName || "St0rm";
        islandContainer.discordCallSubtitle = subtitle || "00:00";
        islandContainer.discordCallAvatarUrl = avatarUrl || "";
        islandContainer.discordCallOngoing = true;
        islandContainer.discordCallActive = true;
        islandContainer.smartRestoreState();
        islandContainer.stopAutoHideTimer();
    }

    function acceptDiscordCall() {
        islandContainer.discordCallActive = true;
        islandContainer.discordCallOngoing = true;
        islandContainer.discordCallSubtitle = "00:00";
        islandContainer.smartRestoreState();
        islandContainer.stopAutoHideTimer();
        discordCallActionProc.action = "accept";
        discordCallActionProc.running = false;
        discordCallActionProc.running = true;
    }

    function declineDiscordCall() {
        islandContainer.discordCallActive = false;
        islandContainer.discordCallOngoing = false;
        islandContainer.discordCallAvatarUrl = "";
        islandContainer.closeDiscordCallCapsule();
        discordCallActionProc.action = "decline";
        discordCallActionProc.running = false;
        discordCallActionProc.running = true;
    }

    function focusDiscordWindow() {
        discordCallActionProc.action = "focus";
        discordCallActionProc.running = false;
        discordCallActionProc.running = true;
    }

    function setDiscordCallOngoing() {
        islandContainer.discordCallActive = true;
        islandContainer.discordCallOngoing = true;
        islandContainer.discordCallSubtitle = "00:00";
        if (islandContainer.islandState === "discord_call")
            islandContainer.smartRestoreState();

        islandContainer.stopAutoHideTimer();
    }

    function closeDiscordCall() {
        islandContainer.closeDiscordCallCapsule();
    }

    function showOsdWindow(icon, progress, customText) {
        islandContainer.showTransientCapsule(icon, progress, customText);
        showAutoHiddenIsland("state");
    }

    function showWorkspaceWindow(wsId) {
        if (root.dynamicConfig && root.dynamicConfig.enableWorkspacePill !== false)
            return ;

        islandContainer.showWorkspaceCapsule(wsId);
        showAutoHiddenIsland("state");
    }

    function setConnectivityDetailWindow(kind, open) {
        setConnectivityDetailVisible(kind, open);
    }

    function showClockWindow() {
        islandContainer.showTimeCapsule();
        showAutoHiddenIsland("manual");
        scheduleAutoHide();
    }

    function showCustomInfoWindow() {
        islandContainer.showCustomCapsule();
        showAutoHiddenIsland("manual");
        scheduleAutoHide();
    }

    function showLyricsWindow() {
        islandContainer.showLyricsCapsule();
        showAutoHiddenIsland("manual");
        scheduleAutoHide();
    }

    function toggleLyricsWindow() {
        if (musicFloatingIsland)
            musicFloatingIsland.isExpanded = false;

        islandContainer.toggleLyricsMode();
        showAutoHiddenIsland("manual");
        scheduleAutoHide();
    }

    function swipeRightWindow() {
        if (islandContainer.restingState === "lyrics") {
            islandContainer.showTimeCapsule();
        } else if (islandContainer.restingState === "normal") {
            if (islandContainer.hasCustomLeftItems)
                islandContainer.showCustomCapsule();

        } else {
            islandContainer.showTimeCapsule();
        }
        showAutoHiddenIsland("manual");
        scheduleAutoHide();
    }

    function swipeLeftWindow() {
        if (islandContainer.restingState === "custom")
            islandContainer.showTimeCapsule();
        else if (islandContainer.restingState === "lyrics")
            islandContainer.showTimeCapsule();
        else if (islandContainer.hasCustomLeftItems)
            islandContainer.showCustomCapsule();
        else
            islandContainer.showTimeCapsule();
        showAutoHiddenIsland("manual");
        scheduleAutoHide();
    }

    function togglePlayerWindow() {
        if (musicFloatingIsland && musicFloatingIsland.hasTrack) {
            musicFloatingIsland.isExpanded = !musicFloatingIsland.isExpanded;
            return ;
        }
        if (islandContainer.islandState === "expanded")
            islandContainer.smartRestoreState();

    }

    function toggleHeadphonesWindow() {
        if (headphonesFloatingIsland) {
            headphonesFloatingIsland.isExpanded = !headphonesFloatingIsland.isExpanded;
            if (headphonesFloatingIsland.isExpanded)
                headphonesFloatingIsland.fetchStatus(true);

        }
    }

    function setHeadphonesHidden(hidden) {
        if (headphonesFloatingIsland)
            headphonesFloatingIsland.forceHidden = hidden;

    }

    function showTimerWindow() {
        islandContainer.showExpandedTimerPage();
    }

    function showControlCenterWindow() {
        root.controlCenterMounted = true;
        islandContainer.hoverExpandedActive = false;
        islandContainer.showControlCenter();
        if (controlCenterLoader.item)
            controlCenterLoader.item.powerViewActive = false;

    }

    function toggleControlCenterWindow() {
        root.controlCenterMounted = true;
        islandContainer.hoverExpandedActive = false;
        if (islandContainer.islandState === "control_center") {
            islandContainer.smartRestoreState();
        } else {
            islandContainer.showControlCenter();
            if (controlCenterLoader.item)
                controlCenterLoader.item.powerViewActive = false;

        }
    }

    function togglePowerMenuWindow() {
        islandContainer.hoverExpandedActive = false;
        if (islandContainer.islandState === "power_menu")
            root.requestPowerMenuClose();
        else
            islandContainer.showPowerMenu();
    }

    function toggleNotificationCenterWindow() {
        islandContainer.hoverExpandedActive = false;
        if (islandContainer.islandState === "notification_center")
            islandContainer.smartRestoreState();
        else
            islandContainer.showNotificationCenter();
    }

    function toggleWallpaperPickerWindow() {
        islandContainer.hoverExpandedActive = false;
        if (islandContainer.islandState === "wallpaper_picker")
            root.requestWallpaperPickerClose();
        else
            islandContainer.showWallpaperPicker();
    }

    function toggleThemePickerWindow() {
        islandContainer.hoverExpandedActive = false;
        if (islandContainer.islandState === "theme_picker")
            islandContainer.smartRestoreState();
        else
            islandContainer.showThemePicker();
    }

    function toggleApplicationLauncherWindow() {
        islandContainer.hoverExpandedActive = false;
        if (islandContainer.islandState === "application_launcher")
            islandContainer.smartRestoreState();
        else
            islandContainer.showApplicationLauncher();
    }

    function toggleClipboardWindow() {
        islandContainer.hoverExpandedActive = false;
        if (islandContainer.islandState === "clipboard")
            islandContainer.smartRestoreState();
        else
            islandContainer.showClipboard();
    }

    function showClipboardWindow() {
        islandContainer.showClipboard();
    }

    function toggleFocusTimeWindow() {
        islandContainer.hoverExpandedActive = false;
        if (islandContainer.islandState === "focustime")
            islandContainer.smartRestoreState();
        else
            islandContainer.showFocusTime();
    }

    function showFocusTimeWindow() {
        islandContainer.showFocusTime();
    }

    function setFocusTimeWeekView(weekView) {
        if (islandContainer.islandState !== "focustime")
            islandContainer.showFocusTime();

        if (focustimeLoader.item)
            focustimeLoader.item.isWeekView = weekView;

    }

    function setFocusTimeSelectedApp(appClass) {
        if (islandContainer.islandState !== "focustime")
            islandContainer.showFocusTime();

        if (focustimeLoader.item)
            focustimeLoader.item.selectApp({
            "class": appClass,
            "name": appClass,
            "icon": ""
        });

    }

    function toggleSettingsAppWindow() {
        if (shellRootController && shellRootController.toggleSettingsAppWindow)
            shellRootController.toggleSettingsAppWindow();
        else if (islandContainer.islandState === "settings_app")
            islandContainer.smartRestoreState();
        else
            islandContainer.showSettingsApp();
    }

    function showSettingsAppWindow() {
        if (shellRootController && shellRootController.openSettingsAppWindow)
            shellRootController.openSettingsAppWindow();
        else
            islandContainer.showSettingsApp();
    }

    function setSettingsCategory(catIndex) {
        if (settingsAppLoader.item)
            settingsAppLoader.item.selectedCategoryIndex = catIndex;

    }

    function setSettingsAppCategory(catIndex) {
        setSettingsCategory(catIndex);
    }

    function setSettingsSubView(sub) {
        if (settingsAppLoader.item)
            settingsAppLoader.item.controlCenterSubView = sub;

    }

    function setSettingsAppSubView(sub) {
        setSettingsSubView(sub);
    }

    function openSettingsFontBrowser(target) {
        if (islandContainer.islandState !== "settings_app")
            islandContainer.showSettingsApp();

        if (settingsAppLoader.item) {
            settingsAppLoader.item.selectedCategoryIndex = 3;
            settingsAppLoader.item.openFontBrowser(target || "global");
        }
    }

    function toggleFileShelfWindow() {
        if (islandContainer.islandState === "file_shelf")
            islandContainer.smartRestoreState();
        else
            islandContainer.showFileShelf(true);
    }

    function showPolkitPrompt() {
        islandContainer.showPolkitPrompt();
    }

    function closePolkitPrompt() {
        islandContainer.closePolkitPrompt();
    }

    function testPolkitSuccess() {
        showPolkitPrompt();
        demoPolkitTimer.restart();
    }

    function testFingerprint() {
        showPolkitPrompt();
        if (polkitLoader.item)
            polkitLoader.item.switchToFingerprint();

    }

    function testFingerprintSuccess() {
        showPolkitPrompt();
        if (polkitLoader.item)
            polkitLoader.item.switchToFingerprint();

        demoPolkitFingerprintTimer.restart();
    }

    function testFaceId() {
        showPolkitPrompt();
        if (polkitLoader.item)
            polkitLoader.item.switchToFace();

    }

    function testFaceIdSuccess() {
        showPolkitPrompt();
        if (polkitLoader.item)
            polkitLoader.item.switchToFace();

        demoPolkitFaceTimer.restart();
    }

    function promptScreenShareSelection(fifoPath) {
        islandContainer.showScreenSharePicker(fifoPath);
    }

    function closeScreenSharePicker() {
        islandContainer.closeScreenSharePicker();
    }

    function handlePolkitFinished() {
        if (polkitLoader.item) {
            if (polkitLoader.item.isSuccess)
                return ;

            if (!polkitLoader.item.isFailed) {
                islandContainer.polkitSuccessMorph = true;
                polkitLoader.item.markSuccess();
                return ;
            }
        }
        closePolkitPrompt();
    }

    function focusWallpaperPicker() {
        islandContainer.forceActiveFocus();
        if (wallpaperPickerLoader.item && wallpaperPickerLoader.item.grabKeyboardFocus)
            wallpaperPickerLoader.item.grabKeyboardFocus();

    }

    function focusThemePicker() {
        islandContainer.forceActiveFocus();
        if (themePickerLoader.item && themePickerLoader.item.grabKeyboardFocus)
            themePickerLoader.item.grabKeyboardFocus();

    }

    function focusOverview() {
        islandContainer.forceActiveFocus();
        const view = islandContainer.overviewView;
        if (view && view.grabKeyboardFocus)
            view.grabKeyboardFocus();

    }

    function focusExpandedPlayer() {
        islandContainer.requestExpandedPlayerKeyboardFocus();
        if (expandedPlayerLoader.item && expandedPlayerLoader.item.grabKeyboardFocus)
            expandedPlayerLoader.item.grabKeyboardFocus();

    }

    function focusApplicationLauncher() {
        islandContainer.forceActiveFocus();
        if (applicationLauncherLoader.item && applicationLauncherLoader.item.grabKeyboardFocus)
            applicationLauncherLoader.item.grabKeyboardFocus();

    }

    function focusClipboard() {
        islandContainer.forceActiveFocus();
        if (clipboardLoader.item && clipboardLoader.item.grabKeyboardFocus)
            clipboardLoader.item.grabKeyboardFocus();
        else if (clipboardLoader.item)
            clipboardLoader.item.forceActiveFocus();
    }

    function focusSettingsApp() {
        islandContainer.forceActiveFocus();
        if (settingsAppLoader.item && settingsAppLoader.item.forceActiveFocus)
            settingsAppLoader.item.forceActiveFocus();

    }

    function focusFileShelf() {
        islandContainer.forceActiveFocus();
        if (fileShelfLoader.item && fileShelfLoader.item.grabKeyboardFocus)
            fileShelfLoader.item.grabKeyboardFocus();

    }

    function focusFocusTime() {
        islandContainer.forceActiveFocus();
        if (focustimeLoader.item && focustimeLoader.item.grabKeyboardFocus)
            focustimeLoader.item.grabKeyboardFocus();

    }

    function focusPolkit() {
        islandContainer.forceActiveFocus();
        if (polkitLoader.item) {
            polkitLoader.item.forceActiveFocus();
            if (polkitLoader.item.grabKeyboardFocus)
                polkitLoader.item.grabKeyboardFocus();

        }
    }

    function focusScreenSharePicker() {
        islandContainer.forceActiveFocus();
        if (screenSharePickerLoader.item) {
            screenSharePickerLoader.item.forceActiveFocus();
            if (screenSharePickerLoader.item.grabKeyboardFocus)
                screenSharePickerLoader.item.grabKeyboardFocus();

        }
    }

    function focusPowerMenu() {
        islandContainer.forceActiveFocus();
        if (powerMenuLoader.item) {
            powerMenuLoader.item.forceActiveFocus();
            if (powerMenuLoader.item.grabKeyboardFocus)
                powerMenuLoader.item.grabKeyboardFocus();
        }
    }

    function dragCarriesFiles(dragEvent) {
        if (!dragEvent)
            return false;

        if (dragEvent.hasUrls)
            return true;

        const formats = dragEvent.formats || [];
        return formats.indexOf("text/uri-list") >= 0 || formats.indexOf("x-special/gnome-copied-files") >= 0;
    }

    function addFilesFromDrop(dropEvent) {
        if (!dropEvent)
            return 0;

        let added = 0;
        if (dropEvent.hasUrls)
            added += FileShelf.addUrls(dropEvent.urls);

        const formats = dropEvent.formats || [];
        if (added === 0 && formats.indexOf("text/uri-list") >= 0)
            added += FileShelf.addUriList(dropEvent.getDataAsString("text/uri-list"));

        if (added === 0 && formats.indexOf("x-special/gnome-copied-files") >= 0)
            added += FileShelf.addUriList(dropEvent.getDataAsString("x-special/gnome-copied-files"));

        return added;
    }

    onScreenRecordingActiveChanged: {
        // Minimal state change: notification popup removed to avoid intrusive space-consuming banner
    }
    color: "transparent"
    implicitHeight: root.screen ? root.screen.height : 1080
    onRequestedWindowHeightChanged: root.reconcileWindowHeight()
    Component.onCompleted: {
        root.retainedWindowHeight = root.requestedWindowHeight;
        root.refreshWallpaperSources();
    }
    exclusiveZone: Math.ceil(root.baseExclusiveZone * root.exclusiveZoneProgress)
    WlrLayershell.namespace: "dynamic-island"
    WlrLayershell.layer: (root.screenshotSnippingActive || root.screenshotFlyAnimationActive || islandContainer.screenshotEditorLayerVisible || islandContainer.polkitLayerVisible || islandContainer.powerMenuLayerVisible) ? WlrLayer.Overlay : WlrLayer.Top
    WlrLayershell.keyboardFocus: {
        if (root.screenshotSnippingActive || islandContainer.screenshotEditorLayerVisible)
            return WlrKeyboardFocus.Exclusive;

        if (islandContainer.polkitLayerVisible || islandContainer.screenSharePickerLayerVisible || islandContainer.controlCenterLayerVisible || islandContainer.powerMenuLayerVisible || islandContainer.wallpaperPickerLayerVisible || islandContainer.themePickerLayerVisible || islandContainer.applicationLauncherLayerVisible || islandContainer.clipboardLayerVisible || islandContainer.settingsAppLayerVisible || islandContainer.focustimeLayerVisible)
            return WlrKeyboardFocus.Exclusive;

        if (islandContainer.fileShelfLayerVisible)
            return WlrKeyboardFocus.OnDemand;

        // Keep keyboard focus on the overview until an overview action closes it.
        // Click-to-focus closes the overview before focusing the selected client.
        if (root.monitorFocused && root.overviewVisible)
            return WlrKeyboardFocus.Exclusive;

        if (islandContainer.expandedPlayerKeyboardFocusRequested)
            return WlrKeyboardFocus.Exclusive;

        if (root.monitorFocused && root.connectivityPromptActive)
            return WlrKeyboardFocus.OnDemand;

        return WlrKeyboardFocus.None;
    }
    onEffectiveWallpaperPathChanged: {
        console.log("[DynamicIsland] Effective wallpaper path changed:", effectiveWallpaperPath);
        root.wallpaperPickerActiveWallpaper = effectiveWallpaperPath;
        prewarmWallpaperCache();
    }
    onOverviewVisibleChanged: {
        if (overviewVisible && monitorFocused)
            overviewFocusTimer.restart();

        if (overviewVisible)
            showAutoHiddenIsland("state");
        else
            scheduleAutoHide();
    }
    onConnectivityPromptActiveChanged: {
        if (connectivityPromptActive && monitorFocused)
            connectivityPromptFocusTimer.restart();

        if (connectivityPromptActive)
            showAutoHiddenIsland("state");
        else
            scheduleAutoHide();
    }
    onAutoHideEnabledChanged: {
        if (autoHideEnabled)
            scheduleAutoHide();
        else
            showAutoHiddenIsland("manual");
    }
    onAutoHideCanHideNowChanged: {
        if (autoHideCanHideNow)
            scheduleAutoHide();
        else
            showAutoHiddenIsland("state");
    }
    onOverviewVisualReadyChanged: {
        if (overviewVisualReady)
            beginOverviewOpening();

    }
    onOverviewContentVisibleChanged: {
        if (overviewContentVisible && monitorFocused)
            overviewFocusTimer.restart();

    }
    onMonitorFocusedChanged: {
        if (overviewVisible && monitorFocused)
            overviewFocusTimer.restart();

        if (connectivityPromptActive && monitorFocused)
            connectivityPromptFocusTimer.restart();

    }

    Timer {
        id: powerMenuRetractTimer

        interval: 215
        repeat: false
        onTriggered: {
            islandContainer.smartRestoreState();
            root.powerMenuRetracting = false;
        }
    }

    Timer {
        id: wallpaperPickerRetractTimer

        interval: 220
        repeat: false
        onTriggered: {
            root.wallpaperPickerRetracting = false;
        }
    }

    Timer {
        id: notificationRetractTimer

        interval: 215
        repeat: false
        onTriggered: {
            islandContainer.smartRestoreState(true);
            root.notificationRetracting = false;
        }
    }

    Timer {
        id: screenshotPreviewRetractTimer

        interval: 215
        repeat: false
        onTriggered: {
            islandContainer.smartRestoreState(true);
            root.screenshotPreviewRetracting = false;
        }
    }

    Timer {
        id: reloadRetractTimer

        interval: 215
        repeat: false
        onTriggered: {
            islandContainer.smartRestoreState(true);
            root.reloadRetracting = false;
        }
    }

    Timer {
        id: demoPolkitFaceTimer

        interval: 2400
        repeat: false
        onTriggered: {
            if (polkitLoader.item) {
                polkitLoader.item.simulateFaceSuccess();
                demoMorphTimer.restart();
            }
        }
    }

    Timer {
        id: demoPolkitFingerprintTimer

        interval: 1000
        repeat: false
        onTriggered: {
            if (polkitLoader.item) {
                polkitLoader.item.simulateFingerprintSuccess();
                demoMorphTimer.restart();
            }
        }
    }

    Timer {
        id: demoPolkitTimer

        interval: 1000
        repeat: false
        onTriggered: {
            if (polkitLoader.item) {
                polkitLoader.item.simulateDemoSuccess();
                demoMorphTimer.restart();
            }
        }
    }

    Timer {
        id: demoMorphTimer

        interval: 650
        repeat: false
        onTriggered: {
            islandContainer.polkitSuccessMorph = true;
        }
    }

    FileView {
        id: localUserConfigFile

        property var parsedData: ({
        })

        path: root.homeDir + "/.config/dynamic-island/userconfig.json"
        watchChanges: true
        Component.onCompleted: reload()
        onFileChanged: reload()
        onLoaded: {
            try {
                parsedData = JSON.parse(text());
                console.log("[DynamicIsland] Loaded local userconfig. hoverAction:", parsedData.hoverExpandAction, "hoverEnabled:", parsedData.hoverExpandEnabled);
                if (userConfig && typeof userConfig.reload === "function")
                    userConfig.reload();

            } catch (e) {
                console.warn("[DynamicIsland] Failed to parse local userconfig:", e);
            }
        }
    }

    FileView {
        id: irisColors

        property string accentHex: (root.userConfig && root.userConfig.irisAccent !== "") ? root.userConfig.irisAccent : ""
        property string bgHex: ""
        property string surfaceHex: ""
        property string fgHex: ""
        property string dimHex: ""
        property string redHex: ""
        property string greenHex: ""
        property string yellowHex: ""
        property string purpleHex: ""
        property string blueHex: ""

        path: root.homeDir + "/.cache/iris/colors.json"
        watchChanges: true
        Component.onCompleted: reload()
        onFileChanged: reload()
        onLoaded: {
            try {
                var idata = JSON.parse(text());
                if (idata) {
                    if (idata.accent)
                        accentHex = idata.accent;

                    if (idata.bg)
                        bgHex = idata.bg;

                    if (idata.surface)
                        surfaceHex = idata.surface;

                    if (idata.fg)
                        fgHex = idata.fg;

                    if (idata.dim)
                        dimHex = idata.dim;

                    if (idata.red)
                        redHex = idata.red;

                    if (idata.green)
                        greenHex = idata.green;

                    if (idata.yellow)
                        yellowHex = idata.yellow;

                    if (idata.syntax_const || idata.syntax_type || idata.syntax_keyword)
                        purpleHex = idata.syntax_const || idata.syntax_type || idata.syntax_keyword;

                    if (idata.syntax_operator || idata.syntax_func)
                        blueHex = idata.syntax_operator || idata.syntax_func;

                    console.log("[DynamicIsland] Loaded iris colors! accent:", accentHex, "fg:", fgHex);
                }
            } catch (e) {
                console.warn("[DynamicIsland] Failed to parse iris colors:", e);
            }
        }
    }

    FileView {
        id: walWallpaperFile

        property string wallpaperPath: ""

        path: root.homeDir + "/.cache/wal/wal"
        watchChanges: true
        Component.onCompleted: reload()
        onFileChanged: {
            reload();
            if (awwwQueryProc && !awwwQueryProc.running)
                awwwQueryProc.running = true;

        }
        onLoaded: {
            try {
                var p = text().trim();
                if (p !== "") {
                    var changed = (p !== wallpaperPath);
                    wallpaperPath = p;
                    if (changed)
                        console.log("[DynamicIsland] Loaded wallpaper from ~/.cache/wal/wal:", p);

                }
            } catch (e) {
                console.warn("[DynamicIsland] Failed to read wal wallpaper path:", e);
            }
        }
    }

    FileView {
        id: currentWallpaperFile

        property string wallpaperPath: ""

        path: root.homeDir + "/.local/state/caelestia/wallpaper/path.txt"
        watchChanges: true
        Component.onCompleted: reload()
        onFileChanged: reload()
        onLoaded: {
            try {
                var p = text().trim();
                if (p !== "") {
                    var changed = (p !== wallpaperPath);
                    wallpaperPath = p;
                    if (changed)
                        console.log("[DynamicIsland] Loaded current wallpaper path from caelestia:", p);

                }
            } catch (e) {
                console.warn("[DynamicIsland] Failed to read current wallpaper path:", e);
            }
        }
    }

    FileView {
        id: pywalColors

        property color background: root.themeBg
        property color foreground: root.themeFg
        property string walAccent: (root.userConfig && root.userConfig.paletteAccent !== "") ? root.userConfig.paletteAccent : "#0a84ff"
        property color accent: root.themeAccent
        property color accentSoft: Qt.lighter(accent, 1.25)
        property color accentPressed: Qt.darker(accent, 1.3)
        property string wallpaper: ""

        path: root.homeDir + "/.cache/wal/colors.json"
        watchChanges: true
        Component.onCompleted: reload()
        onFileChanged: {
            reload();
            if (awwwQueryProc && !awwwQueryProc.running)
                awwwQueryProc.running = true;

        }
        onLoaded: {
            try {
                var data = JSON.parse(text());
                if (data.special) {
                    if (data.special.background)
                        background = data.special.background;

                    if (data.special.foreground)
                        foreground = data.special.foreground;

                }
                if (data.wallpaper)
                    wallpaper = data.wallpaper;

                if (data.colors) {
                    var acc = data.colors.color4 || data.colors.color2 || "#0a84ff";
                    walAccent = acc;
                    console.log("[DynamicIsland] Loaded pywal colors! accent:", walAccent, "wallpaper:", data.wallpaper);
                }
            } catch (e) {
                console.warn("[DynamicIsland] Failed to parse pywal colors:", e);
            }
        }
    }

    FileView {
        id: wallustColors

        property string accentHex: ""
        property string bgHex: ""
        property string fgHex: ""
        property string surfaceHex: ""

        path: root.homeDir + "/.cache/wallust/colors.json"
        watchChanges: true
        printErrors: false
        Component.onCompleted: reload()
        onFileChanged: reload()
        onLoaded: {
            try {
                var d = JSON.parse(text());
                if (d) {
                    if (d.colors && (d.colors.color4 || d.colors.color2))
                        accentHex = d.colors.color4 || d.colors.color2;

                    if (d.special && d.special.background)
                        bgHex = d.special.background;

                    if (d.special && d.special.foreground)
                        fgHex = d.special.foreground;

                    if (d.colors && d.colors.color8)
                        surfaceHex = d.colors.color8;
                    else if (d.colors && d.colors.color0)
                        surfaceHex = d.colors.color0;
                }
            } catch (e) {
            }
        }
    }

    FileView {
        id: matugenColors

        property string accentHex: ""
        property string bgHex: ""
        property string fgHex: ""
        property string surfaceHex: ""

        path: root.homeDir + "/.config/matugen/colors.json"
        watchChanges: true
        printErrors: false
        Component.onCompleted: reload()
        onFileChanged: reload()
        onLoaded: {
            try {
                var d = JSON.parse(text());
                if (d && d.colors) {
                    if (d.colors.primary && d.colors.primary.default && d.colors.primary.default.hex)
                        accentHex = d.colors.primary.default.hex;
                    else if (typeof d.colors.primary === "string")
                        accentHex = d.colors.primary;
                    if (d.colors.background && d.colors.background.default && d.colors.background.default.hex)
                        bgHex = d.colors.background.default.hex;
                    else if (typeof d.colors.background === "string")
                        bgHex = d.colors.background;
                    if (d.colors.on_background && d.colors.on_background.default && d.colors.on_background.default.hex)
                        fgHex = d.colors.on_background.default.hex;
                    else if (typeof d.colors.on_background === "string")
                        fgHex = d.colors.on_background;
                    if (d.colors.surface && d.colors.surface.default && d.colors.surface.default.hex)
                        surfaceHex = d.colors.surface.default.hex;

                }
            } catch (e) {
            }
        }
    }

    Process {
        id: awwwQueryProc

        command: ["awww", "query"]
        running: false

        stdout: SplitParser {
            onRead: (data) => {
                try {
                    const text = String(data);
                    const match = text.match(/currently displaying:\s*(?:image:\s*)?([^\r\n]+)/);
                    if (match && match[1]) {
                        const parsedPath = match[1].trim();
                        if (parsedPath !== "" && parsedPath !== root.awwwWallpaperPath) {
                            root.awwwWallpaperPath = parsedPath;
                            console.log("[DynamicIsland] awww wallpaper detected:", parsedPath);
                        }
                    }
                } catch (e) {
                    console.warn("[DynamicIsland] Failed to parse awww query:", e);
                }
            }
        }

    }

    Timer {
        id: wallpaperSyncTimer

        interval: 3000
        repeat: true
        running: true
        onTriggered: {
            if (awwwQueryProc && !awwwQueryProc.running)
                awwwQueryProc.running = true;

            if (walWallpaperFile)
                walWallpaperFile.reload();

        }
    }

    Process {
        id: screenshotCaptureProc

        property string targetFile: ""
        property bool isSattyMode: false
        property bool landPending: false
        property real pendingSnipX: 0
        property real pendingSnipY: 0
        property real pendingSnipW: 0
        property real pendingSnipH: 0
        property real pendingTargetX: 0
        property real pendingTargetY: 0
        property real pendingTargetW: 0
        property real pendingTargetH: 0

        running: false
        onExited: (code) => {
            root.screenshotCapturing = false;
            if (root.shellRootController)
                root.shellRootController.screenshotCapturing = false;

            if (code !== 0) {
                console.log("[DynamicIsland] Grim error:", code);
                root.screenshotFlyAnimationActive = false;
                islandContainer.smartRestoreState();
                return ;
            }
            // Apri l'isola istantaneamente e pulita, senza alcuna animazione trasparente di trasporto
            root.screenshotImageLanded = true;
            root.screenshotFlyAnimationActive = false;
            if (isSattyMode)
                islandContainer.showScreenshotEditorCapsule(targetFile);
            else
                islandContainer.showScreenshotPreviewCapsule(targetFile);
            if (screenshotPreviewLoader && screenshotPreviewLoader.item && typeof screenshotPreviewLoader.item.refreshImage === "function")
                screenshotPreviewLoader.item.refreshImage(targetFile);

            if (screenshotEditorLoader && screenshotEditorLoader.item && typeof screenshotEditorLoader.item.refreshImage === "function")
                screenshotEditorLoader.item.refreshImage(targetFile);

            if (root.shellRootController && root.shellRootController.notifyScreenshotFileReady)
                root.shellRootController.notifyScreenshotFileReady(targetFile);

            if (landPending || !root.screenshotFlyAnimationActive) {
                root.screenshotImageLanded = true;
                landPending = false;
            }
        }
    }

    Loader {
        id: hyprlandIntegrationLoader

        active: !root.compositorIsNiri
        asynchronous: false
        source: active ? "qml/island/HyprlandWindowIntegration.qml" : ""
    }

    Binding {
        target: hyprlandIntegrationLoader.item
        property: "screenObject"
        value: root.screen
        when: hyprlandIntegrationLoader.item !== null
    }

    anchors {
        top: true
        left: true
        right: true
    }

    Process {
        id: discordCallActionProc

        property string action: "accept"

        command: ["python3", root.homeDir + "/.config/quickshell/dynamic-island/scripts/discord_call_action.py", action]
        running: false
    }

    Process {
        id: rootFpDetectorProc

        command: ["python3", root.homeDir + "/.config/quickshell/dynamic-island/scripts/detect_fingerprint_hardware.py"]
        running: true

        stdout: StdioCollector {
            onDataChanged: {
                if (!data)
                    return ;

                try {
                    const res = JSON.parse(data.trim());
                    if (res && res.available !== undefined) {
                        if (dynamicConfig && dynamicConfig.hasFingerprintReader !== undefined)
                            return ;

                        if (userConfig && userConfig.hasFingerprintReader !== undefined)
                            return ;

                        root.hasFingerprintSensor = !!res.available;
                    }
                } catch (e) {
                }
            }
        }

    }

    Process {
        id: rootFaceDetectorProc

        command: ["python3", root.homeDir + "/.config/quickshell/dynamic-island/scripts/detect_face_hardware.py"]
        running: true

        stdout: StdioCollector {
            onDataChanged: {
                if (!data)
                    return ;

                try {
                    const res = JSON.parse(data.trim());
                    if (res && res.available !== undefined) {
                        if (dynamicConfig && dynamicConfig.hasFaceUnlock !== undefined)
                            return ;

                        if (userConfig && userConfig.hasFaceUnlock !== undefined)
                            return ;

                        root.hasFaceUnlock = !!res.available;
                    }
                } catch (e) {
                }
            }
        }

    }

    Timer {
        id: overviewFocusTimer

        interval: 0
        repeat: false
        onTriggered: root.focusOverview()
    }

    Timer {
        id: connectivityPromptFocusTimer

        interval: 0
        repeat: false
        onTriggered: islandContainer.forceActiveFocus()
    }

    Timer {
        id: expandedPlayerFocusTimer

        interval: 0
        repeat: false
        onTriggered: root.focusExpandedPlayer()
    }

    Timer {
        id: windowShrinkTimer

        interval: 420
        repeat: false
        onTriggered: root.retainedWindowHeight = root.requestedWindowHeight
    }

    Timer {
        id: autoHideHideTimer

        interval: Math.max(100, Math.min(10000, userConfig.islandAutoHideDelayMs))
        repeat: false
        onTriggered: root.hideAutoHiddenIsland(false)
    }

    Timer {
        id: overviewRevealTimer

        interval: 0
        repeat: false
        onTriggered: {
            if (root.overviewPhase === "opening")
                root.overviewPhase = "open";

        }
    }

    Timer {
        id: overviewPreloadExpireTimer

        interval: 1200
        repeat: false
        onTriggered: {
            if (root.overviewPhase === "closed")
                root.overviewPreloading = false;

        }
    }

    Timer {
        id: overviewUnloadGraceTimer

        interval: 260
        repeat: false
    }

    Timer {
        id: wifiConnectivityDetailCleanupTimer

        interval: root.connectivityDetailAnimationDuration
        repeat: false
        onTriggered: root.wifiConnectivityDetailMounted = false
    }

    Timer {
        id: bluetoothConnectivityDetailCleanupTimer

        interval: root.connectivityDetailAnimationDuration
        repeat: false
        onTriggered: root.bluetoothConnectivityDetailMounted = false
    }

    Timer {
        id: powerConnectivityDetailCleanupTimer

        interval: root.connectivityDetailAnimationDuration
        repeat: false
        onTriggered: root.powerConnectivityDetailMounted = false
    }

    Timer {
        id: controlCenterPrewarmTimer

        interval: 1500
        running: !root.controlCenterMounted
        repeat: false
        onTriggered: root.controlCenterMounted = true
    }

    OverviewWallpaperCacheController {
        id: overviewWallpaperCache

        active: root.overviewLoaderActive
        wallpaperPath: root.effectiveWallpaperPath
        hyprMonitor: root.hyprMonitor
        screenObject: root.screen
    }

    IslandClock {
        id: timeObj

        clockFormat: (dynamicConfig && dynamicConfig.clockFormat) ? dynamicConfig.clockFormat : userConfig.clockFormat
    }

    Loader {
        id: screenshotOverlayLoader

        anchors.fill: parent
        active: root.screenshotSnippingActive
        visible: active
        z: 0

        sourceComponent: Component {
            ScreenshotOverlayLayer {
                targetScreen: root.screen
                sattyDirectMode: root.screenshotSnippingSattyMode
                accentColor: root.themeAccent
                textColor: root.themeFg
                textFontFamily: root.textFontFamily
                iconFontFamily: root.iconFontFamily
                islandCenterX: root.lockIslandCenter ? (root.width / 2) : (root.width * root.effectiveIslandPositionX / 100)
                islandTopMargin: root.effectiveIslandTopMargin
                islandHeight: root.effectiveIslandHeight
                onSnipRequested: (x, y, w, h, isSatty) => {
                    return root.executeSnip(x, y, w, h, isSatty);
                }
                onDragUpdated: (w, h) => {
                    root.screenshotSnippingStatusText = Math.round(w) + " × " + Math.round(h) + " px";
                }
                onCancelRequested: root.cancelScreenshotSnipping()
            }

        }

    }

    ScreenshotFlyLayer {
        id: screenshotFlyLayer

        anchors.fill: parent
        z: 15
        enabled: false
        visible: false
        accentColor: root.themeAccent
        onAnimationFinished: {
            root.screenshotFlyAnimationActive = false;
            root.screenshotImageLanded = true;
        }
    }

    // --- 灵动岛主容器与全局状态 ---
    FocusScope {
        id: islandContainer

        property string islandState: "normal"
        property bool reloadFailed: false
        property string reloadErrorString: ""
        readonly property bool reloadLayerVisible: !root.overviewVisible && (islandState === "reload" || root.reloadRetracting)
        property bool polkitSuccessMorph: false
        property string splitIcon: root.defaultSplitIcon
        property real osdProgress: -1
        property bool osdProgressAnimationEnabled: true
        property string osdCustomText: ""
        property int currentWs: root.currentMonitorWorkspaceId > 0 ? root.currentMonitorWorkspaceId : 1
        readonly property bool hasBattery: systemState.hasBattery
        readonly property int batteryCapacity: systemState.batteryCapacity
        readonly property bool isCharging: systemState.isCharging
        readonly property real currentVolume: systemState.currentVolume
        readonly property bool isMuted: systemState.isMuted
        readonly property real currentBrightness: systemState.currentBrightness
        readonly property real currentCpuUsage: systemState.currentCpuUsage
        readonly property real currentRamUsage: systemState.currentRamUsage
        property string notificationAppName: ""
        property string notificationSummary: ""
        property string notificationBody: ""
        property string notificationIcon: ""
        property color notificationIconColor: "#f4f5f7"
        property bool notificationExpanded: false
        property string batteryAlertMode: "charging"
        property int batteryAlertCapacity: 100
        property bool silentRingIsMuted: false
        property bool pendingPowerView: false
        property bool islandHadPointer: false
        property bool controlCenterHadPointer: false
        readonly property bool islandPointerInside: Boolean((capsuleMouseArea && capsuleMouseArea.containsMouse) || (mainCapsuleHoverHandler && mainCapsuleHoverHandler.hovered) || (workspaceFloatingIsland && workspaceFloatingIsland.visible && workspaceFloatingIsland.hovered) || (trayFloatingIsland && trayFloatingIsland.visible && (trayFloatingIsland.hovered || trayFloatingIsland.menuVisible)) || (themeFloatingIsland && themeFloatingIsland.visible && themeFloatingIsland.hovered) || (wifiConnectivityDetailShell && wifiConnectivityDetailShell.open && wifiConnectivityDetailShell.hovered) || (bluetoothConnectivityDetailShell && bluetoothConnectivityDetailShell.open && bluetoothConnectivityDetailShell.hovered) || (powerConnectivityDetailShell && powerConnectivityDetailShell.open && powerConnectivityDetailShell.hovered))
        readonly property bool controlCenterPointerInside: islandPointerInside
        property string discordCallerName: "Discord Call"
        property string discordCallSubtitle: I18n.tr("Chiamata in arrivo...")
        property string discordCallAvatarUrl: ""
        property bool discordCallOngoing: false
        property bool discordCallActive: false
        property var bluetoothExpandedDevice: null
        property var notificationHistoryModel
        readonly property var cavaLevels: systemState.cavaLevels
        property real swipeTransitionProgress: 0
        property string workspaceOriginSide: "none"
        property string splitOriginSide: "none"
        property string restingState: "normal"
        property bool expandedByPlayerAutoOpen: false
        property real customCapsuleWidth: 220
        property real lyricsCapsuleWidth: 220
        property bool sideSwipeSettling: false
        property bool hoverExpandedActive: false
        property bool expandedPlayerKeyboardFocusRequested: false
        property bool openTimerPageWhenExpanded: false
        property int timerSelectedHours: 0
        property int timerSelectedMinutes: 5
        property int timerTotalSeconds: 300
        property int timerRemainingSeconds: 0
        property bool timerRunning: false
        property bool timerActive: false
        property bool timerCompletionAnimating: false
        property real timerCompletionPulse: 0
        property real timerCompletionFlash: 0
        property bool fileShelfOpenedManually: false
        readonly property int defaultAutoHideInterval: 1250
        readonly property int notificationAutoHideInterval: 4200
        readonly property int bluetoothExpandedAutoHideInterval: 2500
        readonly property int swipeAnimationDuration: 220
        readonly property real timerProgress: timerActive && timerTotalSeconds > 0 ? Math.max(0, Math.min(1, timerRemainingSeconds / timerTotalSeconds)) : 0
        readonly property bool timerBubbleWanted: (timerActive && timerRemainingSeconds > 0 || timerCompletionAnimating) && !root.overviewVisible && (islandState === "normal" || islandState === "lyrics" || islandState === "custom")
        readonly property bool fileShelfBubbleWanted: FileShelf.count > 0 && !root.overviewVisible && (islandState === "normal" || islandState === "lyrics" || islandState === "custom")
        readonly property bool fileShelfCanAutoOpen: !root.overviewVisible && (islandState === "normal" || islandState === "lyrics" || islandState === "custom")
        readonly property bool blocksTransientSplit: islandState === "expanded" || islandState === "bluetooth_expanded" || islandState === "control_center" || islandState === "power_menu" || islandState === "notification" || islandState === "screenshot_preview" || islandState === "screenshot_snipping" || islandState === "screenshot_editor" || islandState === "reload" || islandState === "wallpaper_picker" || islandState === "application_launcher" || islandState === "clipboard" || islandState === "settings_app" || islandState === "file_shelf" || islandState === "polkit" || islandState === "charging" || islandState === "silent_ring" || islandState === "discord_call" || islandState === "focustime"
        readonly property bool splitShowsProgress: islandState === "split" && osdProgress >= 0
        readonly property bool splitShowsText: islandState === "split" && osdProgress < 0 && osdCustomText !== ""
        readonly property bool splitShowsIconOnly: islandState === "split" && osdProgress < 0 && osdCustomText === ""
        readonly property bool splitUsesExtendedLayout: splitShowsProgress || splitShowsText
        readonly property real splitCapsuleWidth: splitShowsProgress ? 316 : (splitShowsText ? 220 : root.effectiveIslandWidth)
        readonly property bool canShowSideSwipe: false
        readonly property real rightSwipeProgress: Math.max(0, swipeTransitionProgress)
        readonly property var customLeftItems: systemState.customLeftItems
        readonly property bool hasCustomLeftItems: systemState.hasCustomLeftItems
        readonly property bool customSwipeVisible: !root.overviewVisible && islandState !== "long_capsule" && islandState !== "split" && islandState !== "charging" && islandState !== "silent_ring" && islandState !== "notification" && islandState !== "screenshot_preview" && islandState !== "screenshot_snipping" && islandState !== "screenshot_editor" && islandState !== "reload" && islandState !== "discord_call" && !expandedLayerVisible && !bluetoothExpandedLayerVisible && !controlCenterLayerVisible && !notificationCenterLayerVisible && !wallpaperPickerLayerVisible && !themePickerLayerVisible && !applicationLauncherLayerVisible && !clipboardLayerVisible && !settingsAppLayerVisible && !fileShelfLayerVisible && !polkitLayerVisible && !screenSharePickerLayerVisible && !focustimeLayerVisible && hasCustomLeftItems && (capsuleMouseArea.sideSwipeInteractive ? swipeTransitionProgress < 0 : (islandState === "custom" || ((islandState === "normal" || islandState === "power_menu") && swipeTransitionProgress < 0)))
        readonly property bool lyricsSwipeVisible: !root.overviewVisible && islandState !== "long_capsule" && islandState !== "split" && islandState !== "charging" && islandState !== "silent_ring" && islandState !== "screenshot_snipping" && islandState !== "screenshot_editor" && islandState !== "discord_call" && !expandedLayerVisible && !bluetoothExpandedLayerVisible && !controlCenterLayerVisible && !notificationCenterLayerVisible && !wallpaperPickerLayerVisible && !themePickerLayerVisible && !applicationLauncherLayerVisible && !clipboardLayerVisible && !settingsAppLayerVisible && !fileShelfLayerVisible && !polkitLayerVisible && !screenSharePickerLayerVisible && !focustimeLayerVisible && (capsuleMouseArea.sideSwipeInteractive ? swipeTransitionProgress >= 0 : (islandState === "lyrics" || ((islandState === "normal" || islandState === "power_menu" || islandState === "notification" || islandState === "screenshot_preview" || islandState === "reload") && swipeTransitionProgress >= 0)))
        readonly property bool expandedLayerVisible: !root.overviewVisible && islandState === "expanded"
        readonly property bool bluetoothExpandedLayerVisible: !root.overviewVisible && islandState === "bluetooth_expanded"
        readonly property bool notificationLayerVisible: !root.overviewVisible && (islandState === "notification" || root.notificationRetracting)
        readonly property bool screenshotPreviewLayerVisible: !root.overviewVisible && (islandState === "screenshot_preview" || root.screenshotPreviewRetracting)
        readonly property bool screenshotSnippingLayerVisible: !root.overviewVisible && islandState === "screenshot_snipping"
        readonly property bool screenshotEditorLayerVisible: !root.overviewVisible && islandState === "screenshot_editor"
        property string screenshotPreviewPath: ""
        property real screenshotAspect: 1.77
        property real screenshotImgWidth: 0
        property real screenshotImgHeight: 0
        readonly property bool controlCenterLayerVisible: !root.overviewVisible && islandState === "control_center"
        readonly property bool powerMenuLayerVisible: !root.overviewVisible && (islandState === "power_menu" || root.powerMenuRetracting)
        readonly property bool notificationCenterLayerVisible: !root.overviewVisible && islandState === "notification_center"
        readonly property bool wallpaperPickerLayerVisible: !root.overviewVisible && islandState === "wallpaper_picker"
        readonly property bool themePickerLayerVisible: !root.overviewVisible && islandState === "theme_picker"
        readonly property bool applicationLauncherLayerVisible: !root.overviewVisible && islandState === "application_launcher"
        readonly property bool clipboardLayerVisible: !root.overviewVisible && islandState === "clipboard"
        readonly property bool settingsAppLayerVisible: !root.overviewVisible && islandState === "settings_app"
        property bool settingsTopNotificationActive: false
        readonly property bool fileShelfLayerVisible: !root.overviewVisible && islandState === "file_shelf"
        readonly property bool polkitLayerVisible: !root.overviewVisible && islandState === "polkit"
        readonly property bool screenSharePickerLayerVisible: !root.overviewVisible && islandState === "screen_share_picker"
        readonly property bool focustimeLayerVisible: !root.overviewVisible && islandState === "focustime"
        property string screenShareFifoPath: ""
        readonly property var activePlayer: mediaController.activePlayer
        readonly property string lyricsDisplayText: mediaController.displayText
        readonly property string currentTrack: mediaController.currentTrack
        readonly property string currentArtist: mediaController.currentArtist
        readonly property string currentArtUrl: mediaController.currentArtUrl
        readonly property real trackProgress: mediaController.trackProgress
        readonly property string timePlayed: mediaController.timePlayed
        readonly property string timeTotal: mediaController.timeTotal
        readonly property bool screenRecordingActive: root.screenRecordingActive
        readonly property var bluetoothDevices: bluetoothConnectionTracker.devices
        readonly property var overviewView: overviewLoader.item && overviewLoader.item.overviewView ? overviewLoader.item.overviewView : null

        function handleConfiguredClickAction(actionName) {
            switch (actionName) {
            case "":
            case "none":
                return ;
            case "player":
            case "toggleExpandedPlayer":
                if (musicFloatingIsland && musicFloatingIsland.hasTrack) {
                    musicFloatingIsland.isExpanded = !musicFloatingIsland.isExpanded;
                    return ;
                }
                if (islandState === "expanded") {
                    autoHideTimer.stop();
                    smartRestoreState();
                }
                return ;
            case "openExpandedPlayer":
                if (musicFloatingIsland && musicFloatingIsland.hasTrack) {
                    musicFloatingIsland.isExpanded = true;
                    return ;
                }
                return ;
            case "closeExpandedPlayer":
                if (musicFloatingIsland)
                    musicFloatingIsland.isExpanded = false;

                if (headphonesFloatingIsland)
                    headphonesFloatingIsland.isExpanded = false;

                if (callFloatingIsland)
                    callFloatingIsland.isExpanded = false;

                if (islandState === "expanded")
                    smartRestoreState();

                return ;
            case "notifications":
            case "toggleNotificationCenter":
                if (islandState === "notification_center")
                    smartRestoreState();
                else
                    showNotificationCenter();
                return ;
            case "openNotificationCenter":
                showNotificationCenter();
                return ;
            case "closeNotificationCenter":
                if (islandState === "notification_center")
                    smartRestoreState();

                return ;
            case "control_center":
            case "toggleControlCenter":
                if (islandState === "control_center")
                    smartRestoreState();
                else
                    showControlCenter();
                return ;
            case "openControlCenter":
                showControlCenter();
                return ;
            case "closeControlCenter":
                if (islandState === "control_center")
                    smartRestoreState();

                return ;
            case "power_menu":
            case "power":
            case "togglePowerMenu":
                if (islandState === "power_menu")
                    root.requestPowerMenuClose();
                else
                    showPowerMenu();
                return ;
            case "openPowerMenu":
                showPowerMenu();
                return ;
            case "closePowerMenu":
                if (islandState === "power_menu")
                    root.requestPowerMenuClose();

                return ;
            case "clipboard":
            case "toggleClipboard":
                if (islandState === "clipboard")
                    smartRestoreState();
                else
                    showClipboard();
                return ;
            case "focustime":
            case "toggleFocusTime":
                if (islandState === "focustime")
                    smartRestoreState();
                else
                    showFocusTime();
                return ;
            case "apps":
            case "toggleApplicationLauncher":
                if (islandState === "application_launcher")
                    smartRestoreState();
                else
                    showApplicationLauncher();
                return ;
            case "files":
            case "toggleFileShelf":
                if (islandState === "file_shelf")
                    smartRestoreState();
                else
                    showFileShelf();
                return ;
            case "master-or-wallpaper":
            case "wallpaper":
            case "toggleWallpaperPicker":
                if (islandState === "wallpaper_picker")
                    smartRestoreState();
                else
                    showWallpaperPicker();
                return ;
            case "overview":
            case "toggleOverview":
                root.toggleOverviewEverywhere();
                return ;
            case "openOverview":
                root.openOverviewEverywhere();
                return ;
            case "closeOverview":
                root.closeOverviewEverywhere();
                return ;
            case "toggleLyrics":
                if (restingState === "lyrics")
                    showTimeCapsule();
                else
                    showLyricsCapsule();
                return ;
            case "showLyrics":
                showLyricsCapsule();
                return ;
            case "showTime":
                showTimeCapsule();
                return ;
            case "toggle_island":
                if (root.autoHideForcedHidden) {
                    root.autoHideForcedHidden = false;
                    root.revealAutoHide("manual");
                } else if (islandState !== "normal" && islandState !== "custom" && islandState !== "lyrics") {
                    smartRestoreState();
                } else {
                    root.autoHideForcedHidden = true;
                }
                return ;
            case "restoreRestingCapsule":
                smartRestoreState();
                return ;
            default:
            }
        }

        function clamp01(value) {
            return Math.max(0, Math.min(1, value));
        }

        function normalizeRestingState(nextState) {
            if (nextState === "lyrics")
                return "lyrics";

            if (nextState === "custom" && hasCustomLeftItems)
                return "custom";

            return "normal";
        }

        function restingStateProgress(nextState) {
            switch (normalizeRestingState(nextState)) {
            case "custom":
                return -1;
            case "lyrics":
                return 1;
            default:
                return 0;
            }
        }

        function restingStateSide(nextState) {
            switch (normalizeRestingState(nextState)) {
            case "custom":
                return "left";
            case "lyrics":
                return "right";
            default:
                return "none";
            }
        }

        function swipeRestProgressForState() {
            switch (islandState) {
            case "custom":
                return -1;
            case "lyrics":
                return 1;
            default:
                return 0;
            }
        }

        function currentTransientOriginSide() {
            switch (islandState) {
            case "custom":
                return "left";
            case "lyrics":
                return "right";
            case "long_capsule":
                return workspaceOriginSide;
            case "split":
                return splitOriginSide;
            default:
                return "none";
            }
        }

        function setOsdProgress(nextProgress, animate) {
            osdProgressAnimationReset.stop();
            osdProgressAnimationEnabled = animate;
            osdProgress = nextProgress;
            if (!animate)
                osdProgressAnimationReset.restart();

        }

        function abortSideTransientMode() {
            sideTransientRestoreTimer.stop();
            workspaceOriginSide = "none";
            splitOriginSide = "none";
        }

        function clearTransientCapsule() {
            setOsdProgress(-1, false);
            osdCustomText = "";
            notificationAppName = "";
            notificationSummary = "";
            notificationBody = "";
            notificationIcon = "";
            notificationIconColor = "#f4f5f7";
            notificationExpanded = false;
            bluetoothExpandedDevice = null;
            discordCallOngoing = false;
        }

        function cleanNotificationText(text) {
            return String(text === undefined || text === null ? "" : text).replace(/<[^>]*>/g, " ").replace(/&nbsp;/g, " ").replace(/&amp;/g, "&").replace(/&quot;/g, "\"").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/\s+/g, " ").trim();
        }

        function prepareRestingCapsuleGeometry() {
            if (restingState === "custom")
                syncCustomCapsuleWidth();

            if (restingState === "lyrics")
                syncLyricsCapsuleWidth();

        }

        function applyRestingVisuals() {
            prepareRestingCapsuleGeometry();
            swipeTransitionProgress = restingStateProgress(restingState);
        }

        function sideSwipeRestProgressForProgress(progressValue) {
            if (progressValue <= -0.5)
                return -1;

            if (progressValue >= 0.5)
                return 1;

            return 0;
        }

        function sideSwipeRestWidthForProgress(progressValue) {
            if (progressValue <= -0.5)
                return customCapsuleWidth;

            if (progressValue >= 0.5)
                return lyricsCapsuleWidth;

            return root.effectiveIslandWidth;
        }

        function customSideSwipeDragDistance() {
            const view = customSwipeLoader.item;
            if (view && view.dragDistance > 0)
                return view.dragDistance;

            return Math.max(root.effectiveIslandWidth, customCapsuleWidth + 4);
        }

        function lyricsSideSwipeDragDistance() {
            const view = lyricsSwipeLoader.item;
            if (view && view.dragDistance > 0)
                return view.dragDistance;

            return Math.max(root.effectiveIslandWidth, lyricsCapsuleWidth + 2);
        }

        function sideSwipeDragDistanceForDirection(direction) {
            if (direction === "left")
                return customSideSwipeDragDistance();

            if (direction === "right")
                return lyricsSideSwipeDragDistance();

            return root.effectiveIslandWidth;
        }

        function advanceSideSwipeProgress(currentProgress, deltaX) {
            const minProgress = hasCustomLeftItems ? -1 : 0;
            let nextProgress = Math.max(minProgress, Math.min(1, currentProgress));
            let remainingDelta = deltaX;
            if (remainingDelta > 0) {
                if (nextProgress < 0) {
                    const leftDistance = Math.max(1, sideSwipeDragDistanceForDirection("left"));
                    const progressToCenter = Math.min(-nextProgress, remainingDelta / leftDistance);
                    nextProgress += progressToCenter;
                    remainingDelta -= progressToCenter * leftDistance;
                }
                if (remainingDelta > 0 && nextProgress < 1) {
                    const rightDistance = Math.max(1, sideSwipeDragDistanceForDirection("right"));
                    nextProgress = Math.min(1, nextProgress + remainingDelta / rightDistance);
                }
            } else if (remainingDelta < 0) {
                if (nextProgress > 0) {
                    const rightDistance = Math.max(1, sideSwipeDragDistanceForDirection("right"));
                    const progressToCenter = Math.min(nextProgress, -remainingDelta / rightDistance);
                    nextProgress -= progressToCenter;
                    remainingDelta += progressToCenter * rightDistance;
                }
                if (remainingDelta < 0 && nextProgress > minProgress) {
                    const leftDistance = Math.max(1, sideSwipeDragDistanceForDirection("left"));
                    nextProgress = Math.max(minProgress, nextProgress + remainingDelta / leftDistance);
                }
            }
            return Math.max(minProgress, Math.min(1, nextProgress));
        }

        function resolveSideSwipeSettle(startProgress, finalProgress) {
            let settleAction = "";
            let settleProgress = sideSwipeRestProgressForProgress(startProgress);
            let settleWidth = sideSwipeRestWidthForProgress(startProgress);
            if (finalProgress >= 0.56) {
                settleAction = "lyrics";
                settleProgress = 1;
                settleWidth = lyricsCapsuleWidth;
            } else if (hasCustomLeftItems && finalProgress <= -0.56) {
                settleAction = "custom";
                settleProgress = -1;
                settleWidth = customCapsuleWidth;
            } else if (startProgress <= -0.5) {
                if (finalProgress >= -0.44) {
                    settleAction = "time";
                    settleProgress = 0;
                    settleWidth = root.effectiveIslandWidth;
                }
            } else if (startProgress >= 0.5) {
                if (finalProgress <= 0.44) {
                    settleAction = "time";
                    settleProgress = 0;
                    settleWidth = root.effectiveIslandWidth;
                }
            } else {
                settleAction = "time";
                settleProgress = 0;
                settleWidth = root.effectiveIslandWidth;
            }
            return {
                "action": settleAction,
                "progress": settleProgress,
                "width": settleWidth
            };
        }

        function beginSideSwipeSettle(targetWidth) {
            sideSwipeSettling = true;
            mainCapsule.displayedWidth = targetWidth;
            sideSwipeSettleReset.restart();
        }

        function cancelSideSwipeSettle() {
            sideSwipeSettleReset.stop();
            sideSwipeSettling = false;
        }

        function finishSideSwipeSettle() {
            sideSwipeSettling = false;
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
        }

        function restartAutoHideTimer(duration) {
            autoHideTimer.interval = duration === undefined ? defaultAutoHideInterval : duration;
            autoHideTimer.restart();
        }

        function stopAutoHideTimer() {
            autoHideTimer.stop();
            autoHideTimer.interval = defaultAutoHideInterval;
        }

        function requestExpandedPlayerKeyboardFocus() {
            const shouldGrabFocus = !expandedPlayerKeyboardFocusRequested;
            expandedPlayerKeyboardFocusRequested = true;
            if (shouldGrabFocus)
                expandedPlayerFocusTimer.restart();

        }

        function releaseExpandedPlayerKeyboardFocus() {
            expandedPlayerKeyboardFocusRequested = false;
        }

        function clampTimerInput(value, minValue, maxValue) {
            const parsed = parseInt(value, 10);
            if (isNaN(parsed))
                return minValue;

            return Math.max(minValue, Math.min(maxValue, parsed));
        }

        function syncTimerDuration(hours, minutes) {
            cancelTimerCompletionAnimation();
            timerSelectedHours = clampTimerInput(hours, 0, 23);
            timerSelectedMinutes = clampTimerInput(minutes, 0, 59);
            timerTotalSeconds = timerSelectedHours * 3600 + timerSelectedMinutes * 60;
            timerRemainingSeconds = 0;
            timerRunning = false;
            timerActive = false;
        }

        function toggleTimer(hours, minutes) {
            if (timerCompletionAnimating)
                cancelTimerCompletionAnimation();

            if (timerRunning) {
                timerRunning = false;
                return ;
            }
            if (!timerActive || timerRemainingSeconds <= 0) {
                syncTimerDuration(hours, minutes);
                timerRemainingSeconds = timerTotalSeconds;
                timerActive = timerRemainingSeconds > 0;
            }
            if (timerRemainingSeconds > 0)
                timerRunning = true;

        }

        function resetTimer() {
            cancelTimerCompletionAnimation();
            timerRemainingSeconds = 0;
            timerRunning = false;
            timerActive = false;
        }

        function startTimerCompletionAnimation() {
            timerCompletionPulse = 0;
            timerCompletionFlash = 0;
            timerCompletionAnimating = true;
        }

        function cancelTimerCompletionAnimation() {
            timerCompletionAnimating = false;
            timerCompletionPulse = 0;
            timerCompletionFlash = 0;
        }

        function showExpandedTimerPage() {
            openTimerPageWhenExpanded = true;
            showExpandedPlayer(false);
            if (expandedPlayerLoader.item && expandedPlayerLoader.item.openTimerPage) {
                expandedPlayerLoader.item.openTimerPage();
                openTimerPageWhenExpanded = false;
            }
        }

        function showTransientCapsule(icon, progress, customText) {
            if (progress === undefined)
                progress = -1;

            if (customText === undefined)
                customText = "";

            if (root.autoHideSuppressesTransientReveal)
                return ;

            if (blocksTransientSplit)
                return ;

            const nextProgress = progress >= 0 ? progress : -1;
            const animateProgress = islandState === "split" && osdProgress >= 0 && nextProgress >= 0;
            abortSideTransientMode();
            splitIcon = icon;
            osdCustomText = customText;
            setOsdProgress(nextProgress, animateProgress);
            splitOriginSide = "none";
            islandState = "split";
            swipeTransitionProgress = 0;
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            restartAutoHideTimer();
        }

        function showNotificationCapsule(appName, summary, body, icon, customColor) {
            console.log("[DynamicIsland] showNotificationCapsule called! appName:", appName, "summary:", summary, "body:", body, "islandState:", islandState, "overviewVisible:", root.overviewVisible);
            const cleanedAppName = cleanNotificationText(appName);
            const cleanedSummary = cleanNotificationText(summary);
            const cleanedBody = cleanNotificationText(body);
            const resolvedSummary = cleanedSummary !== "" ? cleanedSummary : (cleanedBody !== "" ? cleanedBody : "New notification");
            if (root.overviewVisible || islandState === "control_center" || islandState === "expanded" || islandState === "file_shelf" || islandState === "polkit") {
                if (notificationHistoryModel) {
                    let duplicate = false;
                    if (notificationHistoryModel.count > 0) {
                        const first = notificationHistoryModel.get(0);
                        if (first && (first.summary === resolvedSummary || (cleanedBody !== "" && first.body === cleanedBody)))
                            duplicate = true;

                    }
                    if (!duplicate) {
                        notificationHistoryModel.insert(0, {
                            "appName": cleanedAppName !== "" ? cleanedAppName : "Notification",
                            "summary": resolvedSummary,
                            "body": cleanedSummary !== "" ? cleanedBody : "",
                            "timestamp": new Date()
                        });
                        if (notificationHistoryModel.count > 50)
                            notificationHistoryModel.remove(50, notificationHistoryModel.count - 50);

                    }
                }
                return ;
            }
            if (islandState === "settings_app") {
                const floatingExpanded = (musicFloatingIsland && musicFloatingIsland.isExpanded) || (headphonesFloatingIsland && headphonesFloatingIsland.isExpanded);
                if (floatingExpanded) {
                    // Responsive convergence: suppressed when media or headphones card is expanded
                    if (notificationHistoryModel)
                        notificationHistoryModel.insert(0, {
                        "appName": cleanedAppName !== "" ? cleanedAppName : "Notification",
                        "summary": resolvedSummary,
                        "body": cleanedSummary !== "" ? cleanedBody : "",
                        "timestamp": new Date()
                    });

                    return ;
                }
                notificationAppName = cleanedAppName !== "" ? cleanedAppName : "Notification";
                notificationSummary = resolvedSummary;
                notificationBody = cleanedSummary !== "" ? cleanedBody : "";
                notificationIcon = (icon !== undefined && icon !== null) ? String(icon) : "";
                notificationIconColor = customColor ? customColor : (notificationAppName === "Wi-Fi" ? "#ff9f0a" : "#f4f5f7");
                settingsTopNotificationActive = true;
                settingsTopNotificationTimer.restart();
                if (notificationHistoryModel) {
                    notificationHistoryModel.insert(0, {
                        "appName": cleanedAppName !== "" ? cleanedAppName : "Notification",
                        "summary": resolvedSummary,
                        "body": cleanedSummary !== "" ? cleanedBody : "",
                        "timestamp": new Date()
                    });
                    if (notificationHistoryModel.count > 50)
                        notificationHistoryModel.remove(50, notificationHistoryModel.count - 50);

                }
                return ;
            }
            abortSideTransientMode();
            clearTransientCapsule();
            notificationAppName = cleanedAppName !== "" ? cleanedAppName : "Notification";
            notificationSummary = resolvedSummary;
            notificationBody = cleanedSummary !== "" ? cleanedBody : "";
            notificationIcon = (icon !== undefined && icon !== null) ? String(icon) : "";
            notificationIconColor = customColor ? customColor : (notificationAppName === "Wi-Fi" ? "#ff9f0a" : "#f4f5f7");
            notificationExpanded = false;
            const rawIcon = String(notificationIcon || "").trim();
            const rawBody = String(notificationBody || "").trim();
            const rawSumm = String(notificationSummary || "").trim();
            const isImgIcon = (rawIcon.startsWith("/") || rawIcon.startsWith("file://")) && (rawIcon.endsWith(".png") || rawIcon.endsWith(".jpg") || rawIcon.endsWith(".jpeg") || rawIcon.endsWith(".webp"));
            const matchImg = String(rawBody + " " + rawSumm).match(/(?:\/[^\s\n\r"']+\.(?:png|jpg|jpeg|webp))/);
            if (isImgIcon)
                screenshotPreviewPath = rawIcon.replace(/^file:\/\//, "");
            else if (matchImg && matchImg[0])
                screenshotPreviewPath = matchImg[0];
            else if (notificationAppName.toLowerCase().indexOf("screenshot") === -1)
                screenshotPreviewPath = "";
            const isScrn = screenshotPreviewPath !== "" || notificationAppName.toLowerCase().indexOf("screenshot") !== -1;
            islandState = isScrn ? "screenshot_preview" : "notification";
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            root.showAutoHiddenIsland("state");
            restartAutoHideTimer(isScrn ? 7500 : notificationAutoHideInterval);
            // Store in notification history
            if (notificationHistoryModel) {
                let duplicate = false;
                if (notificationHistoryModel.count > 0) {
                    const first = notificationHistoryModel.get(0);
                    if (first && (first.summary === resolvedSummary || (cleanedBody !== "" && first.body === cleanedBody)))
                        duplicate = true;

                }
                if (!duplicate) {
                    notificationHistoryModel.insert(0, {
                        "appName": cleanedAppName !== "" ? cleanedAppName : "Notification",
                        "summary": resolvedSummary,
                        "body": cleanedSummary !== "" ? cleanedBody : "",
                        "timestamp": new Date()
                    });
                    if (notificationHistoryModel.count > 50)
                        notificationHistoryModel.remove(50, notificationHistoryModel.count - 50);

                }
            }
        }

        function recordScreenshotNotification(filePath, summaryText) {
            if (notificationHistoryModel) {
                const fileName = (filePath && filePath !== "") ? filePath.split("/").pop() : "Screenshot";
                const summary = summaryText || I18n.tr("Screenshot catturato");
                const body = fileName + " • " + I18n.tr("Copiato negli appunti");
                if (notificationHistoryModel.count > 0) {
                    const first = notificationHistoryModel.get(0);
                    if (first && (first.appName === "Screenshot" || String(first.summary).indexOf("Screenshot") !== -1)) {
                        if (first.body && (first.body === body || first.body.indexOf(fileName) !== -1))
                            return ;

                    }
                }
                notificationHistoryModel.insert(0, {
                    "appName": "Screenshot",
                    "summary": summary,
                    "body": body,
                    "timestamp": new Date()
                });
                if (notificationHistoryModel.count > 50)
                    notificationHistoryModel.remove(50, notificationHistoryModel.count - 50);

            }
        }

        function showScreenshotPreviewCapsule(filePath) {
            root.screenshotImageLanded = true;
            screenshotPreviewPath = filePath || "";
            const fileName = (filePath && filePath !== "") ? filePath.split("/").pop() : "";
            const bodyText = fileName !== "" ? (fileName + " • " + I18n.tr("Copiato negli appunti")) : I18n.tr("Copiato negli appunti");
            showNotificationCapsule("Screenshot", I18n.tr("Screenshot catturato"), bodyText, filePath, "#ff9f0a");
        }

        function showScreenshotSnippingCapsule() {
            abortSideTransientMode();
            clearTransientCapsule();
            workspaceOriginSide = "none";
            splitOriginSide = "none";
            swipeTransitionProgress = 0;
            autoHideTimer.stop();
            islandState = "screenshot_snipping";
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            root.showAutoHiddenIsland("state");
        }

        function openScreenshotInSatty(filePath) {
            const p = (filePath && filePath !== "") ? filePath : screenshotPreviewPath;
            if (p !== "") {
                const cmd = `satty --filename '${p}' --copy-command wl-copy --output-filename '${p}'`;
                Quickshell.execDetached(["bash", "-c", cmd]);
            }
            smartRestoreState();
        }

        function showScreenshotEditorCapsule(filePath) {
            abortSideTransientMode();
            clearTransientCapsule();
            workspaceOriginSide = "none";
            splitOriginSide = "none";
            swipeTransitionProgress = 0;
            autoHideTimer.stop();
            const hadDifferentPath = filePath && filePath !== "" && filePath !== screenshotPreviewPath;
            if (filePath && filePath !== "")
                screenshotPreviewPath = filePath;

            islandState = "screenshot_editor";
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            root.showAutoHiddenIsland("state");
            if (hadDifferentPath)
                recordScreenshotNotification(filePath, "Screenshot catturato");

        }

        function updateScreenshotAspect(w, h) {
            if (w > 0 && h > 0) {
                screenshotImgWidth = w;
                screenshotImgHeight = h;
                screenshotAspect = Math.max(0.4, Math.min(6, w / h));
                if (islandState === "screenshot_preview" || islandState === "screenshot_editor" || islandState === "notification")
                    mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;

            }
        }

        function showReloadCapsule(failed, errorString) {
            if (!failed && (root.overviewVisible || islandState === "control_center" || islandState === "notification" || islandState === "discord_call" || islandState === "application_launcher" || islandState === "clipboard" || islandState === "settings_app" || islandState === "wallpaper_picker" || islandState === "file_shelf" || islandState === "polkit" || islandState === "screen_share_picker" || islandState === "power_menu" || islandState === "expanded" || islandState === "bluetooth_expanded" || islandState === "focustime"))
                return ;

            abortSideTransientMode();
            clearTransientCapsule();
            workspaceOriginSide = "none";
            splitOriginSide = "none";
            swipeTransitionProgress = 0;
            reloadFailed = failed;
            reloadErrorString = errorString || "";
            islandState = "reload";
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            root.showAutoHiddenIsland("state");
            restartAutoHideTimer(failed ? 9000 : 4000);
        }

        function showChargingCapsule(capacity, isCharging) {
            if (!hasBattery || root.overviewVisible || islandState === "control_center" || islandState === "notification" || islandState === "discord_call" || islandState === "application_launcher" || islandState === "clipboard" || islandState === "settings_app" || islandState === "wallpaper_picker" || islandState === "file_shelf" || islandState === "polkit" || islandState === "screen_share_picker" || islandState === "power_menu" || islandState === "expanded" || islandState === "bluetooth_expanded" || islandState === "focustime")
                return ;

            abortSideTransientMode();
            clearTransientCapsule();
            workspaceOriginSide = "none";
            splitOriginSide = "none";
            swipeTransitionProgress = 0;
            batteryAlertMode = "charging";
            batteryAlertCapacity = (capacity !== undefined && capacity > 0) ? capacity : batteryCapacity;
            islandState = "charging";
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            root.showAutoHiddenIsland("state");
            restartAutoHideTimer(3500);
        }

        function showLowBatteryCapsule(capacity) {
            if (!hasBattery || root.overviewVisible || islandState === "control_center" || islandState === "notification" || islandState === "discord_call" || islandState === "application_launcher" || islandState === "clipboard" || islandState === "settings_app" || islandState === "wallpaper_picker" || islandState === "file_shelf" || islandState === "polkit" || islandState === "screen_share_picker" || islandState === "power_menu" || islandState === "expanded" || islandState === "bluetooth_expanded" || islandState === "focustime")
                return ;

            abortSideTransientMode();
            clearTransientCapsule();
            workspaceOriginSide = "none";
            splitOriginSide = "none";
            swipeTransitionProgress = 0;
            batteryAlertMode = "low_battery";
            batteryAlertCapacity = (capacity !== undefined && capacity > 0) ? capacity : batteryCapacity;
            islandState = "charging";
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            root.showAutoHiddenIsland("state");
            restartAutoHideTimer(4200);
        }

        function showSilentRingCapsule(isMuted) {
            if (root.overviewVisible || islandState === "control_center" || islandState === "notification" || islandState === "discord_call" || islandState === "application_launcher" || islandState === "clipboard" || islandState === "settings_app" || islandState === "wallpaper_picker" || islandState === "file_shelf" || islandState === "polkit" || islandState === "screen_share_picker" || islandState === "power_menu" || islandState === "expanded" || islandState === "bluetooth_expanded" || islandState === "focustime")
                return ;

            abortSideTransientMode();
            clearTransientCapsule();
            workspaceOriginSide = "none";
            splitOriginSide = "none";
            swipeTransitionProgress = 0;
            silentRingIsMuted = isMuted;
            islandState = "silent_ring";
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            root.showAutoHiddenIsland("state");
            restartAutoHideTimer(2600);
        }

        function showDiscordCallCapsule(callerName, subtitle, avatarUrl) {
            if (root.overviewVisible || islandState === "polkit")
                return ;

            discordCallerName = callerName || "Discord Call";
            discordCallSubtitle = subtitle || I18n.tr("Chiamata in arrivo...");
            discordCallAvatarUrl = avatarUrl || "";
            discordCallOngoing = false;
            discordCallActive = true;
            if (islandState !== "discord_call") {
                abortSideTransientMode();
                clearTransientCapsule();
                islandState = "discord_call";
                mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
                root.showAutoHiddenIsland("state");
                stopAutoHideTimer();
            }
        }

        function closeDiscordCallCapsule() {
            discordCallActive = false;
            discordCallOngoing = false;
            discordCallAvatarUrl = "";
            if (islandState === "discord_call")
                smartRestoreState();

        }

        function toggleNotificationExpansionIfNeeded() {
            if (islandState !== "notification" || !notificationLoader.item || !notificationLoader.item.hasOverflowContent)
                return false;

            if (notificationExpanded) {
                smartRestoreState();
                return true;
            }
            notificationExpanded = true;
            stopAutoHideTimer();
            return true;
        }

        function suppressCapsuleClick(cancelPreparedOverview) {
            if (cancelPreparedOverview === undefined)
                cancelPreparedOverview = false;

            if (cancelPreparedOverview && capsuleMouseArea.preparedOverviewOnPress) {
                root.cancelPreparedOverviewEverywhere();
                capsuleMouseArea.preparedOverviewOnPress = false;
            }
            capsuleMouseArea.suppressNextClick = true;
            swipeSuppressReset.restart();
        }

        function restoreRestingCapsule(forceImmediate) {
            if (forceImmediate === undefined)
                forceImmediate = false;

            const normalizedRestingState = normalizeRestingState(restingState);
            const targetSide = restingStateSide(normalizedRestingState);
            const shouldAnimateToSide = targetSide !== "none" && ((islandState === "long_capsule" && workspaceOriginSide === targetSide) || (islandState === "split" && splitOriginSide === targetSide));
            if (!forceImmediate && shouldAnimateToSide) {
                expandedByPlayerAutoOpen = false;
                prepareRestingCapsuleGeometry();
                swipeTransitionProgress = restingStateProgress(normalizedRestingState);
                stopAutoHideTimer();
                sideTransientRestoreTimer.restart();
                return ;
            }
            abortSideTransientMode();
            prepareRestingCapsuleGeometry();
            islandState = normalizedRestingState;
            clearTransientCapsule();
            applyRestingVisuals();
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            expandedByPlayerAutoOpen = false;
            stopAutoHideTimer();
        }

        function setRestingState(nextState) {
            restingState = normalizeRestingState(nextState);
        }

        function smartRestoreState(forceImmediate) {
            try {
                if (!forceImmediate) {
                    if (islandState === "reload" && !root.reloadRetracting) {
                        root.requestReloadClose();
                        return ;
                    }
                    if (islandState === "notification" && !root.notificationRetracting) {
                        root.requestNotificationClose();
                        return ;
                    }
                    if (islandState === "screenshot_preview" && !root.screenshotPreviewRetracting) {
                        root.requestScreenshotPreviewClose();
                        return ;
                    }
                    if (islandState === "power_menu" && !root.powerMenuRetracting) {
                        root.requestPowerMenuClose();
                        return ;
                    }
                }
                if (screenShareFifoPath !== "") {
                    Quickshell.execDetached(["bash", "-c", "echo 'cancel' > '" + screenShareFifoPath + "'"]);
                    screenShareFifoPath = "";
                }
                hoverCollapseDelayTimer.stop();
                controlCenterAutoCollapseTimer.stop();
                islandHadPointer = false;
                controlCenterHadPointer = false;
                pendingPowerView = false;
                root.closeAllConnectivityDetails();
                restoreRestingCapsule();
                if (controlCenterLoader.item)
                    controlCenterLoader.item.powerViewActive = false;

            } catch (err) {
                console.log("[DynamicIsland] Error in smartRestoreState:", err);
                restoreRestingCapsule(true);
            }
        }

        function showRestingCapsule(nextState) {
            setRestingState(nextState);
            restoreRestingCapsule();
            stopAutoHideTimer();
        }

        function showExpandedPlayer(autoOpened) {
            cancelSideSwipeSettle();
            abortSideTransientMode();
            clearTransientCapsule();
            islandState = "expanded";
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            root.showAutoHiddenIsland("state");
            expandedByPlayerAutoOpen = autoOpened;
            if (autoOpened)
                restartAutoHideTimer();
            else
                stopAutoHideTimer();
        }

        function showBluetoothExpanded(device) {
            if (!device || root.overviewVisible || islandState === "control_center" || islandState === "notification" || islandState === "file_shelf")
                return ;

            cancelSideSwipeSettle();
            abortSideTransientMode();
            clearTransientCapsule();
            bluetoothExpandedDevice = device;
            islandState = "bluetooth_expanded";
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            expandedByPlayerAutoOpen = false;
            restartAutoHideTimer(bluetoothExpandedAutoHideInterval);
        }

        function showPowerMenu() {
            cancelSideSwipeSettle();
            abortSideTransientMode();
            clearTransientCapsule();
            islandState = "power_menu";
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            stopAutoHideTimer();
            root.focusPowerMenu();
        }

        function showControlCenter() {
            root.controlCenterMounted = true;
            cancelSideSwipeSettle();
            abortSideTransientMode();
            clearTransientCapsule();
            controlCenterAutoCollapseTimer.stop();
            islandState = "control_center";
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            stopAutoHideTimer();
        }

        function showNotificationCenter() {
            cancelSideSwipeSettle();
            abortSideTransientMode();
            clearTransientCapsule();
            islandState = "notification_center";
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            stopAutoHideTimer();
        }

        function showWallpaperPicker() {
            cancelSideSwipeSettle();
            abortSideTransientMode();
            clearTransientCapsule();
            islandState = "wallpaper_picker";
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            stopAutoHideTimer();
        }

        function showThemePicker() {
            cancelSideSwipeSettle();
            abortSideTransientMode();
            clearTransientCapsule();
            islandState = "theme_picker";
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            stopAutoHideTimer();
        }

        function showApplicationLauncher() {
            cancelSideSwipeSettle();
            abortSideTransientMode();
            clearTransientCapsule();
            islandState = "application_launcher";
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            stopAutoHideTimer();
        }

        function showClipboard() {
            cancelSideSwipeSettle();
            abortSideTransientMode();
            clearTransientCapsule();
            islandState = "clipboard";
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            stopAutoHideTimer();
        }

        function showFocusTime() {
            cancelSideSwipeSettle();
            abortSideTransientMode();
            clearTransientCapsule();
            islandState = "focustime";
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            stopAutoHideTimer();
        }

        function toggleFocusTime() {
            if (islandState === "focustime")
                smartRestoreState();
            else
                showFocusTime();
        }

        function showSettingsApp() {
            if (root.shellRootController && root.shellRootController.openSettingsAppWindow) {
                root.shellRootController.openSettingsAppWindow();
                return ;
            }
            cancelSideSwipeSettle();
            abortSideTransientMode();
            clearTransientCapsule();
            settingsTopNotificationActive = false;
            settingsTopNotificationTimer.stop();
            islandState = "settings_app";
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            stopAutoHideTimer();
        }

        function showFileShelf(manuallyOpened) {
            const manual = manuallyOpened === true;
            if (islandState === "file_shelf") {
                if (manual)
                    fileShelfOpenedManually = true;

                return ;
            }
            cancelSideSwipeSettle();
            abortSideTransientMode();
            clearTransientCapsule();
            fileShelfOpenedManually = manual;
            islandState = "file_shelf";
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            stopAutoHideTimer();
        }

        function closeAutoOpenedFileShelf() {
            if (islandState === "file_shelf" && !fileShelfOpenedManually)
                smartRestoreState();

        }

        function showPolkitPrompt() {
            polkitSuccessMorph = false;
            cancelSideSwipeSettle();
            abortSideTransientMode();
            clearTransientCapsule();
            islandState = "polkit";
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            stopAutoHideTimer();
            root.showAutoHiddenIsland("state");
            root.focusPolkit();
        }

        function closePolkitPrompt() {
            polkitSuccessMorph = false;
            if (islandState === "polkit")
                smartRestoreState();

        }

        function showScreenSharePicker(fifoPath) {
            cancelSideSwipeSettle();
            abortSideTransientMode();
            clearTransientCapsule();
            screenShareFifoPath = fifoPath || "";
            islandState = "screen_share_picker";
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            stopAutoHideTimer();
            root.showAutoHiddenIsland("state");
            root.focusScreenSharePicker();
        }

        function closeScreenSharePicker() {
            if (islandState === "screen_share_picker")
                smartRestoreState();

        }

        function showCustomCapsule() {
            if (!hasCustomLeftItems) {
                showTimeCapsule();
                return ;
            }
            systemState.refreshMissingValues();
            showRestingCapsule("custom");
        }

        function showLyricsCapsule() {
            showRestingCapsule("lyrics");
        }

        function toggleLyricsMode() {
            if (restingState === "lyrics")
                showRestingCapsule("normal");
            else
                showRestingCapsule("lyrics");
        }

        function showTimeCapsule() {
            showRestingCapsule("normal");
        }

        function showWorkspaceCapsule(wsId) {
            currentWs = wsId;
            if (root.dynamicConfig && root.dynamicConfig.enableWorkspacePill !== false)
                return ;

            if (currentWs === wsId && islandState === "long_capsule")
                return ;

            if (root.autoHideSuppressesTransientReveal)
                return ;

            if (islandState === "control_center" || islandState === "notification" || islandState === "discord_call" || islandState === "application_launcher" || islandState === "clipboard" || islandState === "settings_app" || islandState === "wallpaper_picker" || islandState === "file_shelf" || islandState === "polkit" || islandState === "screen_share_picker" || islandState === "power_menu" || islandState === "expanded" || islandState === "bluetooth_expanded" || islandState === "focustime")
                return ;

            clearTransientCapsule();
            sideTransientRestoreTimer.stop();
            workspaceOriginSide = "none";
            splitOriginSide = "none";
            islandState = "long_capsule";
            swipeTransitionProgress = 0;
            mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
            restartAutoHideTimer();
        }

        function syncCustomCapsuleWidth() {
            const view = customSwipeLoader.item;
            if (!view)
                return ;

            const screenW = root.screen ? root.screen.width : (root.width > 300 ? root.width : 1920);
            customCapsuleWidth = Math.max(220, Math.min(screenW - 48, view.preferredWidth));
        }

        function syncLyricsCapsuleWidth() {
            const view = lyricsSwipeLoader.item;
            if (!view)
                return ;

            const screenW = root.screen ? root.screen.width : (root.width > 300 ? root.width : 1920);
            lyricsCapsuleWidth = Math.max(220, Math.min(screenW - 48, view.preferredWidth));
        }

        z: 10
        anchors.fill: parent
        focus: root.screenshotSnippingActive || screenshotEditorLayerVisible || controlCenterLayerVisible || wallpaperPickerLayerVisible || themePickerLayerVisible || applicationLauncherLayerVisible || clipboardLayerVisible || settingsAppLayerVisible || fileShelfLayerVisible || polkitLayerVisible || expandedPlayerKeyboardFocusRequested || (root.monitorFocused && (root.overviewVisible || root.connectivityPromptActive))
        onIslandPointerInsideChanged: {
            if (islandPointerInside) {
                islandHadPointer = true;
                hoverCollapseDelayTimer.stop();
                controlCenterAutoCollapseTimer.stop();
            } else if (islandHadPointer) {
                if (islandState !== "normal" && islandState !== "custom" && islandState !== "lyrics" && islandState !== "settings_app" && islandState !== "screenshot_editor" && islandState !== "screenshot_snipping" && islandState !== "screenshot_preview")
                    hoverCollapseDelayTimer.restart();

            }
        }
        onControlCenterPointerInsideChanged: {
            if (islandState === "control_center") {
                if (controlCenterPointerInside) {
                    controlCenterHadPointer = true;
                    controlCenterAutoCollapseTimer.stop();
                } else if (controlCenterHadPointer) {
                    controlCenterAutoCollapseTimer.restart();
                }
            }
        }
        onIslandStateChanged: {
            console.log("[DynamicIsland] islandState changed to:", islandState, "hoverExpandedActive:", islandContainer.hoverExpandedActive, "pointerInside:", islandContainer.islandPointerInside);
            hoverCollapseDelayTimer.stop();
            controlCenterAutoCollapseTimer.stop();
            islandHadPointer = islandPointerInside;
            if (islandState === "control_center")
                controlCenterHadPointer = controlCenterPointerInside;
            else
                controlCenterHadPointer = false;
        }
        onExpandedLayerVisibleChanged: {
            if (expandedLayerVisible)
                requestExpandedPlayerKeyboardFocus();
            else
                expandedPlayerKeyboardFocusRequested = false;
        }
        onControlCenterLayerVisibleChanged: {
            if (!controlCenterLayerVisible) {
                if (controlCenterLoader.item)
                    controlCenterLoader.item.closeConnectivityPanels();
                else
                    root.closeAllConnectivityDetails();
                if (trayFloatingIsland)
                    trayFloatingIsland.closeMenu();

            }
        }
        onFileShelfLayerVisibleChanged: {
            if (!fileShelfLayerVisible)
                fileShelfOpenedManually = false;

        }
        onCustomLeftItemsChanged: {
            if (restingState === "custom" && !hasCustomLeftItems) {
                restingState = "normal";
                if (islandState === "custom" || (islandState === "split" && splitOriginSide === "left") || (islandState === "long_capsule" && workspaceOriginSide === "left"))
                    restoreRestingCapsule(true);
                else
                    applyRestingVisuals();
            } else if (restingState === "custom") {
                syncCustomCapsuleWidth();
            }
        }
        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_Escape) {
                if (root.screenshotSnippingActive) {
                    root.cancelScreenshotSnipping();
                    event.accepted = true;
                    return ;
                }
                if (root.overviewVisible) {
                    root.closeOverviewEverywhere();
                    event.accepted = true;
                    return ;
                }
                if (islandContainer.islandState === "focustime" && focustimeLoader.item && focustimeLoader.item.handleEscapeKey) {
                    if (focustimeLoader.item.handleEscapeKey()) {
                        event.accepted = true;
                        return ;
                    }
                }
                if (islandContainer.islandState !== "normal") {
                    islandContainer.smartRestoreState();
                    event.accepted = true;
                    return ;
                }
            }
            if (!root.overviewVisible)
                return ;

            const view = islandContainer.overviewView;
            if (event.key === Qt.Key_H) {
                if (view)
                    view.focusAdjacentWorkspace(0, -1);

                event.accepted = true;
            } else if (event.key === Qt.Key_J) {
                if (view)
                    view.focusAdjacentWorkspace(1, 0);

                event.accepted = true;
            } else if (event.key === Qt.Key_K) {
                if (view)
                    view.focusAdjacentWorkspace(-1, 0);

                event.accepted = true;
            } else if (event.key === Qt.Key_L) {
                if (view)
                    view.focusAdjacentWorkspace(0, 1);

                event.accepted = true;
            } else if ((event.key === Qt.Key_Tab && (event.modifiers & Qt.ShiftModifier)) || event.key === Qt.Key_Backtab) {
                if (root.hyprlandIntegration)
                    root.hyprlandIntegration.focusWorkspace("r-1");

                event.accepted = true;
            } else if (event.key === Qt.Key_Tab) {
                if (root.hyprlandIntegration)
                    root.hyprlandIntegration.focusWorkspace("r+1");

                event.accepted = true;
            }
        }
        onCurrentTrackChanged: {
            const disableAutoExpand = (dynamicConfig && dynamicConfig.disableAutoExpandOnTrackChange !== undefined) ? dynamicConfig.disableAutoExpandOnTrackChange : ((localUserConfigFile.parsedData && localUserConfigFile.parsedData.disableAutoExpandOnTrackChange !== undefined) ? Boolean(localUserConfigFile.parsedData.disableAutoExpandOnTrackChange) : (userConfig.disableAutoExpandOnTrackChange !== undefined ? Boolean(userConfig.disableAutoExpandOnTrackChange) : true));
            if (disableAutoExpand)
                return ;

            if (musicFloatingIsland)
                return ;

            if (currentTrack !== "" && islandState !== "control_center" && islandState !== "notification" && islandState !== "bluetooth_expanded" && islandState !== "file_shelf") {
                if (root.autoHideSuppressesTransientReveal)
                    return ;

                if (islandState === "expanded" && !expandedByPlayerAutoOpen)
                    return ;

                showExpandedPlayer(true);
            }
        }

        IslandMprisController {
            id: mediaController

            expanded: islandContainer.islandState === "expanded" || (musicFloatingIsland && musicFloatingIsland.hasTrack)
            clientId: "island-mpris-" + root.screenOutputName
        }

        BluetoothConnectionTracker {
            id: bluetoothConnectionTracker

            onAdapterChanged: islandContainer.bluetoothExpandedDevice = null
            onNewConnection: function(device) {
                islandContainer.showBluetoothExpanded(device);
            }
        }

        WifiConnectionTracker {
            id: wifiConnectionTracker

            onWifiDisconnected: function(ssid) {
                islandContainer.showNotificationCapsule("Wi-Fi", I18n.tr("Wi-Fi disconnesso"), ssid ? (I18n.tr("da") + " " + ssid) : "", "", "#ff9f0a");
            }
        }

        IslandSystemState {
            id: systemState

            configuredLeftSwipeItems: userConfig.dynamicIslandLeftSwipeItems
            timeText: timeObj.currentTime
            dateText: timeObj.currentDateLabel
            currentTrack: islandContainer.currentTrack
            currentArtUrl: islandContainer.currentArtUrl
            currentWorkspace: islandContainer.currentWs
            customSwipeActive: customSwipeLoader.active
            lyricsCavaActive: islandContainer.lyricsSwipeVisible && islandContainer.rightSwipeProgress > 0.001
            onTransientRequested: function(icon, progress, text) {
                islandContainer.showTransientCapsule(icon, progress, text);
            }
            onChargingAlertRequested: function(isCharging, capacity) {
                islandContainer.showChargingCapsule(capacity, isCharging);
            }
            onLowBatteryAlertRequested: function(capacity) {
                islandContainer.showLowBatteryCapsule(capacity);
            }
            onMuteAlertRequested: function(isMuted) {
                islandContainer.showSilentRingCapsule(isMuted);
            }
        }

        CompositorWorkspaceTracker {
            id: workspaceTracker

            compositor: CompositorBackend.compositor
            hyprMonitor: root.hyprMonitor
            hyprMonitorName: root.hyprMonitorName
            outputName: root.compositorOutputName
            monitorFocused: root.monitorFocused
            onWorkspaceSynced: function(workspaceId) {
                islandContainer.currentWs = workspaceId;
            }
            onWorkspaceActivated: function(workspaceId) {
                if (root.dynamicConfig && root.dynamicConfig.enableWorkspacePill !== false)
                    return ;

                if (userConfig.islandShowWorkspaceOnAutoHide)
                    root.showAutoHiddenIsland();

                islandContainer.showWorkspaceCapsule(workspaceId);
            }
        }

        Timer {
            id: autoHideTimer

            interval: islandContainer.defaultAutoHideInterval
            onTriggered: islandContainer.smartRestoreState()
        }

        Timer {
            id: settingsTopNotificationTimer

            interval: 4000
            repeat: false
            onTriggered: islandContainer.settingsTopNotificationActive = false
        }

        Timer {
            id: islandTimerTick

            interval: 1000
            repeat: true
            running: islandContainer.timerRunning
            onTriggered: {
                const nextRemainingSeconds = Math.max(0, islandContainer.timerRemainingSeconds - 1);
                if (nextRemainingSeconds <= 0) {
                    islandContainer.startTimerCompletionAnimation();
                    islandContainer.timerRemainingSeconds = 0;
                    islandContainer.timerRunning = false;
                    islandContainer.timerActive = false;
                } else {
                    islandContainer.timerRemainingSeconds = nextRemainingSeconds;
                }
            }
        }

        Timer {
            id: osdProgressAnimationReset

            interval: 0
            onTriggered: islandContainer.osdProgressAnimationEnabled = true
        }

        Timer {
            id: sideTransientRestoreTimer

            interval: islandContainer.swipeAnimationDuration
            onTriggered: {
                islandContainer.workspaceOriginSide = "none";
                islandContainer.splitOriginSide = "none";
                islandContainer.prepareRestingCapsuleGeometry();
                islandContainer.islandState = islandContainer.normalizeRestingState(islandContainer.restingState);
                islandContainer.clearTransientCapsule();
                islandContainer.applyRestingVisuals();
                islandContainer.expandedByPlayerAutoOpen = false;
            }
        }

        Timer {
            id: sideSwipeSettleReset

            interval: mainCapsule.morphDuration
            onTriggered: islandContainer.finishSideSwipeSettle()
        }

        Timer {
            id: hoverExpandDelayTimer

            interval: {
                if (localUserConfigFile.parsedData && localUserConfigFile.parsedData.hoverExpandDelayMs > 0)
                    return localUserConfigFile.parsedData.hoverExpandDelayMs;

                return userConfig.hoverExpandDelayMs > 0 ? userConfig.hoverExpandDelayMs : 180;
            }
            repeat: false
            onTriggered: {
                if (!capsuleMouseArea.containsMouse && !mainCapsuleHoverHandler.hovered)
                    return ;

                if (!root.hoverExpandEnabled)
                    return ;

                const current = islandContainer.islandState;
                const target = root.configuredHoverExpandAction === 1 ? "expanded" : "control_center";
                if (current === target)
                    return ;

                if (current !== "normal" && current !== "custom" && current !== "lyrics")
                    return ;

                islandContainer.hoverExpandedActive = true;
                if (target === "expanded")
                    islandContainer.showExpandedPlayer(false);
                else
                    islandContainer.showControlCenter();
            }
        }

        Timer {
            id: hoverCollapseDelayTimer

            interval: {
                if (localUserConfigFile.parsedData && localUserConfigFile.parsedData.hoverCollapseDelayMs > 0)
                    return localUserConfigFile.parsedData.hoverCollapseDelayMs;

                return userConfig.hoverCollapseDelayMs > 0 ? userConfig.hoverCollapseDelayMs : 300;
            }
            repeat: false
            onTriggered: {
                console.log("[DynamicIsland] hoverCollapseDelayTimer TRIGGERED! cmaMouse:", (capsuleMouseArea && capsuleMouseArea.containsMouse), "capsuleHovered:", (mainCapsuleHoverHandler && mainCapsuleHoverHandler.hovered), "wsHovered:", (workspaceFloatingIsland && workspaceFloatingIsland.hovered), "trayHovered:", (trayFloatingIsland && trayFloatingIsland.hovered), "connMounted:", root.anyConnectivityDetailMounted, "state:", islandContainer.islandState);
                if ((trayFloatingIsland && trayFloatingIsland.visible && (trayFloatingIsland.hovered || trayFloatingIsland.menuVisible)) || (workspaceFloatingIsland && workspaceFloatingIsland.visible && workspaceFloatingIsland.hovered) || (themeFloatingIsland && themeFloatingIsland.visible && themeFloatingIsland.hovered) || root.anyConnectivityDetailMounted || (mainCapsuleHoverHandler && mainCapsuleHoverHandler.hovered) || (capsuleMouseArea && capsuleMouseArea.containsMouse))
                    return ;

                if (islandContainer.islandState === "settings_app" || islandContainer.islandState === "screenshot_editor" || islandContainer.islandState === "screenshot_snipping" || islandContainer.islandState === "screenshot_preview") {
                    islandContainer.hoverExpandedActive = false;
                    return ;
                }
                if (islandContainer.islandState !== "normal" && islandContainer.islandState !== "custom" && islandContainer.islandState !== "lyrics") {
                    if (islandContainer.islandHadPointer && !islandContainer.islandPointerInside) {
                        islandContainer.hoverExpandedActive = false;
                        islandContainer.islandHadPointer = false;
                        islandContainer.smartRestoreState();
                    }
                }
            }
        }

        Timer {
            id: controlCenterAutoCollapseTimer

            interval: 400
            repeat: false
            onTriggered: {
                console.log("[DynamicIsland] controlCenterAutoCollapseTimer TRIGGERED! pointerInside:", islandContainer.controlCenterPointerInside);
                if (islandContainer.islandState === "control_center") {
                    if ((trayFloatingIsland && trayFloatingIsland.visible && (trayFloatingIsland.hovered || trayFloatingIsland.menuVisible)) || (workspaceFloatingIsland && workspaceFloatingIsland.visible && workspaceFloatingIsland.hovered) || (themeFloatingIsland && themeFloatingIsland.visible && themeFloatingIsland.hovered) || root.anyConnectivityDetailMounted || (mainCapsuleHoverHandler && mainCapsuleHoverHandler.hovered) || (capsuleMouseArea && capsuleMouseArea.containsMouse))
                        return ;

                    islandContainer.hoverExpandedActive = false;
                    islandContainer.smartRestoreState();
                }
            }
        }

        Item {
            id: topAnchorProxy

            readonly property bool isSettingsApp: islandContainer.islandState === "settings_app"
            readonly property bool hasTopNotification: islandContainer.settingsTopNotificationActive
            property bool exitingSettingsApp: false

            y: root.effectiveIslandTopMargin
            height: root.effectiveIslandHeight
            opacity: mainCapsule.opacity
            z: 7
            onIsSettingsAppChanged: {
                if (!isSettingsApp) {
                    exitingSettingsApp = true;
                    exitSettingsTimer.restart();
                }
            }
            // In settings_app mode or exiting settings_app:
            // Animate smoothly between compact center and resting width.
            // In all normal modes (control_center, clipboard, etc.):
            // 1:1 locked with mainCapsule with ZERO delay!
            width: isSettingsApp ? (hasTopNotification ? 290 : 0) : (exitingSettingsApp ? mainCapsule.baseTargetWidth : mainCapsule.width)
            x: {
                if (isSettingsApp || exitingSettingsApp) {
                    const totalW = (root.screen && root.screen.width > 0) ? root.screen.width : ((parent && parent.width > 100) ? parent.width : 1920);
                    return root.lockIslandCenter ? Math.round((totalW - width) / 2) : Math.round(totalW * root.effectiveIslandPositionX / 100 - width / 2);
                }
                return mainCapsule.x;
            }

            Timer {
                id: exitSettingsTimer

                interval: 420
                repeat: false
                onTriggered: topAnchorProxy.exitingSettingsApp = false
            }

            Rectangle {
                id: topNotificationCapsule

                anchors.fill: parent
                radius: height / 2
                color: "#000000"
                border.width: 1
                border.color: "#2a2a2a"
                clip: true
                visible: topAnchorProxy.isSettingsApp && topAnchorProxy.width > 20
                opacity: Math.min(1, Math.max(0, (topAnchorProxy.width - 50) / 180))

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 8

                    Text {
                        text: islandContainer.notificationIcon !== "" ? islandContainer.notificationIcon : "󰂚"
                        font.family: root.iconFontFamily
                        font.pixelSize: 15
                        color: islandContainer.notificationIconColor
                        Layout.alignment: Qt.AlignVCenter
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 0

                        Text {
                            text: islandContainer.notificationAppName
                            font.family: root.textFontFamily
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            color: "#ffffff"
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Text {
                            text: islandContainer.notificationSummary
                            font.family: root.textFontFamily
                            font.pixelSize: 10
                            color: "#a0a0a0"
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                    }

                }

            }

            Behavior on width {
                enabled: topAnchorProxy.isSettingsApp || topAnchorProxy.exitingSettingsApp

                NumberAnimation {
                    duration: 400
                    easing.type: Easing.OutQuint
                }

            }

            Behavior on x {
                enabled: topAnchorProxy.isSettingsApp || topAnchorProxy.exitingSettingsApp

                NumberAnimation {
                    duration: 400
                    easing.type: Easing.OutQuint
                }

            }

        }

        MusicFloatingIsland {
            id: musicFloatingIsland

            targetCapsule: topAnchorProxy
            rootWindow: root
            dynamicConfig: root.dynamicConfig
            mprisController: mediaController
            userConfig: root.userConfig
            islandTopMargin: root.effectiveIslandTopMargin
            accentColor: root.themeAccent
            z: 8
        }

        // ── Ombre Satelliti (Music, Workspace & Headphones) ──────────────
        RectangularGlow {
            id: musicPillShadow

            anchors.fill: musicFloatingIsland
            anchors.topMargin: musicFloatingIsland.isExpanded ? 5 : 3
            anchors.bottomMargin: musicFloatingIsland.isExpanded ? -5 : -3
            glowRadius: (dynamicConfig && dynamicConfig.shadowRadius > 0) ? (musicFloatingIsland.isExpanded ? (dynamicConfig.shadowRadius + 4) : dynamicConfig.shadowRadius) : (musicFloatingIsland.isExpanded ? 22 : 14)
            spread: musicFloatingIsland.isExpanded ? 0 : 0.02
            color: Qt.rgba(0, 0, 0, (musicFloatingIsland.isExpanded ? 0.42 : 0.38) * ((dynamicConfig && dynamicConfig.shadowIntensity !== undefined ? dynamicConfig.shadowIntensity : 60) / 60))
            cornerRadius: Math.min(musicFloatingIsland.radius, Math.min(width, height) / 2)
            z: 7
            visible: musicFloatingIsland.isEnabled && (dynamicConfig ? (dynamicConfig.enableShadows !== false) : true) && musicFloatingIsland.visible && musicFloatingIsland.opacity > 0.01 && !root.screenshotCapturing
            opacity: musicFloatingIsland.opacity
        }

        RectangularGlow {
            id: workspacePillShadow

            anchors.fill: workspaceFloatingIsland
            anchors.topMargin: 3
            anchors.bottomMargin: -3
            glowRadius: (dynamicConfig && dynamicConfig.shadowRadius > 0) ? dynamicConfig.shadowRadius : 14
            spread: 0.02
            color: Qt.rgba(0, 0, 0, 0.38 * ((dynamicConfig && dynamicConfig.shadowIntensity !== undefined ? dynamicConfig.shadowIntensity : 60) / 60))
            cornerRadius: Math.min(workspaceFloatingIsland.radius, Math.min(width, height) / 2)
            z: 7
            visible: workspaceFloatingIsland.isEnabled && (dynamicConfig ? (dynamicConfig.enableShadows !== false) : true) && workspaceFloatingIsland.visible && workspaceFloatingIsland.opacity > 0.01 && !root.screenshotCapturing && !root.overviewVisible && root.overviewPhase === "closed" && !root.overviewMounted
            opacity: workspaceFloatingIsland.opacity
        }

        RectangularGlow {
            id: headphonesPillShadow

            anchors.fill: headphonesFloatingIsland
            anchors.topMargin: 3
            anchors.bottomMargin: -3
            glowRadius: (dynamicConfig && dynamicConfig.shadowRadius > 0) ? dynamicConfig.shadowRadius : 14
            spread: 0.02
            color: Qt.rgba(0, 0, 0, 0.38 * ((dynamicConfig && dynamicConfig.shadowIntensity !== undefined ? dynamicConfig.shadowIntensity : 60) / 60))
            cornerRadius: Math.min(headphonesFloatingIsland.radius, Math.min(width, height) / 2)
            z: 7
            visible: (dynamicConfig ? (dynamicConfig.enableShadows !== false) : true) && headphonesFloatingIsland.visible && headphonesFloatingIsland.opacity > 0.01 && !root.screenshotCapturing
            opacity: headphonesFloatingIsland.opacity
        }

        WorkspaceFloatingIsland {
            id: workspaceFloatingIsland

            targetCapsule: topAnchorProxy
            musicPill: musicFloatingIsland
            headphonesPill: headphonesFloatingIsland
            callPill: callFloatingIsland
            timerPill: timerBubble
            fileShelfPill: fileShelfBubble
            rootWindow: root
            dynamicConfig: root.dynamicConfig
            accentColor: root.themeAccent
            textColor: root.themeFg
            dimColor: root.themeDim
            surfaceColor: root.themeSurface
            z: 8
        }

        HeadphonesFloatingIsland {
            id: headphonesFloatingIsland

            targetCapsule: topAnchorProxy
            rootWindow: root
            userConfig: root.userConfig
            islandTopMargin: root.effectiveIslandTopMargin
            accentColor: root.themeAccent
            z: 8
        }

        CallFloatingIsland {
            id: callFloatingIsland

            targetCapsule: topAnchorProxy
            headphonesFloatingIsland: headphonesFloatingIsland
            rootWindow: root
            userConfig: root.userConfig
            islandTopMargin: root.effectiveIslandTopMargin
            accentColor: root.themeAccent
            hasCall: islandContainer.discordCallActive
            ongoing: islandContainer.discordCallOngoing
            callerName: islandContainer.discordCallerName
            subtitle: islandContainer.discordCallSubtitle
            avatarUrl: islandContainer.discordCallAvatarUrl
            islandState: islandContainer.islandState
            currentWs: islandContainer.currentWs
            z: 8
            onAccepted: root.acceptDiscordCall()
            onDeclined: root.declineDiscordCall()
            onCallerClicked: root.focusDiscordWindow()
        }

        TrayFloatingIsland {
            id: trayFloatingIsland

            targetCapsule: mainCapsule
            rootWindow: root
            accentColor: root.themeAccent
            textFontFamily: root.textFontFamily
            iconFontFamily: root.iconFontFamily
            activeState: islandContainer.controlCenterLayerVisible
            z: 16
        }

        ThemeFloatingIsland {
            id: themeFloatingIsland

            targetCapsule: mainCapsule
            rootWindow: root
            accentColor: root.themeAccent
            textFontFamily: root.textFontFamily
            iconFontFamily: root.iconFontFamily
            activeState: islandContainer.wallpaperPickerLayerVisible
            customY: Math.round(root.effectiveIslandTopMargin + 268 + 10)
            z: 16
        }

        MouseArea {
            id: expandedModalOutsideDismissArea

            anchors.fill: parent
            z: 1
            enabled: islandContainer.controlCenterLayerVisible || islandContainer.powerMenuLayerVisible || islandContainer.wallpaperPickerLayerVisible || islandContainer.themePickerLayerVisible || islandContainer.applicationLauncherLayerVisible || islandContainer.clipboardLayerVisible || islandContainer.fileShelfLayerVisible || islandContainer.polkitLayerVisible || islandContainer.screenSharePickerLayerVisible || islandContainer.focustimeLayerVisible || islandContainer.expandedLayerVisible || islandContainer.bluetoothExpandedLayerVisible
            onClicked: {
                if (islandContainer.islandState === "power_menu")
                    root.requestPowerMenuClose();
                else if (islandContainer.islandState === "wallpaper_picker")
                    root.requestWallpaperPickerClose();
                else
                    islandContainer.smartRestoreState();
            }
        }

        // ── Ombre Eleganti Dynamic Island (Elevation Drop Shadows) ────────
        Item {
            id: capsuleShadowContainer

            readonly property real safeCornerRadius: Math.min(mainCapsule.radius, Math.min(width, height) / 2)

            z: 4
            x: mainCapsule.x
            y: mainCapsule.y
            width: mainCapsule.width
            height: mainCapsule.height
            scale: mainCapsule.scale
            transformOrigin: mainCapsule.transformOrigin
            opacity: mainCapsule.opacity * ((dynamicConfig && dynamicConfig.shadowIntensity !== undefined ? dynamicConfig.shadowIntensity : 60) / 60)
            visible: (dynamicConfig ? (dynamicConfig.enableShadows !== false) : true) && mainCapsule.visible && mainCapsule.opacity > 0.01 && !root.screenshotCapturing

            // 1. Ombra Diffusa Morbida (Ambient Soft Shadow con decadimento naturale)
            RectangularGlow {
                anchors.fill: parent
                anchors.topMargin: 5
                anchors.bottomMargin: -5
                glowRadius: (dynamicConfig && dynamicConfig.shadowRadius > 0) ? (dynamicConfig.shadowRadius + 2) : 22
                spread: 0
                color: Qt.rgba(0, 0, 0, 0.36)
                cornerRadius: capsuleShadowContainer.safeCornerRadius
            }

            // 2. Ombra Ravvicinata di Profondità (Direct Key Shadow morbida ed elegante)
            RectangularGlow {
                anchors.fill: parent
                anchors.topMargin: 2
                anchors.bottomMargin: -2
                glowRadius: (dynamicConfig && dynamicConfig.shadowRadius > 0) ? Math.round(dynamicConfig.shadowRadius * 0.45) : 9
                spread: 0.04
                color: Qt.rgba(0, 0, 0, 0.44)
                cornerRadius: capsuleShadowContainer.safeCornerRadius
            }

            // 3. Delicato Glow Accento Dinamico (Subtle Iris/Pywal Tinted Rim Glow)
            RectangularGlow {
                anchors.fill: parent
                glowRadius: (dynamicConfig && dynamicConfig.blurRadius > 0) ? Math.max(3, Math.round(dynamicConfig.blurRadius * 0.35)) : 7
                spread: 0
                color: Qt.rgba(root.themeAccent.r, root.themeAccent.g, root.themeAccent.b, 0.12)
                cornerRadius: capsuleShadowContainer.safeCornerRadius
            }

        }

        // --- UI 渲染：灵动岛主干 ---
        Rectangle {
            id: mainCapsule

            readonly property bool isScreenshotPreviewActive: islandContainer.islandState === "screenshot_preview" || (islandContainer.islandState === "notification" && notificationLoader.item && notificationLoader.item.hasScreenshotPreview)
            property int morphDuration: {
                if (islandContainer.islandState === "polkit" && islandContainer.polkitSuccessMorph)
                    return 320;

                if (mainCapsule.isScreenshotPreviewActive)
                    return 290;

                if (islandContainer.islandState === "split")
                    return 210;

                if (islandContainer.islandState === "reload")
                    return 340;

                if (root.overviewVisible)
                    return 240;

                return 400;
            }
            readonly property bool notificationHistorySurface: islandContainer.islandState === "notification_center"
            property real outlineWidth: root.overviewContentVisible || notificationHistorySurface ? 1 : 0
            property color outlineColor: root.overviewContentVisible ? root.overviewCapsuleBorderColor : (notificationHistorySurface ? "#1affffff" : StyleTokens.clearBlack)
            property real displayedWidth: baseTargetWidth
            readonly property real baseTargetWidth: {
                if (root.overviewVisible)
                    return root.overviewCapsuleWidth;

                if (sideTransientRestoreTimer.running) {
                    if (islandContainer.restingState === "lyrics" && ((islandContainer.islandState === "split" && islandContainer.splitOriginSide === "right") || (islandContainer.islandState === "long_capsule" && islandContainer.workspaceOriginSide === "right")))
                        return islandContainer.lyricsCapsuleWidth;

                    if (islandContainer.restingState === "custom" && ((islandContainer.islandState === "split" && islandContainer.splitOriginSide === "left") || (islandContainer.islandState === "long_capsule" && islandContainer.workspaceOriginSide === "left")))
                        return islandContainer.customCapsuleWidth;

                }
                switch (islandContainer.islandState) {
                case "split":
                    return islandContainer.splitCapsuleWidth;
                case "long_capsule":
                    return 220;
                case "custom":
                    return islandContainer.customCapsuleWidth;
                case "lyrics":
                    return islandContainer.lyricsCapsuleWidth;
                case "power_menu":
                    if (islandContainer.restingState === "lyrics")
                        return islandContainer.lyricsCapsuleWidth;
                    if (islandContainer.restingState === "custom")
                        return islandContainer.customCapsuleWidth;
                    return root.effectiveIslandWidth;
                case "notification":
                case "screenshot_preview":
                case "reload":
                    return root.effectiveIslandWidth;
                case "wallpaper_picker":
                case "theme_picker":
                    {
                        const screenW = root.screen ? root.screen.width : 1920;
                        return Math.min(screenW - 64, 1060);
                    };
                case "control_center":
                    return controlCenterLoader.item ? controlCenterLoader.item.controlCenterPreferredWidth : 380;
                case "notification_center":
                    return 410;
                case "file_shelf":
                    return 1100;
                case "application_launcher":
                    return 280;
                case "clipboard":
                    return 800;
                case "focustime":
                    return 860;
                case "settings_app":
                    return 980;
                case "polkit":
                    if (islandContainer.polkitSuccessMorph)
                        return 58;

                    if (polkitLoader.item && polkitLoader.item.preferredWidth > 0)
                        return polkitLoader.item.preferredWidth;

                    return 380;
                case "screen_share_picker":
                    return screenSharePickerLoader.item ? screenSharePickerLoader.item.preferredWidth : 620;
                case "expanded":
                case "bluetooth_expanded":
                    return 410;
                case "screenshot_snipping":
                    return 280;
                case "screenshot_editor":
                    {
                        const screenW = root.screen ? root.screen.width : 1920;
                        return Math.min(screenW - 48, 860);
                    };
                case "charging":
                    return 260;
                case "silent_ring":
                    return 240;
                case "discord_call":
                    return islandContainer.discordCallOngoing ? 290 : 340;
                default:
                    return islandContainer.recordingActive ? (root.effectiveIslandWidth + 18) : root.effectiveIslandWidth;
                }
            }
            readonly property real targetHeight: {
                if (root.overviewVisible)
                    return root.overviewCapsuleHeight;

                switch (islandContainer.islandState) {
                case "power_menu":
                case "notification":
                case "screenshot_preview":
                case "reload":
                    return root.effectiveIslandHeight;
                case "wallpaper_picker":
                case "theme_picker":
                    return 268;
                case "control_center":
                    if (controlCenterLoader.item && controlCenterLoader.item.anyConnectivitySubViewActive)
                        return (controlCenterLoader.item.activeDetailModule === "battery") ? 495 : 470;

                    return controlCenterLoader.item ? controlCenterLoader.item.controlCenterPreferredHeight : 540;
                case "notification_center":
                    return notificationCenterLoader.item ? notificationCenterLoader.item.contentHeight : 200;
                case "file_shelf":
                    return 260;
                case "application_launcher":
                    return 58;
                case "clipboard":
                    return 520;
                case "focustime":
                    return 580;
                case "settings_app":
                    return 680;
                case "polkit":
                    if (islandContainer.polkitSuccessMorph)
                        return 58;

                    if (polkitLoader.item && polkitLoader.item.preferredHeight > 0)
                        return polkitLoader.item.preferredHeight;

                    return 186;
                case "screen_share_picker":
                    return screenSharePickerLoader.item ? screenSharePickerLoader.item.preferredHeight : 220;
                case "expanded":
                case "bluetooth_expanded":
                    return 165;
                case "screenshot_snipping":
                    return root.effectiveIslandHeight;
                case "screenshot_editor":
                    {
                        const screenH = root.screen ? root.screen.height : 1080;
                        return Math.min(screenH - 80, 580);
                    };
                case "charging":
                    return 44;
                case "silent_ring":
                    return 44;
                case "split":
                    return islandContainer.splitShowsProgress ? 54 : root.effectiveIslandHeight;
                case "discord_call":
                    return 58;
                default:
                    return root.effectiveIslandHeight;
                }
            }
            readonly property real targetRadius: {
                if (root.overviewVisible)
                    return root.overviewCapsuleRadius;

                switch (islandContainer.islandState) {
                case "power_menu":
                case "notification":
                case "screenshot_preview":
                case "reload":
                    return root.effectiveIslandHeight / 2;
                case "wallpaper_picker":
                case "theme_picker":
                    return 30;
                case "control_center":
                    return 34;
                case "notification_center":
                    return mainCapsule.targetHeight * 36 / 165;
                case "file_shelf":
                    return 34;
                case "application_launcher":
                    return 29;
                case "clipboard":
                    return 34;
                case "focustime":
                    return 32;
                case "settings_app":
                    return 32;
                case "polkit":
                    if (islandContainer.polkitSuccessMorph)
                        return 29;

                    return 34;
                case "screen_share_picker":
                    return 32;
                case "expanded":
                case "bluetooth_expanded":
                    return 40;
                case "screenshot_snipping":
                    return root.effectiveIslandCornerRadius;
                case "screenshot_editor":
                    return 26;
                case "charging":
                case "silent_ring":
                    return 22;
                case "split":
                    return islandContainer.splitShowsProgress ? 27 : root.effectiveIslandCornerRadius;
                case "discord_call":
                    return 29;
                default:
                    return root.effectiveIslandCornerRadius;
                }
            }
            readonly property real sideSwipePreviewWidth: mainCapsule.sideSwipeWidthForProgress(islandContainer.swipeTransitionProgress)

            function sideSwipeWidthForProgress(progressValue) {
                if (progressValue < 0)
                    return root.effectiveIslandWidth + (islandContainer.customCapsuleWidth - root.effectiveIslandWidth) * islandContainer.clamp01(-progressValue);

                if (progressValue > 0)
                    return root.effectiveIslandWidth + (islandContainer.lyricsCapsuleWidth - root.effectiveIslandWidth) * islandContainer.clamp01(progressValue);

                return root.effectiveIslandWidth;
            }

            z: 5
            color: root.overviewContentVisible ? root.overviewCapsuleColor : (notificationHistorySurface ? "#080808" : ((islandContainer.islandState === "focustime" || islandContainer.islandState === "settings_app") ? "#070709" : Qt.rgba(0, 0, 0, root.effectiveIslandBackgroundOpacity / 100)))
            y: (islandContainer.islandState === "settings_app" ? Math.round(((root.screen ? root.screen.height : 1080) - targetHeight) / 2) : root.effectiveIslandTopMargin - (1 - root.autoHideProgress) * (targetHeight + root.effectiveIslandTopMargin + 8))
            x: {
                const totalW = (root.screen && root.screen.width > 0) ? root.screen.width : ((parent && parent.width > 100) ? parent.width : 1920);
                return root.lockIslandCenter ? Math.round((totalW - width) / 2) : Math.round(totalW * root.effectiveIslandPositionX / 100 - width / 2 + (root.autoBalanceSatellites ? root.animatedBalanceOffset : 0));
            }
            clip: true
            width: displayedWidth
            height: targetHeight
            radius: targetRadius
            opacity: root.screenshotCapturing ? 0 : root.autoHideProgress
            visible: opacity > 0.01
            scale: 0.96 + root.autoHideProgress * 0.04
            transformOrigin: Item.Top
            onBaseTargetWidthChanged: {
                if (!capsuleMouseArea.sideSwipeInteractive && !islandContainer.sideSwipeSettling)
                    displayedWidth = baseTargetWidth;

            }
            border.width: outlineWidth
            border.color: outlineColor

            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                radius: Math.max(parent.radius - 1, 0)
                color: StyleTokens.transparent
                border.width: 1
                border.color: StyleTokens.overviewInnerBorder
                opacity: root.overviewContentVisible ? 1 : 0

                Behavior on opacity {
                    NumberAnimation {
                        duration: root.overviewContentVisible ? 260 : 140
                        easing.type: Easing.InOutQuad
                    }

                }

            }

            HoverHandler {
                id: mainCapsuleHoverHandler

                onHoveredChanged: {
                    console.log("[DynamicIsland] mainCapsuleHoverHandler hovered:", hovered, "state:", islandContainer.islandState, "hoverExpandedActive:", islandContainer.hoverExpandedActive);
                    if (hovered) {
                        islandContainer.islandHadPointer = true;
                        hoverCollapseDelayTimer.stop();
                        if (controlCenterAutoCollapseTimer.running)
                            controlCenterAutoCollapseTimer.stop();

                        if (root.autoHideEnabled) {
                            root.autoHidePointerInside = true;
                            root.showAutoHiddenIsland();
                        }
                        if (root.hoverExpandEnabled && (islandContainer.islandState === "normal" || islandContainer.islandState === "custom" || islandContainer.islandState === "lyrics"))
                            hoverExpandDelayTimer.restart();

                    } else {
                        if (root.autoHideEnabled) {
                            root.autoHidePointerInside = false;
                            root.scheduleAutoHide();
                        }
                        if (root.hoverExpandEnabled)
                            hoverExpandDelayTimer.stop();

                        if (islandContainer.islandHadPointer && islandContainer.islandState !== "normal" && islandContainer.islandState !== "custom" && islandContainer.islandState !== "lyrics" && islandContainer.islandState !== "settings_app" && islandContainer.islandState !== "screenshot_editor" && islandContainer.islandState !== "screenshot_snipping" && islandContainer.islandState !== "screenshot_preview")
                            hoverCollapseDelayTimer.restart();

                    }
                }
                onPointChanged: {
                    if (hovered) {
                        if (hoverCollapseDelayTimer.running)
                            hoverCollapseDelayTimer.stop();

                        if (controlCenterAutoCollapseTimer.running)
                            controlCenterAutoCollapseTimer.stop();

                    }
                }
            }

            MouseArea {
                id: capsuleMouseArea

                property real swipeStartX: 0
                property real swipeStartY: 0
                property real swipeStartProgress: 0
                property real swipeLastX: 0
                readonly property real sideSwipeVerticalTolerance: 24
                property bool swipeArmed: false
                property bool swipeMoved: false
                property bool sideSwipeInteractive: false
                property bool suppressNextClick: false
                property bool preparedOverviewOnPress: false

                anchors.fill: parent
                z: -1
                enabled: !root.overviewVisible && twoFingerTouchArea.touchPoints.length < 2
                acceptedButtons: root.dynamicIslandAcceptedButtons
                preventStealing: true
                hoverEnabled: true
                onEntered: {
                    islandContainer.islandHadPointer = true;
                    hoverCollapseDelayTimer.stop();
                    if (controlCenterAutoCollapseTimer.running)
                        controlCenterAutoCollapseTimer.stop();

                    if (root.autoHideEnabled) {
                        root.autoHidePointerInside = true;
                        root.showAutoHiddenIsland();
                    }
                    if (root.hoverExpandEnabled && (islandContainer.islandState === "normal" || islandContainer.islandState === "custom" || islandContainer.islandState === "lyrics"))
                        hoverExpandDelayTimer.restart();

                }
                onExited: {
                    console.log("[DynamicIsland] capsuleMouseArea onExited, state:", islandContainer.islandState);
                    if (root.autoHideEnabled) {
                        root.autoHidePointerInside = false;
                        root.scheduleAutoHide();
                    }
                    if (root.hoverExpandEnabled)
                        hoverExpandDelayTimer.stop();

                    if (islandContainer.islandHadPointer && islandContainer.islandState !== "normal" && islandContainer.islandState !== "custom" && islandContainer.islandState !== "lyrics" && islandContainer.islandState !== "settings_app" && islandContainer.islandState !== "screenshot_editor" && islandContainer.islandState !== "screenshot_snipping" && islandContainer.islandState !== "screenshot_preview")
                        hoverCollapseDelayTimer.restart();

                }
                onPressed: (mouse) => {
                    const mappedPoint = capsuleMouseArea.mapToItem(islandContainer, mouse.x, mouse.y);
                    swipeStartX = mappedPoint.x;
                    swipeStartY = mappedPoint.y;
                    islandContainer.cancelSideSwipeSettle();
                    swipeArmed = mouse.button === Qt.LeftButton && islandContainer.canShowSideSwipe;
                    swipeStartProgress = islandContainer.swipeTransitionProgress;
                    swipeLastX = mappedPoint.x;
                    swipeMoved = false;
                    sideSwipeInteractive = swipeArmed;
                    islandContainer.swipeTransitionProgress = swipeStartProgress;
                    let pressedAction = "";
                    if (mouse.button === userConfig.mouseButton(userConfig.dynamicIslandPrimaryButton))
                        pressedAction = userConfig.dynamicIslandPrimaryAction;
                    else if (mouse.button === userConfig.mouseButton(userConfig.dynamicIslandSecondaryButton))
                        pressedAction = userConfig.dynamicIslandSecondaryAction;
                    preparedOverviewOnPress = pressedAction === "openOverview" || (pressedAction === "toggleOverview" && root.overviewPhase === "closed");
                    if (preparedOverviewOnPress)
                        root.prepareOverviewEverywhere();

                }
                onPositionChanged: (mouse) => {
                    if (!pressed || !swipeArmed || suppressNextClick || twoFingerTouchArea.touchPoints.length >= 2)
                        return ;

                    const mappedPoint = capsuleMouseArea.mapToItem(islandContainer, mouse.x, mouse.y);
                    const deltaX = mappedPoint.x - swipeLastX;
                    const deltaY = Math.abs(mappedPoint.y - swipeStartY);
                    const adjustedDeltaX = deltaY < sideSwipeVerticalTolerance ? deltaX : 0;
                    const nextProgress = islandContainer.advanceSideSwipeProgress(islandContainer.swipeTransitionProgress, adjustedDeltaX);
                    swipeMoved = swipeMoved || Math.abs(nextProgress - swipeStartProgress) > 0.03 || deltaY > 6;
                    swipeLastX = mappedPoint.x;
                    islandContainer.swipeTransitionProgress = nextProgress;
                    mainCapsule.displayedWidth = mainCapsule.sideSwipePreviewWidth;
                }
                onReleased: {
                    if (swipeMoved) {
                        if (preparedOverviewOnPress)
                            root.cancelPreparedOverviewEverywhere();

                        preparedOverviewOnPress = false;
                        suppressNextClick = true;
                        swipeSuppressReset.restart();
                    }
                    let settleResult = {
                        "action": "",
                        "progress": islandContainer.sideSwipeRestProgressForProgress(swipeStartProgress),
                        "width": islandContainer.sideSwipeRestWidthForProgress(swipeStartProgress)
                    };
                    if (swipeArmed)
                        settleResult = islandContainer.resolveSideSwipeSettle(swipeStartProgress, islandContainer.swipeTransitionProgress);

                    sideSwipeInteractive = false;
                    if (swipeArmed)
                        islandContainer.beginSideSwipeSettle(settleResult.width);
                    else
                        mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
                    if (swipeArmed) {
                        switch (settleResult.action) {
                        case "time":
                            islandContainer.showTimeCapsule();
                            break;
                        case "custom":
                            islandContainer.showCustomCapsule();
                            break;
                        case "lyrics":
                            islandContainer.showLyricsCapsule();
                            break;
                        default:
                            islandContainer.swipeTransitionProgress = settleResult.progress;
                        }
                    } else {
                        islandContainer.swipeTransitionProgress = settleResult.progress;
                    }
                    swipeArmed = false;
                    swipeMoved = false;
                }
                onCanceled: {
                    if (preparedOverviewOnPress)
                        root.cancelPreparedOverviewEverywhere();

                    swipeArmed = false;
                    swipeMoved = false;
                    sideSwipeInteractive = false;
                    suppressNextClick = false;
                    preparedOverviewOnPress = false;
                    swipeSuppressReset.stop();
                    mainCapsule.displayedWidth = mainCapsule.baseTargetWidth;
                    islandContainer.swipeTransitionProgress = islandContainer.swipeRestProgressForState();
                }
                onClicked: (mouse) => {
                    islandContainer.hoverExpandedActive = false;
                    hoverExpandDelayTimer.stop();
                    hoverCollapseDelayTimer.stop();
                    controlCenterAutoCollapseTimer.stop();
                    if (suppressNextClick) {
                        swipeSuppressReset.stop();
                        suppressNextClick = false;
                        preparedOverviewOnPress = false;
                        return ;
                    }
                    if (mouse.button === userConfig.mouseButton(userConfig.dynamicIslandPrimaryButton)) {
                        if (islandContainer.islandState === "screenshot_snipping") {
                            preparedOverviewOnPress = false;
                            return ;
                        }
                        if (islandContainer.islandState === "screenshot_preview") {
                            preparedOverviewOnPress = false;
                            return ;
                        }
                        if (islandContainer.islandState === "notification" && notificationLoader.item && notificationLoader.item.hasScreenshotPreview) {
                            preparedOverviewOnPress = false;
                            return ;
                        }
                        if (islandContainer.islandState === "notification" && islandContainer.toggleNotificationExpansionIfNeeded()) {
                            if (preparedOverviewOnPress)
                                root.cancelPreparedOverviewEverywhere();

                            preparedOverviewOnPress = false;
                            return ;
                        }
                        preparedOverviewOnPress = false;
                        if (islandContainer.islandState === "control_center") {
                            islandContainer.smartRestoreState();
                            return ;
                        }
                        const action = (dynamicConfig && dynamicConfig.primaryClickAction) ? dynamicConfig.primaryClickAction : (userConfig.dynamicIslandPrimaryAction && userConfig.dynamicIslandPrimaryAction !== "toggleExpandedPlayer" ? userConfig.dynamicIslandPrimaryAction : "");
                        if (action === "none" || action === "")
                            return ;

                        islandContainer.handleConfiguredClickAction(action);
                        return ;
                    }
                    if (mouse.button === userConfig.mouseButton(userConfig.dynamicIslandSecondaryButton)) {
                        preparedOverviewOnPress = false;
                        const secAction = (dynamicConfig && dynamicConfig.secondaryClickAction) ? dynamicConfig.secondaryClickAction : userConfig.dynamicIslandSecondaryAction;
                        islandContainer.handleConfiguredClickAction(secAction);
                        return ;
                    }
                    if (mouse.button === Qt.MiddleButton || mouse.button === 4) {
                        preparedOverviewOnPress = false;
                        const midAction = (dynamicConfig && dynamicConfig.middleClickAction) ? dynamicConfig.middleClickAction : "clipboard";
                        islandContainer.handleConfiguredClickAction(midAction);
                        return ;
                    }
                }
                onDoubleClicked: (mouse) => {
                    if (mouse.button === userConfig.mouseButton(userConfig.dynamicIslandPrimaryButton)) {
                        const dblAction = (dynamicConfig && dynamicConfig.doubleClickAction) ? dynamicConfig.doubleClickAction : "toggle_island";
                        islandContainer.handleConfiguredClickAction(dblAction);
                    }
                }
                onWheel: (wheel) => {
                    wheel.accepted = true;
                    const stepPercent = (dynamicConfig && dynamicConfig.scrollStep > 0) ? dynamicConfig.scrollStep : 5;
                    const stepFraction = stepPercent / 100;
                    // Vertical scroll handling
                    if (Math.abs(wheel.angleDelta.y) >= 20) {
                        const isUp = wheel.angleDelta.y > 0;
                        const vAction = (dynamicConfig && dynamicConfig.scrollVerticalAction) ? dynamicConfig.scrollVerticalAction : "volume";
                        if (vAction === "volume") {
                            let curVol = islandContainer.currentVolume;
                            let newVol = Math.max(0, Math.min(1, curVol + (isUp ? stepFraction : -stepFraction)));
                            SystemServices.setVolume(newVol);
                            root.showOsdWindow("", newVol, "");
                        } else if (vAction === "brightness") {
                            let curBri = islandContainer.currentBrightness;
                            let newBri = Math.max(0.05, Math.min(1, curBri + (isUp ? stepFraction : -stepFraction)));
                            SystemServices.setBrightness(newBri);
                            root.showOsdWindow("", newBri, "");
                        }
                        return ;
                    }
                    // Horizontal scroll handling
                    if (Math.abs(wheel.angleDelta.x) >= 20) {
                        const isRight = wheel.angleDelta.x > 0;
                        const hAction = (dynamicConfig && dynamicConfig.scrollHorizontalAction) ? dynamicConfig.scrollHorizontalAction : "track";
                        if (hAction === "track") {
                            if (isRight)
                                mediaController.next();
                            else
                                mediaController.previous();
                        } else if (hAction === "workspace") {
                            Quickshell.execDetached(["hyprctl", "dispatch", "workspace", isRight ? "m+1" : "m-1"]);
                        }
                        return ;
                    }
                }

                Timer {
                    id: swipeSuppressReset

                    interval: 180
                    repeat: false
                    onTriggered: capsuleMouseArea.suppressNextClick = false
                }

            }

            MultiPointTouchArea {
                id: twoFingerTouchArea

                property real swipeStartX: 0
                property real swipeStartProgress: 0
                property bool swipeMoved: false

                anchors.fill: parent
                z: 0
                enabled: !root.overviewVisible
                mouseEnabled: false
                minimumTouchPoints: 2
                maximumTouchPoints: 2
                onPressed: (touchPoints) => {
                    const centerPoint = islandContainer.mapFromItem(twoFingerTouchArea, (touchPoints[0].x + touchPoints[1].x) / 2, (touchPoints[0].y + touchPoints[1].y) / 2);
                    swipeStartX = centerPoint.x;
                    swipeStartProgress = islandContainer.swipeTransitionProgress;
                    swipeMoved = false;
                    islandContainer.cancelSideSwipeSettle();
                }
                onUpdated: (touchPoints) => {
                    const centerPoint = islandContainer.mapFromItem(twoFingerTouchArea, (touchPoints[0].x + touchPoints[1].x) / 2, (touchPoints[0].y + touchPoints[1].y) / 2);
                    const deltaX = centerPoint.x - swipeStartX;
                    const nextProgress = islandContainer.advanceSideSwipeProgress(swipeStartProgress, deltaX);
                    if (Math.abs(nextProgress - swipeStartProgress) > 0.03)
                        swipeMoved = true;

                    islandContainer.swipeTransitionProgress = nextProgress;
                    mainCapsule.displayedWidth = mainCapsule.sideSwipePreviewWidth;
                }
                onReleased: {
                    if (swipeMoved) {
                        const settleResult = islandContainer.resolveSideSwipeSettle(swipeStartProgress, islandContainer.swipeTransitionProgress);
                        islandContainer.beginSideSwipeSettle(settleResult.width);
                        switch (settleResult.action) {
                        case "time":
                            islandContainer.showTimeCapsule();
                            break;
                        case "custom":
                            islandContainer.showCustomCapsule();
                            break;
                        case "lyrics":
                            islandContainer.showLyricsCapsule();
                            break;
                        default:
                            islandContainer.swipeTransitionProgress = settleResult.progress;
                        }
                    } else {
                        islandContainer.swipeTransitionProgress = islandContainer.sideSwipeRestProgressForProgress(swipeStartProgress);
                    }
                    swipeMoved = false;
                }
            }

            Loader {
                id: customSwipeLoader

                anchors.fill: parent
                active: islandContainer.customSwipeVisible
                asynchronous: false
                visible: active && opacity > 0.01
                opacity: (active && mainCapsule.height <= (root.effectiveIslandHeight + 8) && mainCapsule.width <= (islandContainer.customCapsuleWidth + 30)) ? 1 : 0
                onLoaded: islandContainer.syncCustomCapsuleWidth()

                Behavior on opacity {
                    NumberAnimation {
                        duration: 120
                        easing.type: Easing.OutQuad
                    }

                }

                sourceComponent: Component {
                    SwipeCustomInfoLayer {
                        accentColor: root.themeAccent
                        items: islandContainer.customLeftItems
                        cavaLevels: islandContainer.cavaLevels
                        timeText: timeObj.currentTime
                        iconFontFamily: root.iconFontFamily
                        textFontFamily: root.heroFontFamily
                        timeFontFamily: root.heroFontFamily
                        textPixelSize: root.bodyFontSize
                        timePixelSize: root.clockFontSize
                        iconPixelSize: root.iconFontSize
                        minimumWidth: 220
                        maximumWidth: Math.max(220, (root.screen ? root.screen.width : (root.width > 300 ? root.width : 1920)) - 48)
                        transitionProgress: islandContainer.swipeTransitionProgress
                        isInteractive: capsuleMouseArea.sideSwipeInteractive
                        recordingActive: islandContainer.screenRecordingActive
                        showSecondaryText: islandContainer.workspaceOriginSide !== "left" && islandContainer.splitOriginSide !== "left"
                        showCondition: true
                        onPreferredWidthChanged: islandContainer.syncCustomCapsuleWidth()
                    }

                }

            }

            Loader {
                id: lyricsSwipeLoader

                anchors.fill: parent
                active: islandContainer.lyricsSwipeVisible || islandContainer.restingState === "lyrics"
                asynchronous: false
                visible: islandContainer.lyricsSwipeVisible && opacity > 0.01
                opacity: (islandContainer.lyricsSwipeVisible && mainCapsule.height <= (root.effectiveIslandHeight + 8) && mainCapsule.width <= (Math.max(root.effectiveIslandWidth, islandContainer.lyricsCapsuleWidth) + 30)) ? 1 : 0
                onLoaded: islandContainer.syncLyricsCapsuleWidth()

                Behavior on opacity {
                    NumberAnimation {
                        duration: 120
                        easing.type: Easing.OutQuad
                    }

                }

                sourceComponent: Component {
                    SwipeLyricsLayer {
                        accentColor: root.themeAccent
                        lyricText: islandContainer.lyricsDisplayText
                        cavaLevels: islandContainer.cavaLevels
                        timeText: timeObj.currentTime
                        textFontFamily: root.textFontFamily
                        timeFontFamily: root.timeFontFamily
                        textPixelSize: root.bodyFontSize
                        timePixelSize: root.clockFontSize
                        minimumWidth: 220
                        maximumWidth: Math.max(600, (root.screen ? root.screen.width : (root.width > 300 ? root.width : 1920)) - 48)
                        transitionProgress: (islandContainer.islandState === "lyrics" || (islandContainer.restingState === "lyrics" && islandContainer.islandState === "lyrics")) ? 1 : (islandContainer.islandState === "normal" ? islandContainer.rightSwipeProgress : 0)
                        isInteractive: capsuleMouseArea.sideSwipeInteractive
                        recordingActive: islandContainer.screenRecordingActive
                        showSecondaryText: true
                        showCondition: true
                        onPreferredWidthChanged: islandContainer.syncLyricsCapsuleWidth()
                    }

                }

            }

            Loader {
                id: splitIconLoader

                anchors.fill: parent
                active: !root.overviewVisible && islandContainer.splitShowsIconOnly
                asynchronous: false
                visible: active
                z: 4

                sourceComponent: Component {
                    SplitIconLayer {
                        iconText: islandContainer.splitIcon
                        iconFontFamily: root.iconFontFamily
                        transitionProgress: 0
                        slideDirection: "none"
                        showCondition: true
                    }

                }

            }

            Loader {
                id: osdLayerLoader

                anchors.fill: parent
                active: !root.overviewVisible
                asynchronous: false
                visible: islandContainer.splitUsesExtendedLayout || (item && item.opacity > 0.01)
                z: 4

                sourceComponent: Component {
                    OsdLayer {
                        iconText: islandContainer.splitIcon
                        progress: islandContainer.osdProgress
                        customText: islandContainer.osdCustomText
                        iconFontFamily: root.iconFontFamily
                        textFontFamily: root.textFontFamily
                        heroFontFamily: root.heroFontFamily
                        transitionProgress: 0
                        slideDirection: "none"
                        showCondition: islandContainer.splitUsesExtendedLayout
                    }

                }

            }

            Loader {
                id: workspaceLayerLoader

                anchors.fill: parent
                active: !root.overviewVisible && islandContainer.islandState === "long_capsule"
                asynchronous: false
                visible: active
                z: 4

                sourceComponent: Component {
                    WorkspaceLayer {
                        workspaceId: islandContainer.currentWs
                        displayText: "Workspace " + islandContainer.currentWs
                        textFontFamily: root.textFontFamily
                        textPixelSize: root.bodyFontSize
                        animateVisibility: true
                        transitionProgress: 0
                        showCondition: islandContainer.islandState === "long_capsule"
                        slideDirection: "none"
                    }

                }

            }

            Loader {
                id: expandedPlayerLoader

                anchors.fill: parent
                active: islandContainer.expandedLayerVisible
                asynchronous: false
                visible: active
                onLoaded: {
                    if (islandContainer.openTimerPageWhenExpanded && item && item.openTimerPage) {
                        item.openTimerPage();
                        islandContainer.openTimerPageWhenExpanded = false;
                    }
                    root.focusExpandedPlayer();
                }

                sourceComponent: Component {
                    ExpandedPlayerLayer {
                        accentColor: root.themeAccent
                        currentArtUrl: islandContainer.currentArtUrl
                        currentTrack: islandContainer.currentTrack !== "" ? islandContainer.currentTrack : "Starboy"
                        currentArtist: islandContainer.currentArtist !== "" ? islandContainer.currentArtist : "The Weeknd"
                        timePlayed: islandContainer.timePlayed !== "" ? islandContainer.timePlayed : "1:24"
                        timeTotal: islandContainer.timeTotal !== "" ? islandContainer.timeTotal : "3:50"
                        trackProgress: islandContainer.trackProgress > 0 ? islandContainer.trackProgress : 0.36
                        activePlayer: islandContainer.activePlayer
                        iconFontFamily: root.iconFontFamily
                        textFontFamily: root.textFontFamily
                        timerSelectedHours: islandContainer.timerSelectedHours
                        timerSelectedMinutes: islandContainer.timerSelectedMinutes
                        timerTotalSeconds: islandContainer.timerTotalSeconds
                        timerRemainingSeconds: islandContainer.timerRemainingSeconds
                        timerRunning: islandContainer.timerRunning
                        timerActive: islandContainer.timerActive
                        showCondition: islandContainer.expandedLayerVisible
                        lyricsActive: islandContainer.restingState === "lyrics"
                        onControlPressed: islandContainer.suppressCapsuleClick()
                        onBackgroundClicked: islandContainer.smartRestoreState()
                        onCloseRequested: islandContainer.smartRestoreState()
                        onLyricsToggleRequested: islandContainer.toggleLyricsMode()
                        onKeyboardFocusRequested: islandContainer.requestExpandedPlayerKeyboardFocus()
                        onKeyboardFocusReleased: islandContainer.releaseExpandedPlayerKeyboardFocus()
                        onPreviousRequested: mediaController.previous()
                        onTimerToggleRequested: function(hours, minutes) {
                            islandContainer.toggleTimer(hours, minutes);
                        }
                        onTimerResetRequested: islandContainer.resetTimer()
                        onTimerDurationRequested: function(hours, minutes) {
                            if (!islandContainer.timerActive)
                                islandContainer.syncTimerDuration(hours, minutes);

                        }
                    }

                }

            }

            Loader {
                id: bluetoothExpandedLoader

                anchors.fill: parent
                active: islandContainer.bluetoothExpandedLayerVisible
                asynchronous: false
                visible: active

                sourceComponent: Component {
                    BluetoothExpandedLayer {
                        device: islandContainer.bluetoothExpandedDevice
                        volumeLevel: islandContainer.currentVolume
                        iconText: ""
                        iconFontFamily: root.iconFontFamily
                        textFontFamily: root.textFontFamily
                        showCondition: islandContainer.bluetoothExpandedLayerVisible
                    }

                }

            }

            Loader {
                id: screenshotEditorLoader

                anchors.fill: parent
                active: islandContainer.screenshotEditorLayerVisible
                asynchronous: false
                visible: active
                z: 4

                sourceComponent: Component {
                    ScreenshotEditorLayer {
                        screenshotPath: islandContainer.screenshotPreviewPath
                        iconFontFamily: root.iconFontFamily
                        textFontFamily: root.textFontFamily
                        accentColor: root.themeAccent
                        textColor: root.themeFg
                        dimColor: root.themeDim
                        surfaceColor: root.themeSurface
                        customColorPalette: root.irisColorPalette
                        onCloseRequested: islandContainer.smartRestoreState()
                        onOpenSattyRequested: islandContainer.openScreenshotInSatty()
                        onScreenshotSaved: (path) => {
                            return islandContainer.recordScreenshotNotification(path, I18n.tr("Screenshot modificato"));
                        }
                    }

                }

            }

            Loader {
                id: screenshotSnippingLoader

                anchors.fill: parent
                active: islandContainer.screenshotSnippingLayerVisible
                asynchronous: false
                visible: active
                z: 4

                sourceComponent: Component {
                    ScreenshotSnippingCapsule {
                        statusText: root.screenshotSnippingStatusText
                        sattyDirectMode: root.screenshotSnippingSattyMode
                        textFontFamily: root.textFontFamily
                        iconFontFamily: root.iconFontFamily
                        accentColor: root.themeAccent
                        textColor: root.themeFg
                        dimColor: root.themeDim
                        surfaceColor: root.themeSurface
                        onFullscreenRequested: {
                            const sw = root.screen ? root.screen.width : 1920;
                            const sh = root.screen ? root.screen.height : 1080;
                            root.executeSnip(0, 0, sw, sh, root.screenshotSnippingSattyMode);
                        }
                        onSattyToggleRequested: {
                            root.screenshotSnippingSattyMode = !root.screenshotSnippingSattyMode;
                        }
                        onCancelRequested: {
                            root.cancelScreenshotSnipping();
                        }
                    }

                }

            }

            Loader {
                id: batteryAlertLoader

                anchors.fill: parent
                active: islandContainer.hasBattery && !root.overviewVisible && islandContainer.islandState === "charging"
                asynchronous: false
                visible: active
                z: 4

                sourceComponent: Component {
                    BatteryAlertLayer {
                        mode: islandContainer.batteryAlertMode
                        capacity: islandContainer.batteryAlertCapacity
                        textFontFamily: root.textFontFamily
                        heroFontFamily: root.heroFontFamily
                        iconFontFamily: root.iconFontFamily
                        showCondition: true
                    }

                }

            }

            Loader {
                id: silentRingLoader

                anchors.fill: parent
                active: !root.overviewVisible && islandContainer.islandState === "silent_ring"
                asynchronous: false
                visible: active
                z: 4

                sourceComponent: Component {
                    SilentRingLayer {
                        isMuted: islandContainer.silentRingIsMuted
                        textFontFamily: root.textFontFamily
                        heroFontFamily: root.heroFontFamily
                        iconFontFamily: root.iconFontFamily
                        showCondition: true
                    }

                }

            }

            Loader {
                id: discordCallLoader

                anchors.fill: parent
                active: !root.overviewVisible && islandContainer.islandState === "discord_call"
                asynchronous: false
                visible: active
                z: 4

                sourceComponent: Component {
                    DiscordCallLayer {
                        callerName: islandContainer.discordCallerName
                        subtitle: islandContainer.discordCallSubtitle
                        avatarUrl: islandContainer.discordCallAvatarUrl
                        ongoing: islandContainer.discordCallOngoing
                        textFontFamily: root.textFontFamily
                        heroFontFamily: root.heroFontFamily
                        iconFontFamily: root.iconFontFamily
                        showCondition: true
                        onAccepted: root.acceptDiscordCall()
                        onDeclined: root.declineDiscordCall()
                        onCallerClicked: root.focusDiscordWindow()
                    }

                }

            }

            Loader {
                id: controlCenterLoader

                anchors.fill: parent
                active: root.controlCenterMounted || islandContainer.controlCenterLayerVisible
                asynchronous: false
                visible: islandContainer.controlCenterLayerVisible

                sourceComponent: Component {
                    ControlCenterLayer {
                        userConfigData: (root.dynamicConfig && root.dynamicConfig.rawMap && Object.keys(root.dynamicConfig.rawMap).length > 0) ? root.dynamicConfig.rawMap : ((root.dynamicConfig && root.dynamicConfig.controlCenterCanvasLayout) ? {
                            "controlCenterCanvasLayout": root.dynamicConfig.controlCenterCanvasLayout
                        } : localUserConfigFile.parsedData)
                        accentColor: root.themeAccent
                        iconFontFamily: root.iconFontFamily
                        textFontFamily: root.textFontFamily
                        heroFontFamily: root.heroFontFamily
                        currentTime: timeObj.currentTime
                        currentDateLabel: timeObj.currentDateLabel
                        hasBattery: islandContainer.hasBattery
                        batteryCapacity: islandContainer.batteryCapacity
                        isCharging: islandContainer.isCharging
                        volumeLevel: islandContainer.currentVolume
                        brightnessLevel: islandContainer.currentBrightness
                        currentWorkspace: islandContainer.currentWs
                        currentTrack: islandContainer.currentTrack
                        currentArtist: islandContainer.currentArtist
                        nightLightEnabled: root.shellRootController && root.shellRootController.nightLightEnabled !== undefined ? root.shellRootController.nightLightEnabled : false
                        showCondition: islandContainer.controlCenterLayerVisible
                        notificationModel: islandContainer.notificationHistoryModel
                        onFocusModeChanged: function(enabled) {
                            if (root.shellRootController && root.shellRootController.focusEnabled !== undefined)
                                root.shellRootController.focusEnabled = enabled;

                        }
                        onNightLightModeChanged: function(enabled) {
                            if (root.shellRootController && root.shellRootController.nightLightEnabled !== undefined)
                                root.shellRootController.nightLightEnabled = enabled;

                        }
                        onRequestNotification: function(appName, summary, body) {
                            islandContainer.showNotificationCapsule(appName, summary, body);
                        }
                        onConnectivityPanelRequested: function(kind, open) {
                        }
                        onSettingsRequested: {
                            if (root.shellRootController && root.shellRootController.openSettingsAppWindow)
                                root.shellRootController.openSettingsAppWindow();
                            else
                                islandContainer.showSettingsApp();
                        }
                        onClipboardRequested: {
                            islandContainer.showClipboard();
                        }
                        onCloseRequested: islandContainer.smartRestoreState()
                    }

                }

            }

            Loader {
                id: notificationCenterLoader

                anchors.fill: parent
                active: islandContainer.notificationCenterLayerVisible
                asynchronous: false
                visible: active

                sourceComponent: Component {
                    NotificationCenterLayer {
                        notificationModel: islandContainer.notificationHistoryModel
                        iconFontFamily: root.iconFontFamily
                        textFontFamily: root.textFontFamily
                        heroFontFamily: root.heroFontFamily
                        onClearAllRequested: {
                            islandContainer.notificationHistoryModel.clear();
                        }
                    }

                }

            }

            Loader {
                id: clipboardLoader

                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.horizontalCenter: parent.horizontalCenter
                width: 800
                active: islandContainer.clipboardLayerVisible
                asynchronous: false
                visible: islandContainer.clipboardLayerVisible
                onLoaded: root.focusClipboard()

                sourceComponent: Component {
                    ClipboardLayer {
                        iconFontFamily: root.iconFontFamily
                        textFontFamily: root.textFontFamily
                        accentColor: root.themeAccent
                        showCondition: islandContainer.clipboardLayerVisible
                        onCloseRequested: islandContainer.smartRestoreState()
                        onItemCopied: function(msg) {
                            islandContainer.smartRestoreState();
                        }
                    }

                }

            }

            Loader {
                id: focustimeLoader

                anchors.fill: parent
                active: islandContainer.focustimeLayerVisible
                asynchronous: false
                visible: islandContainer.focustimeLayerVisible
                onLoaded: root.focusFocusTime()

                sourceComponent: Component {
                    FocusTimeLayer {
                        accentColor: root.themeAccent
                        iconFontFamily: root.iconFontFamily
                        textFontFamily: root.textFontFamily
                        showCondition: islandContainer.focustimeLayerVisible
                        onCloseRequested: islandContainer.smartRestoreState()
                    }

                }

            }

            Loader {
                id: settingsAppLoader

                anchors.fill: parent
                active: islandContainer.settingsAppLayerVisible
                asynchronous: false
                visible: islandContainer.settingsAppLayerVisible
                onLoaded: root.focusSettingsApp()

                sourceComponent: Component {
                    SettingsAppLayer {
                        dynamicConfig: root.dynamicConfig
                        textFontFamily: root.textFontFamily
                        heroFontFamily: root.heroFontFamily
                        iconFontFamily: root.iconFontFamily
                        accentColor: root.themeAccent
                        showCondition: islandContainer.settingsAppLayerVisible
                        onCloseRequested: islandContainer.smartRestoreState()
                    }

                }

            }

            Loader {
                id: fileShelfLoader

                anchors.fill: parent
                active: islandContainer.fileShelfLayerVisible
                asynchronous: false
                visible: islandContainer.fileShelfLayerVisible
                onLoaded: {
                    if (islandContainer.fileShelfOpenedManually)
                        root.focusFileShelf();

                }

                sourceComponent: Component {
                    FileShelfLayer {
                        iconFontFamily: root.iconFontFamily
                        textFontFamily: root.textFontFamily
                        showCondition: islandContainer.fileShelfLayerVisible
                        dropPreviewOnly: !islandContainer.fileShelfOpenedManually
                        onCloseRequested: islandContainer.smartRestoreState()
                    }

                }

            }

            Loader {
                id: wallpaperPickerLoader

                anchors.fill: parent
                active: islandContainer.wallpaperPickerLayerVisible
                asynchronous: false
                visible: active
                focus: true
                onLoaded: root.focusWallpaperPicker()

                sourceComponent: Component {
                    WallpaperPickerLayer {
                        dynamicConfig: root.dynamicConfig
                        accentColor: root.themeAccent
                        iconFontFamily: root.iconFontFamily
                        textFontFamily: root.textFontFamily
                        activeWallpaper: root.effectiveWallpaperPath
                        showCondition: islandContainer.wallpaperPickerLayerVisible
                        onWallpaperApplied: (filePath) => {
                            return root.wallpaperPickerActiveWallpaper = filePath;
                        }
                        onWallpaperApplySucceeded: (filePath) => {
                            return root.handleWallpaperApplySucceeded(filePath);
                        }
                        onOpenThemesRequested: islandContainer.showThemePicker()
                        onCloseRequested: root.requestWallpaperPickerClose()
                    }

                }

            }

            Loader {
                id: themePickerLoader

                anchors.fill: parent
                active: islandContainer.themePickerLayerVisible
                asynchronous: false
                visible: active
                focus: true
                onLoaded: root.focusThemePicker()

                sourceComponent: Component {
                    ThemePickerLayer {
                        dynamicConfig: root.dynamicConfig
                        accentColor: root.themeAccent
                        iconFontFamily: root.iconFontFamily
                        textFontFamily: root.textFontFamily
                        activeWallpaper: root.effectiveWallpaperPath
                        showCondition: islandContainer.themePickerLayerVisible
                        onThemeApplied: (themeId, coverPath) => {
                            if (coverPath !== "") {
                                root.wallpaperPickerActiveWallpaper = coverPath;
                                root.handleWallpaperApplySucceeded(coverPath);
                            }
                        }
                        onOpenWallpapersRequested: islandContainer.showWallpaperPicker()
                        onCloseRequested: islandContainer.smartRestoreState()
                    }

                }

            }

            Loader {
                id: polkitLoader

                anchors.fill: parent
                active: islandContainer.polkitLayerVisible
                asynchronous: false
                visible: islandContainer.polkitLayerVisible
                focus: true
                onLoaded: root.focusPolkit()

                sourceComponent: Component {
                    PolkitLayer {
                        polkitAgent: root.polkitAgent
                        accentColor: root.themeAccent
                        iconFontFamily: root.iconFontFamily
                        textFontFamily: root.textFontFamily
                        heroFontFamily: root.heroFontFamily
                        hasFingerprintSensor: root.hasFingerprintSensor
                        hasFaceUnlock: root.hasFaceUnlock
                        showCondition: islandContainer.polkitLayerVisible
                        onPolkitSuccessRequested: islandContainer.polkitSuccessMorph = true
                        onCloseRequested: {
                            if (root.polkitAgent && root.polkitAgent.flow)
                                root.polkitAgent.flow.cancelAuthenticationRequest();

                            islandContainer.polkitSuccessMorph = false;
                            islandContainer.smartRestoreState();
                        }
                    }

                }

            }

            Loader {
                id: screenSharePickerLoader

                anchors.fill: parent
                active: islandContainer.screenSharePickerLayerVisible
                asynchronous: false
                visible: islandContainer.screenSharePickerLayerVisible
                focus: true
                onLoaded: root.focusScreenSharePicker()

                sourceComponent: Component {
                    ScreenSharePickerLayer {
                        accentColor: root.themeAccent
                        iconFontFamily: root.iconFontFamily
                        textFontFamily: root.textFontFamily
                        heroFontFamily: root.heroFontFamily
                        monitorName: root.screenOutputName !== "" ? root.screenOutputName : "eDP-1"
                        showCondition: islandContainer.screenSharePickerLayerVisible
                        onSelectionMade: function(choice) {
                            if (choice && islandContainer.screenShareFifoPath !== "") {
                                Quickshell.execDetached(["bash", "-c", "echo '" + choice + "' > '" + islandContainer.screenShareFifoPath + "'"]);
                                islandContainer.screenShareFifoPath = "";
                            }
                            islandContainer.smartRestoreState();
                        }
                        onCloseRequested: {
                            islandContainer.smartRestoreState();
                        }
                    }

                }

            }

            DropArea {
                id: islandFileDropArea

                z: 10000
                anchors.fill: parent
                enabled: islandContainer.fileShelfLayerVisible || islandContainer.fileShelfCanAutoOpen
                onEntered: (drag) => {
                    if (!root.dragCarriesFiles(drag)) {
                        drag.accepted = false;
                        return ;
                    }
                    drag.accept(Qt.CopyAction);
                    if (!islandContainer.fileShelfLayerVisible)
                        islandContainer.showFileShelf(false);

                    root.showAutoHiddenIsland("state");
                }
                onExited: islandContainer.closeAutoOpenedFileShelf()
                onDropped: (drop) => {
                    if (!root.dragCarriesFiles(drop)) {
                        drop.accepted = false;
                        return ;
                    }
                    root.addFilesFromDrop(drop);
                    drop.accept(Qt.CopyAction);
                    islandContainer.closeAutoOpenedFileShelf();
                }
            }

            Rectangle {
                z: 9999
                anchors.fill: parent
                radius: mainCapsule.radius
                color: StyleTokens.clearBlack
                border.width: islandFileDropArea.containsDrag ? 2 : 0
                border.color: StyleTokens.accent
                visible: islandFileDropArea.containsDrag
            }

            Loader {
                id: overviewLoader

                anchors.fill: parent
                active: root.overviewLoaderActive
                asynchronous: false
                visible: root.overviewContentVisible
                onStatusChanged: {
                    if (status === Loader.Ready && root.overviewPreparing) {
                        root.beginOverviewOpening();
                        root.focusOverview();
                    }
                }

                sourceComponent: Component {
                    WorkspaceOverviewScene {
                        screen: root.screen
                        showCondition: root.overviewVisible
                        previewsEnabled: root.overviewContentVisible
                        textFontFamily: root.textFontFamily
                        heroFontFamily: root.heroFontFamily
                        wallpaperPath: root.overviewWallpaperSource !== "" ? root.overviewWallpaperSource : root.effectiveWallpaperUrl
                        windowCornerRadius: root.overviewWindowCornerRadius
                        onCloseRequested: root.closeOverviewEverywhere()
                    }

                }

            }

            Behavior on displayedWidth {
                NumberAnimation {
                    duration: capsuleMouseArea.sideSwipeInteractive ? 0 : mainCapsule.morphDuration
                    easing.type: (mainCapsule.isScreenshotPreviewActive || islandContainer.islandState === "reload") ? Easing.OutCubic : Easing.OutQuint
                }

            }

            Behavior on height {
                enabled: !(controlCenterLoader.item && controlCenterLoader.item.batteryDrawerMoving)

                NumberAnimation {
                    duration: mainCapsule.morphDuration
                    easing.type: (mainCapsule.isScreenshotPreviewActive || islandContainer.islandState === "reload") ? Easing.OutCubic : Easing.OutQuint
                }

            }

            Behavior on y {
                NumberAnimation {
                    duration: mainCapsule.morphDuration
                    easing.type: mainCapsule.isScreenshotPreviewActive ? Easing.OutCubic : Easing.OutQuint
                }

            }

            Behavior on x {
                // Disabilitato: x è calcolato direttamente come (parent.width - width) / 2
                // e segue già in tempo reale la transizione fluida di displayedWidth.
                // Una seconda animazione su x causava il ritardo asimmetrico (oscillazione destra-sinistra).
                enabled: false

                NumberAnimation {
                    duration: mainCapsule.morphDuration
                    easing.type: mainCapsule.isScreenshotPreviewActive ? Easing.OutCubic : Easing.OutQuint
                }

            }

            Behavior on radius {
                NumberAnimation {
                    duration: mainCapsule.morphDuration
                    easing.type: (mainCapsule.isScreenshotPreviewActive || islandContainer.islandState === "reload") ? Easing.OutCubic : Easing.OutQuint
                }

            }

            Behavior on color {
                ColorAnimation {
                    duration: 280
                    easing.type: Easing.InOutQuad
                }

            }

            Behavior on outlineWidth {
                NumberAnimation {
                    duration: 260
                    easing.type: Easing.InOutQuad
                }

            }

            Behavior on outlineColor {
                ColorAnimation {
                    duration: 260
                    easing.type: Easing.InOutQuad
                }

            }

        }

        // ── Indicatore Batteria Esterno: Ritiro Inferiore ad Apertura ("sbuca il coso") e Cresta Superiore ─
        Item {
            id: innerBatteryClip

            readonly property int batteryCap: islandContainer.batteryCapacity
            readonly property bool hasBattery: islandContainer.hasBattery && batteryCap > 0
            readonly property bool isLyricsActive: (islandContainer.islandState === "lyrics" || islandContainer.restingState === "lyrics" || root.lyricsActive || (islandContainer.swipeTransitionProgress > 0.05))
            readonly property bool isRetracting: root.powerMenuRetracting || root.wallpaperPickerRetracting || root.notificationRetracting || root.screenshotPreviewRetracting || root.reloadRetracting
            readonly property bool isNeckDropdown: islandContainer.powerMenuLayerVisible || root.powerMenuRetracting || islandContainer.notificationLayerVisible || root.notificationRetracting || islandContainer.screenshotPreviewLayerVisible || root.screenshotPreviewRetracting || islandContainer.reloadLayerVisible || root.reloadRetracting || islandContainer.islandState === "power_menu" || islandContainer.islandState === "notification" || islandContainer.islandState === "screenshot_preview" || islandContainer.islandState === "reload"
            readonly property bool isMorphingCard: (
                islandContainer.controlCenterLayerVisible
                || islandContainer.applicationLauncherLayerVisible
                || islandContainer.clipboardLayerVisible
                || islandContainer.settingsAppLayerVisible
                || islandContainer.focustimeLayerVisible
                || islandContainer.fileShelfLayerVisible
                || islandContainer.notificationCenterLayerVisible
                || islandContainer.polkitLayerVisible
                || islandContainer.screenSharePickerLayerVisible
                || islandContainer.expandedLayerVisible
                || islandContainer.bluetoothExpandedLayerVisible
                || islandContainer.islandState === "control_center"
                || islandContainer.islandState === "application_launcher"
                || islandContainer.islandState === "clipboard"
                || islandContainer.islandState === "settings_app"
                || islandContainer.islandState === "focustime"
                || islandContainer.islandState === "file_shelf"
                || islandContainer.islandState === "notification_center"
                || islandContainer.islandState === "polkit"
                || islandContainer.islandState === "screen_share_picker"
                || islandContainer.islandState === "expanded"
                || islandContainer.islandState === "bluetooth_expanded"
                || islandContainer.islandState === "screenshot_editor"
                || mainCapsule.targetHeight > (root.effectiveIslandHeight + 2)
                || mainCapsule.height > (root.effectiveIslandHeight + 2)
                || mainCapsule.width > (islandContainer.customCapsuleWidth > 0 ? Math.max(260, islandContainer.customCapsuleWidth + 30) : 260)
            )
            readonly property bool shouldBeActive: hasBattery && (batteryCap > 0 || islandContainer.isCharging) && !isLyricsActive && !root.overviewVisible && !root.screenshotCapturing && !root.screenshotSnippingActive && !(islandContainer && (islandContainer.islandState === "screenshot_editor" || islandContainer.islandState === "application_launcher" || islandContainer.islandState === "split"))
            // retractProgress: 0.0 = capsula intera a riposo; 1.0 = fondo completamente ritirato e aperto per colletti
            property real retractProgress: (!isMorphingCard && isNeckDropdown && !isRetracting) ? 1 : 0
            readonly property real batteryFraction: Math.max(0, Math.min(1, batteryCap / 100))
            readonly property color indicatorColor: {
                if (batteryCap <= 20)
                    return "#ff3b30";

                if (batteryCap <= 40)
                    return "#ff9500";

                if (batteryCap <= 65)
                    return "#ffd60a";

                if (batteryCap <= 85)
                    return (irisColors && irisColors.greenHex !== "") ? irisColors.greenHex : "#30d158";

                return "#34c759";
            }
            // Parametri geometrici per il contorno vettoriale perfetto (raggio limitato a metà altezza)
            readonly property real w: width
            readonly property real h: height
            readonly property real actualRadius: Math.min(mainCapsule.radius, Math.min(w, h) / 2)
            readonly property real sw: 2.5
            readonly property real cr: Math.max(1, actualRadius - sw / 2)
            readonly property real halfFlat: Math.max(0, w / 2 - actualRadius)
            readonly property real arcLen: (Math.PI / 2) * cr
            readonly property real totalLen: halfFlat + arcLen
            readonly property real remLen: (1 - retractProgress) * totalLen
            readonly property real curFlatLen: Math.max(0, remLen - arcLen)
            readonly property real arcFrac: Math.max(0.001, Math.min(1, remLen / arcLen))
            readonly property real bottomOpacity: Math.max(0, 1 - Math.pow(retractProgress, 1.6))

            z: 5.2
            enabled: false
            // Allineamento su mainCapsule: bloccato alle dimensioni a riposo per prevenire distorsioni durante il morphing
            x: isMorphingCard ? Math.round(((parent && parent.width > 0 ? parent.width : 1920) - root.effectiveIslandWidth) / 2) : mainCapsule.x
            y: isMorphingCard ? root.effectiveIslandTopMargin : mainCapsule.y
            width: isMorphingCard ? root.effectiveIslandWidth : mainCapsule.width
            height: isMorphingCard ? root.effectiveIslandHeight : Math.min(mainCapsule.height, root.effectiveIslandHeight)
            scale: isMorphingCard ? 1.0 : mainCapsule.scale
            transformOrigin: mainCapsule.transformOrigin
            // Visibilità globale: se è un dropdown col colletto, la cresta superiore resta visibile; se morphing card, dissolve
            opacity: {
                if (!shouldBeActive || isMorphingCard)
                    return 0;

                return mainCapsule.opacity;
            }
            visible: opacity > 0.001

            // Contorno orizzontale per la percentuale di carica (senza scissor clip per raccordi sempre arrotondati)
            readonly property real progressX: w * batteryFraction

            Item {
                id: batteryProgressClip

                anchors.fill: parent
                clip: false

                Item {
                    id: batteryContourContainer

                    anchors.fill: parent
                    layer.enabled: true
                    layer.samples: 8
                    layer.smooth: true

                    // 1. Arco Superiore (Top Arch / Crest): rimane visibile sopra al colletto dell'isola (come da disegno utente)
                    Shape {
                        anchors.fill: parent
                        asynchronous: false
                        preferredRendererType: Shape.CurveRenderer

                        ShapePath {
                            strokeColor: innerBatteryClip.indicatorColor
                            strokeWidth: innerBatteryClip.sw
                            capStyle: ShapePath.RoundCap
                            fillColor: "transparent"
                            startX: innerBatteryClip.sw / 2
                            startY: innerBatteryClip.h / 2

                            // Quadrante superiore sinistro (da 180° a 270° / 12 in punto)
                            PathAngleArc {
                                centerX: innerBatteryClip.actualRadius
                                centerY: innerBatteryClip.h / 2
                                radiusX: innerBatteryClip.cr
                                radiusY: innerBatteryClip.cr
                                startAngle: 180
                                sweepAngle: Math.min(90, Math.max(0.1, (innerBatteryClip.progressX / Math.max(1, innerBatteryClip.actualRadius)) * 90))
                            }

                            // Linea orizzontale superiore
                            PathLine {
                                x: Math.max(innerBatteryClip.actualRadius, Math.min(innerBatteryClip.w - innerBatteryClip.actualRadius, innerBatteryClip.progressX))
                                y: innerBatteryClip.sw / 2
                            }

                            // Quadrante superiore destro (da 270° a 0° / 3 in punto)
                            PathAngleArc {
                                centerX: innerBatteryClip.w - innerBatteryClip.actualRadius
                                centerY: innerBatteryClip.h / 2
                                radiusX: innerBatteryClip.cr
                                radiusY: innerBatteryClip.cr
                                startAngle: 270
                                sweepAngle: innerBatteryClip.progressX > (innerBatteryClip.w - innerBatteryClip.actualRadius) ? Math.min(90, Math.max(0, ((innerBatteryClip.progressX - (innerBatteryClip.w - innerBatteryClip.actualRadius)) / Math.max(1, innerBatteryClip.actualRadius)) * 90)) : 0
                            }

                            Behavior on strokeColor {
                                ColorAnimation {
                                    duration: 300
                                }
                            }
                        }
                    }

                    // 2. Fondo Inferiore: perfettamente speculare alla cresta superiore, con dissolvenza fluida ad apertura colletto
                    Shape {
                        anchors.fill: parent
                        asynchronous: false
                        preferredRendererType: Shape.CurveRenderer
                        opacity: innerBatteryClip.bottomOpacity
                        visible: opacity > 0.001

                        ShapePath {
                            strokeColor: innerBatteryClip.indicatorColor
                            strokeWidth: innerBatteryClip.sw
                            capStyle: ShapePath.RoundCap
                            fillColor: "transparent"
                            startX: innerBatteryClip.sw / 2
                            startY: innerBatteryClip.h / 2

                            // Quadrante inferiore sinistro (da 180° a 90° / 6 in punto, in senso antiorario -90°)
                            PathAngleArc {
                                centerX: innerBatteryClip.actualRadius
                                centerY: innerBatteryClip.h / 2
                                radiusX: innerBatteryClip.cr
                                radiusY: innerBatteryClip.cr
                                startAngle: 180
                                sweepAngle: -Math.min(90, Math.max(0.1, (innerBatteryClip.progressX / Math.max(1, innerBatteryClip.actualRadius)) * 90))
                            }

                            // Linea orizzontale inferiore
                            PathLine {
                                x: Math.max(innerBatteryClip.actualRadius, Math.min(innerBatteryClip.w - innerBatteryClip.actualRadius, innerBatteryClip.progressX))
                                y: innerBatteryClip.h - innerBatteryClip.sw / 2
                            }

                            // Quadrante inferiore destro (da 90° / 6 in punto a 0° / 3 in punto, in senso antiorario -90°)
                            PathAngleArc {
                                centerX: innerBatteryClip.w - innerBatteryClip.actualRadius
                                centerY: innerBatteryClip.h / 2
                                radiusX: innerBatteryClip.cr
                                radiusY: innerBatteryClip.cr
                                startAngle: 90
                                sweepAngle: innerBatteryClip.progressX > (innerBatteryClip.w - innerBatteryClip.actualRadius) ? -Math.min(90, Math.max(0, ((innerBatteryClip.progressX - (innerBatteryClip.w - innerBatteryClip.actualRadius)) / Math.max(1, innerBatteryClip.actualRadius)) * 90)) : 0
                            }

                            Behavior on strokeColor {
                                ColorAnimation {
                                    duration: 300
                                }
                            }
                        }
                    }

                }

            }

            Behavior on opacity {
                NumberAnimation {
                    duration: innerBatteryClip.isMorphingCard ? 0 : 160
                    easing.type: Easing.OutQuad
                }

            }

            Behavior on retractProgress {
                NumberAnimation {
                    duration: 240
                    easing.type: Easing.OutCubic
                }

            }

        }

        Loader {
            id: powerMenuLoader

            z: 4.5
            x: Math.round(mainCapsule.x + mainCapsule.width / 2 - width / 2)
            y: root.effectiveIslandTopMargin
            width: 460
            height: 170
            active: islandContainer.powerMenuLayerVisible
            asynchronous: false
            visible: active
            onLoaded: {
                root.focusPowerMenu();
            }

            sourceComponent: Component {
                PowerMenuLayer {
                    neckTargetWidth: mainCapsule.displayedWidth
                    iconFontFamily: root.iconFontFamily
                    textFontFamily: root.textFontFamily
                    timeFontFamily: root.timeFontFamily
                    currentTime: timeObj.currentTime
                    accentColor: root.themeAccent
                    surfaceColor: Qt.rgba(0, 0, 0, root.effectiveIslandBackgroundOpacity / 100)
                    outlineColor: Qt.rgba(root.themeAccent.r, root.themeAccent.g, root.themeAccent.b, 0.25)
                    outlineWidth: 1
                    showCondition: islandContainer.islandState === "power_menu" && !root.powerMenuRetracting
                    onCloseRequested: root.requestPowerMenuClose()
                }

            }

        }

        Loader {
            id: notificationLoader

            z: 4.5
            x: Math.round(mainCapsule.x + mainCapsule.width / 2 - width / 2)
            y: root.effectiveIslandTopMargin
            width: 480
            height: 180
            active: islandContainer.notificationLayerVisible
            asynchronous: false
            visible: active

            sourceComponent: Component {
                NotificationLayer {
                    neckTargetWidth: mainCapsule.displayedWidth
                    appName: islandContainer.notificationAppName
                    summary: islandContainer.notificationSummary
                    body: islandContainer.notificationBody
                    screenshotPath: islandContainer.screenshotPreviewPath
                    screenshotAspect: islandContainer.screenshotAspect
                    expanded: islandContainer.notificationExpanded
                    toggleButton: userConfig.mouseButton(userConfig.dynamicIslandPrimaryButton)
                    iconText: {
                        if (islandContainer.notificationIcon !== "")
                            return islandContainer.notificationIcon;

                        if (islandContainer.notificationAppName === "Wi-Fi" || islandContainer.notificationAppName === "wifi")
                            return "";

                        return root.notificationStatusIcon;
                    }
                    iconColor: islandContainer.notificationIconColor
                    iconFontFamily: root.iconFontFamily
                    textFontFamily: root.textFontFamily
                    heroFontFamily: root.heroFontFamily
                    accentColor: root.themeAccent
                    textColor: root.themeFg
                    dimColor: root.themeDim
                    surfaceColor: Qt.rgba(0, 0, 0, root.effectiveIslandBackgroundOpacity / 100)
                    outlineColor: Qt.rgba(root.themeAccent.r, root.themeAccent.g, root.themeAccent.b, 0.25)
                    irisBlue: root.themeBlue
                    irisPurple: (irisColors && irisColors.purpleHex !== "") ? irisColors.purpleHex : "#bb95d0"
                    irisGreen: root.themeGreen
                    irisYellow: root.themeYellow
                    irisRed: root.themeRed
                    showCondition: islandContainer.islandState === "notification" && !root.notificationRetracting
                    onExpansionToggleRequested: {
                        islandContainer.suppressCapsuleClick(true);
                        islandContainer.toggleNotificationExpansionIfNeeded();
                    }
                    onOpenSattyRequested: (path) => {
                        islandContainer.openScreenshotInSatty(path || islandContainer.screenshotPreviewPath);
                    }
                    onOpenEditorRequested: (path) => {
                        islandContainer.showScreenshotEditorCapsule(path || islandContainer.screenshotPreviewPath);
                    }
                    onImageSizeReady: (w, h) => {
                        islandContainer.updateScreenshotAspect(w, h);
                    }
                    onDismissRequested: root.requestNotificationClose()
                }

            }

        }

        Loader {
            id: screenshotPreviewLoader

            z: 4.5
            x: Math.round(mainCapsule.x + mainCapsule.width / 2 - width / 2)
            y: root.effectiveIslandTopMargin
            width: 460
            height: 340
            active: islandContainer.screenshotPreviewLayerVisible
            asynchronous: false
            visible: active

            sourceComponent: Component {
                ScreenshotPreviewLayer {
                    neckTargetWidth: mainCapsule.displayedWidth
                    screenshotPath: islandContainer.screenshotPreviewPath
                    screenshotAspect: islandContainer.screenshotAspect
                    iconFontFamily: root.iconFontFamily
                    textFontFamily: root.textFontFamily
                    accentColor: root.themeAccent
                    textColor: root.themeFg
                    dimColor: root.themeDim
                    surfaceColor: Qt.rgba(0, 0, 0, root.effectiveIslandBackgroundOpacity / 100)
                    outlineColor: Qt.rgba(root.themeAccent.r, root.themeAccent.g, root.themeAccent.b, 0.25)
                    irisBlue: root.themeBlue
                    irisPurple: (irisColors && irisColors.purpleHex !== "") ? irisColors.purpleHex : "#bb95d0"
                    irisGreen: root.themeGreen
                    irisYellow: root.themeYellow
                    irisRed: root.themeRed
                    showCondition: islandContainer.islandState === "screenshot_preview" && !root.screenshotPreviewRetracting
                    imageLanded: root.screenshotImageLanded
                    onOpenSattyRequested: islandContainer.openScreenshotInSatty()
                    onOpenEditorRequested: islandContainer.showScreenshotEditorCapsule()
                    onImageSizeReady: (w, h) => {
                        return islandContainer.updateScreenshotAspect(w, h);
                    }
                    onDismissRequested: root.requestScreenshotPreviewClose()
                }

            }

        }

        Loader {
            id: reloadLoader

            z: 4.5
            x: Math.round(mainCapsule.x + mainCapsule.width / 2 - width / 2)
            y: root.effectiveIslandTopMargin
            width: 520
            height: 180
            active: islandContainer.reloadLayerVisible
            asynchronous: false
            visible: active

            sourceComponent: Component {
                ReloadLayer {
                    neckTargetWidth: mainCapsule.displayedWidth
                    failed: islandContainer.reloadFailed
                    errorString: islandContainer.reloadErrorString
                    iconFontFamily: root.iconFontFamily
                    textFontFamily: root.textFontFamily
                    heroFontFamily: root.heroFontFamily
                    accentColor: root.themeAccent
                    surfaceColor: Qt.rgba(0, 0, 0, root.effectiveIslandBackgroundOpacity / 100)
                    showCondition: islandContainer.islandState === "reload" && !root.reloadRetracting
                    onDismissRequested: root.requestReloadClose()
                }

            }

        }

        Loader {
            id: applicationLauncherLoader

            z: 6
            x: Math.round(mainCapsule.x + mainCapsule.width / 2 - width / 2)
            y: root.effectiveIslandTopMargin
            width: 820
            height: 440
            active: islandContainer.applicationLauncherLayerVisible
            asynchronous: false
            visible: active
            focus: true
            onLoaded: root.focusApplicationLauncher()

            sourceComponent: Component {
                ApplicationLauncherLayer {
                    pillWidth: 280
                    pillHeight: 58
                    gridGap: 12
                    panelBgColor: Qt.rgba(0, 0, 0, root.effectiveIslandBackgroundOpacity / 100)
                    accentColor: root.themeAccent
                    textColor: root.themeFg
                    dimColor: root.themeDim
                    surfaceColor: root.themeSurface
                    bgColor: root.themeBg
                    iconFontFamily: root.iconFontFamily
                    textFontFamily: root.textFontFamily
                    showCondition: islandContainer.applicationLauncherLayerVisible
                    onCloseRequested: islandContainer.smartRestoreState()
                }

            }

        }

        Item {
            id: fileShelfBubble

            readonly property int bubbleSize: 36

            width: bubbleSize
            height: bubbleSize
            x: (musicFloatingIsland && musicFloatingIsland.visible && !musicFloatingIsland.isExpanded && musicFloatingIsland.opacity > 0.05 && musicFloatingIsland.x > 0) ? (musicFloatingIsland.x - width - 7) : (mainCapsule.x - width - 7)
            y: mainCapsule.y + mainCapsule.height / 2 - height / 2
            z: 6
            visible: islandContainer.fileShelfBubbleWanted && !root.isScreenshotModeActive
            opacity: root.autoHideProgress
            scale: 0.96 + root.autoHideProgress * 0.04
            transformOrigin: Item.Center

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: StyleTokens.black
                border.width: 1
                border.color: StyleTokens.inputBorder

                Text {
                    anchors.centerIn: parent
                    anchors.horizontalCenterOffset: -1
                    text: "\uf08d"
                    color: StyleTokens.textPrimary
                    font.family: root.iconFontFamily
                    font.pixelSize: 13
                    rotation: -18
                }

                Rectangle {
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.rightMargin: -2
                    anchors.bottomMargin: -2
                    width: Math.max(17, countText.implicitWidth + 8)
                    height: 17
                    radius: height / 2
                    color: StyleTokens.accent
                    border.width: 2
                    border.color: StyleTokens.black

                    Text {
                        id: countText

                        anchors.centerIn: parent
                        text: FileShelf.count > 99 ? "99+" : String(FileShelf.count)
                        color: StyleTokens.white
                        font.family: root.textFontFamily
                        font.pixelSize: 9
                        font.weight: Font.DemiBold
                    }

                }

            }

            MouseArea {
                anchors.fill: parent
                enabled: fileShelfBubble.visible && root.autoHideProgress > 0.5
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    islandContainer.showFileShelf(true);
                    root.showAutoHiddenIsland("state");
                }
            }

            Behavior on opacity {
                NumberAnimation {
                    duration: StyleTokens.durationFast
                }

            }

        }

        Item {
            id: timerBubble

            property bool mounted: islandContainer.timerBubbleWanted
            property real reveal: islandContainer.timerBubbleWanted ? 1 : 0
            readonly property int bubbleSize: 34
            readonly property real hiddenX: mainCapsule.x + mainCapsule.width - width * 0.62
            readonly property real shownX: {
                let rightEdge = mainCapsule.x + mainCapsule.width;
                if (headphonesFloatingIsland && headphonesFloatingIsland.visible && !headphonesFloatingIsland.isExpanded && headphonesFloatingIsland.opacity > 0.05 && headphonesFloatingIsland.width > 0)
                    rightEdge = Math.max(rightEdge, headphonesFloatingIsland.x + headphonesFloatingIsland.width);
                if (callFloatingIsland && callFloatingIsland.visible && !callFloatingIsland.isExpanded && callFloatingIsland.opacity > 0.05 && callFloatingIsland.width > 0)
                    rightEdge = Math.max(rightEdge, callFloatingIsland.x + callFloatingIsland.width);
                return rightEdge + 7;
            }
            readonly property real centerY: mainCapsule.y + mainCapsule.height / 2 - height / 2

            width: bubbleSize
            height: bubbleSize
            x: hiddenX + (shownX - hiddenX) * reveal
            y: centerY + (1 - reveal) * 10
            z: 6
            visible: mounted && !root.isScreenshotModeActive
            opacity: reveal * root.autoHideProgress
            scale: (0.55 + reveal * 0.45) * (0.96 + root.autoHideProgress * 0.04) * (1 + islandContainer.timerCompletionPulse * 0.12)
            transformOrigin: Item.Center

            Connections {
                function onTimerBubbleWantedChanged() {
                    timerBubbleShowAnimation.stop();
                    timerBubbleHideAnimation.stop();
                    if (islandContainer.timerBubbleWanted) {
                        timerBubble.mounted = true;
                        timerBubbleShowAnimation.restart();
                    } else {
                        timerBubbleHideAnimation.restart();
                    }
                }

                function onTimerProgressChanged() {
                    timerBubbleRing.requestPaint();
                }

                function onTimerRemainingSecondsChanged() {
                    timerBubbleRing.requestPaint();
                }

                function onTimerTotalSecondsChanged() {
                    timerBubbleRing.requestPaint();
                }

                function onTimerCompletionAnimatingChanged() {
                    timerBubbleRing.requestPaint();
                }

                function onTimerCompletionFlashChanged() {
                    timerBubbleRing.requestPaint();
                }

                target: islandContainer
            }

            NumberAnimation {
                id: timerBubbleShowAnimation

                target: timerBubble
                property: "reveal"
                from: timerBubble.reveal
                to: 1
                duration: 360
                easing.type: Easing.OutCubic
            }

            NumberAnimation {
                id: timerBubbleHideAnimation

                target: timerBubble
                property: "reveal"
                from: timerBubble.reveal
                to: 0
                duration: 280
                easing.type: Easing.InCubic
                onStopped: {
                    if (!islandContainer.timerBubbleWanted && timerBubble.reveal <= 0.001)
                        timerBubble.mounted = false;

                }
            }

            SequentialAnimation {
                id: timerBubbleCompletionAnimation

                running: islandContainer.timerCompletionAnimating
                onStarted: {
                    timerBubbleShowAnimation.stop();
                    timerBubbleHideAnimation.stop();
                    timerBubble.mounted = true;
                    timerBubble.reveal = 1;
                }
                onStopped: {
                    if (islandContainer.timerCompletionAnimating)
                        islandContainer.timerCompletionAnimating = false;

                    islandContainer.timerCompletionPulse = 0;
                    islandContainer.timerCompletionFlash = 0;
                    timerBubbleRing.requestPaint();
                }

                ParallelAnimation {
                    NumberAnimation {
                        target: islandContainer
                        property: "timerCompletionPulse"
                        from: 0
                        to: 1
                        duration: 140
                        easing.type: Easing.OutCubic
                    }

                    NumberAnimation {
                        target: islandContainer
                        property: "timerCompletionFlash"
                        from: 0
                        to: 1
                        duration: 140
                        easing.type: Easing.OutCubic
                    }

                }

                ParallelAnimation {
                    NumberAnimation {
                        target: islandContainer
                        property: "timerCompletionPulse"
                        from: 1
                        to: 0
                        duration: 380
                        easing.type: Easing.OutCubic
                    }

                    NumberAnimation {
                        target: islandContainer
                        property: "timerCompletionFlash"
                        from: 1
                        to: 0
                        duration: 380
                        easing.type: Easing.InOutQuad
                    }

                }

                PauseAnimation {
                    duration: 380
                }

            }

            Rectangle {
                anchors.fill: parent
                anchors.margins: 2
                radius: width / 2
                color: StyleTokens.black
            }

            Canvas {
                id: timerBubbleRing

                anchors.fill: parent
                anchors.margins: 1
                Component.onCompleted: requestPaint()
                onVisibleChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: {
                    const ctx = getContext("2d");
                    const centerX = width / 2;
                    const centerY = height / 2;
                    const completionActive = islandContainer.timerCompletionAnimating;
                    const flash = Math.max(0, Math.min(1, islandContainer.timerCompletionFlash));
                    const lineWidth = completionActive ? 3 + flash : 3;
                    const radius = Math.min(width, height) / 2 - lineWidth / 2;
                    const progress = Math.max(0, Math.min(1, islandContainer.timerProgress));
                    const startAngle = -Math.PI / 2;
                    const endAngle = startAngle - Math.PI * 2 * progress;
                    ctx.clearRect(0, 0, width, height);
                    ctx.lineCap = "round";
                    ctx.lineWidth = lineWidth;
                    ctx.beginPath();
                    ctx.strokeStyle = "#303036";
                    ctx.arc(centerX, centerY, radius, 0, Math.PI * 2);
                    ctx.stroke();
                    if (completionActive) {
                        if (flash > 0) {
                            ctx.beginPath();
                            ctx.lineWidth = lineWidth + 1.5;
                            ctx.strokeStyle = "rgba(255, 204, 0, " + (0.18 * flash) + ")";
                            ctx.arc(centerX, centerY, radius, 0, Math.PI * 2);
                            ctx.stroke();
                        }
                        ctx.beginPath();
                        ctx.lineWidth = lineWidth;
                        ctx.strokeStyle = "rgba(255, 204, 0, " + (0.72 + 0.28 * flash) + ")";
                        ctx.arc(centerX, centerY, radius, 0, Math.PI * 2);
                        ctx.stroke();
                    } else if (progress > 0) {
                        ctx.beginPath();
                        ctx.strokeStyle = "#ffcc00";
                        ctx.arc(centerX, centerY, radius, startAngle, endAngle, true);
                        ctx.stroke();
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: -1
                text: "󰔛"
                color: "white"
                font.pixelSize: root.iconFontSize - 1
                font.family: root.iconFontFamily
                font.weight: Font.DemiBold
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }

            MouseArea {
                anchors.fill: parent
                enabled: timerBubble.mounted && root.autoHideProgress > 0.5
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: {
                    if (root.autoHideEnabled) {
                        root.autoHidePointerInside = true;
                        root.showAutoHiddenIsland();
                    }
                }
                onExited: {
                    if (root.autoHideEnabled) {
                        root.autoHidePointerInside = false;
                        root.scheduleAutoHide();
                    }
                }
                onClicked: islandContainer.showExpandedTimerPage()
            }

        }

        ConnectivityDetailShell {
            id: wifiConnectivityDetailShell

            open: false
            mounted: false
            visible: false
            enabled: false
        }

        ConnectivityDetailShell {
            id: bluetoothConnectivityDetailShell

            open: false
            mounted: false
            visible: false
            enabled: false
        }

        ConnectivityDetailShell {
            id: powerConnectivityDetailShell

            open: false
            mounted: false
            visible: false
            enabled: false
        }

        notificationHistoryModel: ListModel {
        }

        Behavior on osdProgress {
            enabled: islandContainer.osdProgressAnimationEnabled

            NumberAnimation {
                duration: 75
                easing.type: Easing.OutCubic
            }
        }

        Behavior on swipeTransitionProgress {
            NumberAnimation {
                duration: capsuleMouseArea.sideSwipeInteractive ? 0 : islandContainer.swipeAnimationDuration
                easing.type: Easing.OutCubic
            }

        }

    }

    MouseArea {
        id: autoHideRevealArea

        x: root.autoHideRevealX
        y: 0
        z: 20
        width: root.autoHideRevealWidth
        height: root.autoHideRevealHeight
        enabled: root.autoHideEnabled
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
        onEntered: {
            root.autoHidePointerInside = true;
            root.showAutoHiddenIsland("edge");
        }
        onExited: {
            root.autoHidePointerInside = false;
            root.scheduleAutoHide();
        }
    }

    IslandRootGestureArea {
        anchors.fill: parent
        enabled: root.topGestureInputActive
        islandController: islandContainer
        capsule: mainCapsule
    }

    mask: Region {
        // Schermo intero solo per screenshot, overview, app a schermo intero o quando un modal espanso e aperto (per dismiss al click esterno)
        Region {
            intersection: Intersection.Combine
            x: 0
            y: 0
            width: (root.screenshotSnippingActive || root.overviewVisible || islandContainer.settingsAppLayerVisible || islandContainer.screenshotEditorLayerVisible || expandedModalOutsideDismissArea.enabled) ? (root.screen ? root.screen.width : 1920) : 0
            height: (root.screenshotSnippingActive || root.overviewVisible || islandContainer.settingsAppLayerVisible || islandContainer.screenshotEditorLayerVisible || expandedModalOutsideDismissArea.enabled) ? (root.screen ? root.screen.height : 1080) : 0
        }

        // Input is the union of the island's visible surfaces plus a compact top
        // gesture strip. The gesture strip must not grow with expanded content.
        Region {
            intersection: Intersection.Combine
            x: Math.floor(root.topGestureInputX)
            y: 0
            width: Math.ceil(root.topGestureInputWidth)
            height: Math.ceil(root.topGestureInputHeight)
        }

        Region {
            intersection: Intersection.Combine
            x: Math.floor(root.autoHideRevealX)
            y: 0
            width: root.autoHideEnabled ? Math.ceil(root.autoHideRevealWidth) : 0
            height: root.autoHideEnabled ? Math.max(10, Math.ceil(root.autoHideRevealHeight)) : 0
        }

        Region {
            intersection: Intersection.Combine
            x: Math.floor(mainCapsule.x)
            y: Math.floor(mainCapsule.y)
            width: Math.ceil(mainCapsule.width)
            height: Math.ceil(mainCapsule.height)
        }

        Region {
            intersection: Intersection.Combine
            x: Math.floor(powerMenuLoader.x)
            y: Math.floor(powerMenuLoader.y)
            width: (powerMenuLoader.visible && powerMenuLoader.width > 0) ? Math.ceil(powerMenuLoader.width) : 0
            height: (powerMenuLoader.visible && powerMenuLoader.height > 0) ? Math.ceil(powerMenuLoader.height) : 0
        }

        Region {
            intersection: Intersection.Combine
            x: Math.floor(notificationLoader.x)
            y: Math.floor(notificationLoader.y)
            width: (notificationLoader.visible && notificationLoader.width > 0) ? Math.ceil(notificationLoader.width) : 0
            height: (notificationLoader.visible && notificationLoader.height > 0) ? Math.ceil(notificationLoader.height) : 0
        }

        Region {
            intersection: Intersection.Combine
            x: Math.floor(screenshotPreviewLoader.x)
            y: Math.floor(screenshotPreviewLoader.y)
            width: (screenshotPreviewLoader.visible && screenshotPreviewLoader.width > 0) ? Math.ceil(screenshotPreviewLoader.width) : 0
            height: (screenshotPreviewLoader.visible && screenshotPreviewLoader.height > 0) ? Math.ceil(screenshotPreviewLoader.height) : 0
        }

        Region {
            intersection: Intersection.Combine
            x: Math.floor(reloadLoader.x)
            y: Math.floor(reloadLoader.y)
            width: (reloadLoader.visible && reloadLoader.width > 0) ? Math.ceil(reloadLoader.width) : 0
            height: (reloadLoader.visible && reloadLoader.height > 0) ? Math.ceil(reloadLoader.height) : 0
        }

        Region {
            intersection: Intersection.Combine
            x: Math.floor(applicationLauncherLoader.x)
            y: Math.floor(applicationLauncherLoader.y)
            width: (applicationLauncherLoader.visible && applicationLauncherLoader.width > 0) ? Math.ceil(applicationLauncherLoader.width) : 0
            height: (applicationLauncherLoader.visible && applicationLauncherLoader.height > 0) ? Math.ceil(applicationLauncherLoader.height) : 0
        }

        Region {
            intersection: Intersection.Combine
            x: Math.floor(topAnchorProxy.x)
            y: Math.floor(topAnchorProxy.y)
            width: (topAnchorProxy.visible && topAnchorProxy.width > 0) ? Math.ceil(topAnchorProxy.width) : 0
            height: (topAnchorProxy.visible && topAnchorProxy.width > 0) ? Math.ceil(topAnchorProxy.height) : 0
        }

        Region {
            intersection: Intersection.Combine
            x: workspaceFloatingIsland ? Math.floor(workspaceFloatingIsland.x) : 0
            y: workspaceFloatingIsland ? Math.floor(workspaceFloatingIsland.y) : 0
            width: (workspaceFloatingIsland && workspaceFloatingIsland.visible) ? Math.ceil(workspaceFloatingIsland.width) : 0
            height: (workspaceFloatingIsland && workspaceFloatingIsland.visible) ? Math.ceil(workspaceFloatingIsland.height) : 0
        }

        Region {
            intersection: Intersection.Combine
            x: musicFloatingIsland ? Math.floor(musicFloatingIsland.x) : 0
            y: musicFloatingIsland ? Math.floor(musicFloatingIsland.y) : 0
            width: (musicFloatingIsland && musicFloatingIsland.visible) ? Math.ceil(musicFloatingIsland.width) : 0
            height: (musicFloatingIsland && musicFloatingIsland.visible) ? Math.ceil(musicFloatingIsland.height) : 0
        }

        Region {
            intersection: Intersection.Combine
            x: headphonesFloatingIsland ? Math.floor(headphonesFloatingIsland.x) : 0
            y: headphonesFloatingIsland ? Math.floor(headphonesFloatingIsland.y) : 0
            width: (headphonesFloatingIsland && headphonesFloatingIsland.visible) ? Math.ceil(headphonesFloatingIsland.width) : 0
            height: (headphonesFloatingIsland && headphonesFloatingIsland.visible) ? Math.ceil(headphonesFloatingIsland.height) : 0
        }

        Region {
            intersection: Intersection.Combine
            x: callFloatingIsland ? Math.floor(callFloatingIsland.x) : 0
            y: callFloatingIsland ? Math.floor(callFloatingIsland.y) : 0
            width: (callFloatingIsland && callFloatingIsland.visible) ? Math.ceil(callFloatingIsland.width) : 0
            height: (callFloatingIsland && callFloatingIsland.visible) ? Math.ceil(callFloatingIsland.height) : 0
        }

        Region {
            intersection: Intersection.Combine
            x: Math.floor(fileShelfBubble.x)
            y: Math.floor(fileShelfBubble.y)
            width: fileShelfBubble.visible ? Math.ceil(fileShelfBubble.width) : 0
            height: fileShelfBubble.visible ? Math.ceil(fileShelfBubble.height) : 0
        }

        // Add existing detail shells
        Region {
            intersection: Intersection.Combine
            x: Math.floor(wifiConnectivityDetailShell.x)
            y: Math.floor(wifiConnectivityDetailShell.y)
            width: wifiConnectivityDetailShell.visible ? Math.ceil(wifiConnectivityDetailShell.width) : 0
            height: wifiConnectivityDetailShell.visible ? Math.ceil(wifiConnectivityDetailShell.height) : 0
        }

        Region {
            intersection: Intersection.Combine
            x: Math.floor(bluetoothConnectivityDetailShell.x)
            y: Math.floor(bluetoothConnectivityDetailShell.y)
            width: bluetoothConnectivityDetailShell.visible ? Math.ceil(bluetoothConnectivityDetailShell.width) : 0
            height: bluetoothConnectivityDetailShell.visible ? Math.ceil(bluetoothConnectivityDetailShell.height) : 0
        }

        Region {
            intersection: Intersection.Combine
            x: Math.floor(powerConnectivityDetailShell.x)
            y: Math.floor(powerConnectivityDetailShell.y)
            width: powerConnectivityDetailShell.visible ? Math.ceil(powerConnectivityDetailShell.width) : 0
            height: powerConnectivityDetailShell.visible ? Math.ceil(powerConnectivityDetailShell.height) : 0
        }

        Region {
            intersection: Intersection.Combine
            x: (trayFloatingIsland && trayFloatingIsland.visible) ? Math.floor(Math.min(trayFloatingIsland.x, mainCapsule.x) - 15) : 0
            y: (trayFloatingIsland && trayFloatingIsland.visible) ? Math.floor(mainCapsule.y + mainCapsule.height - 4) : 0
            width: (trayFloatingIsland && trayFloatingIsland.visible) ? Math.ceil(Math.max(trayFloatingIsland.width, mainCapsule.width) + 30) : 0
            height: (trayFloatingIsland && trayFloatingIsland.visible) ? Math.ceil(trayFloatingIsland.y + trayFloatingIsland.height - (mainCapsule.y + mainCapsule.height) + 12) : 0
        }

        Region {
            intersection: Intersection.Combine
            x: (trayFloatingIsland && trayFloatingIsland.visible && trayFloatingIsland.menuVisible) ? Math.floor(trayFloatingIsland.menuX) : 0
            y: (trayFloatingIsland && trayFloatingIsland.visible && trayFloatingIsland.menuVisible) ? Math.floor(trayFloatingIsland.menuY) : 0
            width: (trayFloatingIsland && trayFloatingIsland.visible && trayFloatingIsland.menuVisible) ? Math.ceil(trayFloatingIsland.menuWidth) : 0
            height: (trayFloatingIsland && trayFloatingIsland.visible && trayFloatingIsland.menuVisible) ? Math.ceil(trayFloatingIsland.menuHeight) : 0
        }

        Region {
            intersection: Intersection.Combine
            x: (themeFloatingIsland && themeFloatingIsland.visible) ? Math.floor(Math.min(themeFloatingIsland.x, mainCapsule.x)) : 0
            y: (themeFloatingIsland && themeFloatingIsland.visible) ? Math.floor(mainCapsule.y + mainCapsule.height) : 0
            width: (themeFloatingIsland && themeFloatingIsland.visible) ? Math.ceil(Math.max(themeFloatingIsland.width, mainCapsule.width)) : 0
            height: (themeFloatingIsland && themeFloatingIsland.visible) ? Math.ceil(themeFloatingIsland.y + themeFloatingIsland.height - (mainCapsule.y + mainCapsule.height)) : 0
        }

    }

    Behavior on animatedBalanceOffset {
        NumberAnimation {
            duration: 380
            easing.type: Easing.OutQuint
        }

    }

    Behavior on autoHideProgress {
        NumberAnimation {
            duration: root.autoHideTargetVisible ? 120 : 300
            easing.type: root.autoHideTargetVisible ? Easing.OutCubic : Easing.InCubic
        }

    }

    Behavior on exclusiveZoneProgress {
        NumberAnimation {
            duration: root.exclusiveZoneTargetActive ? 120 : 300
            easing.type: root.exclusiveZoneTargetActive ? Easing.OutCubic : Easing.InCubic
        }

    }

}
