import IslandBackend
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Polkit
import Quickshell.Services.Notifications
import "qml/config"
import "qml/background"
import "qml/settings"

Scope {
    id: shellRoot

    readonly property string homeDir: Quickshell.env("HOME") || "/home/" + (Quickshell.env("USER") || "user")
    readonly property alias dynamicConfig: dynamicConfig
    readonly property bool screenRecordingActive: SystemServices.screenRecordingActive
    property bool focusEnabled: false
    property bool nightLightEnabled: false
    property bool shuttingDown: false
    property bool islandAutoHideRuntimeEnabled: true
    readonly property var userConfig: UserConfig
    readonly property alias polkitAgent: polkitAgent
    property string lastNotificationKey: ""
    property real lastNotificationTime: 0

    // ── Under-window screenshot coordinator ───────────────────────────
    property bool screenshotSnippingUnderActive: false
    property bool screenshotFlyingUnderActive: false
    property bool screenshotCapturing: false
    property real screenshotSnipX: 0
    property real screenshotSnipY: 0
    property real screenshotSnipW: 0
    property real screenshotSnipH: 0
    property real screenshotTargetX: 0
    property real screenshotTargetY: 0
    property real screenshotTargetW: 0
    property real screenshotTargetH: 0
    property string screenshotTempPath: ""

    function notifySnipStarted() {
        screenshotSnippingUnderActive = false;
    }

    function notifySnipCancelled() {
        screenshotSnippingUnderActive = false;
        screenshotFlyingUnderActive = false;
    }

    function notifySnipCaptured(x, y, w, h, tx, ty, tw, th, filePath) {
        screenshotSnippingUnderActive = false;
        screenshotFlyingUnderActive = false;
        forEachWindow((w) => {
            if (w && w.handleScreenshotImageLanded)
                w.handleScreenshotImageLanded();
        });
    }

    function notifySnipFlightFinished() {
        screenshotFlyingUnderActive = false;
        forEachWindow((w) => {
            if (w && w.handleScreenshotImageLanded)
                w.handleScreenshotImageLanded();
        });
    }

    function forEachBackgroundWindow(callback) {
        const windows = backgroundVariants.instances ? backgroundVariants.instances : [];
        for (let index = 0; index < windows.length; index++) {
            const window = windows[index];
            if (window)
                callback(window);
        }
    }

    function notifyScreenshotFileReady(path) {
        screenshotTempPath = path;
        forEachBackgroundWindow((bg) => {
            if (bg && bg.refreshUnderFlightImage)
                bg.refreshUnderFlightImage(path);
        });
    }

    property bool settingsAppOpen: false

    LazyLoader {
        id: settingsAppWindowLoader
        active: shellRoot.settingsAppOpen
        component: SettingsAppWindow {
            dynamicConfig: shellRoot.dynamicConfig
            visible: true
            onVisibleChanged: {
                if (!visible)
                    shellRoot.settingsAppOpen = false;
            }
        }
    }
    readonly property var settingsAppWindow: settingsAppWindowLoader.item

    function openSettingsAppWindow() {
        shellRoot.settingsAppOpen = true;
        const win = settingsAppWindowLoader.item;
        if (win) {
            win.visible = true;
            if (win.minimized)
                win.minimized = false;
        }
    }

    function toggleSettingsAppWindow() {
        shellRoot.settingsAppOpen = !shellRoot.settingsAppOpen;
        const win = settingsAppWindowLoader.item;
        if (win) {
            win.visible = shellRoot.settingsAppOpen;
            if (win.visible && win.minimized)
                win.minimized = false;
        }
    }

    function showPolkitPromptAll() {
        shellRoot.forEachWindow((window) => {
            if (window && window.showPolkitPrompt)
                window.showPolkitPrompt();

        });
    }

    function handlePolkitFinishedAll() {
        shellRoot.forEachWindow((window) => {
            if (window && window.handlePolkitFinished)
                window.handlePolkitFinished();
            else if (window && window.closePolkitPrompt)
                window.closePolkitPrompt();
        });
    }

    function closePolkitPromptAll() {
        shellRoot.forEachWindow((window) => {
            if (window && window.closePolkitPrompt)
                window.closePolkitPrompt();

        });
    }

    function forEachWindow(callback) {
        const windows = panelVariants.instances ? panelVariants.instances : [];
        for (let index = 0; index < windows.length; index++) {
            const window = windows[index];
            if (window)
                callback(window);

        }
    }

    function showReloadAll(failed, errorString) {
        shellRoot.forEachWindow((window) => {
            if (window && window.showReload)
                window.showReload(failed, errorString);

        });
    }

    function showNotificationAll(appName, summary, body, icon, customColor) {
        if (focusEnabled)
            return ;

        const now = Date.now();
        const key = (appName || "") + "|" + (summary || "") + "|" + (body || "");
        if (key === lastNotificationKey && (now - lastNotificationTime) < 1800)
            return ;

        lastNotificationKey = key;
        lastNotificationTime = now;
        shellRoot.forEachWindow((window) => {
            if (window && window.showNotification)
                window.showNotification(appName, summary, body, icon, customColor);

        });
    }

    function handleIncomingNotification(appName, summary, body, icon, customColor) {
        let app = String(appName || "");
        const lowerApp = app.toLowerCase();
        const lowerSummary = String(summary || "").toLowerCase();
        const lowerBody = String(body || "").toLowerCase();

        // Detect app from summary/body if appName is empty or generic
        if (app === "" || lowerApp === "notification" || lowerApp === "notify-send") {
            if (lowerSummary.indexOf("whatsapp") !== -1 || lowerBody.indexOf("whatsapp") !== -1)
                app = "WhatsApp";
            else if (lowerSummary.indexOf("discord") !== -1 || lowerBody.indexOf("discord") !== -1)
                app = "Discord";
            else if (lowerSummary.indexOf("telegram") !== -1 || lowerBody.indexOf("telegram") !== -1)
                app = "Telegram";
            else if (lowerSummary.indexOf("spotify") !== -1 || lowerBody.indexOf("spotify") !== -1)
                app = "Spotify";
            else if (lowerApp === "notify-send" || app === "")
                app = "Notifica";
        }

        if (lowerApp.indexOf("screenshot") !== -1 || lowerSummary.indexOf("screenshot") !== -1) {
            const match = String(body || "").match(/(?:\/[^\s\n\r"']+\.(?:png|jpg|jpeg|webp))/);
            const rawIcon = String(icon || "").trim();
            const imgPath = (match && match[0]) ? match[0] : ((rawIcon.startsWith("/") || rawIcon.startsWith("file://")) ? rawIcon : "");
            const pathToSend = imgPath || icon || "";
            shellRoot.showNotificationAll(app || "Screenshot", summary || I18n.tr("Screenshot catturato"), body || I18n.tr("Copiato negli appunti"), pathToSend, customColor || "#ff9f0a");
            return ;
        }

        if (lowerApp.indexOf("discord") !== -1 || lowerApp.indexOf("vesktop") !== -1 || lowerApp.indexOf("armcord") !== -1) {
            if (lowerSummary.indexOf("persa") !== -1 || lowerBody.indexOf("persa") !== -1 || lowerSummary.indexOf("missed") !== -1 || lowerBody.indexOf("missed") !== -1 || lowerSummary.indexOf("terminat") !== -1 || lowerBody.indexOf("terminat") !== -1 || lowerSummary.indexOf("ended") !== -1 || lowerBody.indexOf("ended") !== -1 || lowerSummary.indexOf("annullat") !== -1 || lowerBody.indexOf("annullat") !== -1 || lowerSummary.indexOf("rifiutat") !== -1 || lowerBody.indexOf("rifiutat") !== -1 || lowerSummary.indexOf("chiusa") !== -1 || lowerBody.indexOf("chiusa") !== -1) {
                shellRoot.closeDiscordCallAll();
                return ;
            }
            if (lowerSummary.indexOf("call") !== -1 || lowerSummary.indexOf("chiamat") !== -1 || lowerBody.indexOf("call") !== -1 || lowerBody.indexOf("chiamat") !== -1 || lowerSummary.indexOf("incoming") !== -1 || lowerBody.indexOf("incoming") !== -1) {
                const caller = summary || "Discord";
                const sub = body || I18n.tr("Chiamata in arrivo...");
                shellRoot.showDiscordCallAll(caller, sub, "");
                avatarResolverProc.pendingCaller = caller;
                avatarResolverProc.pendingSubtitle = sub;
                avatarResolverProc.command = [shellRoot.homeDir + "/.config/quickshell/dynamic-island/scripts/resolve_discord_avatar.py", caller];
                avatarResolverProc.running = false;
                avatarResolverProc.running = true;
                return ;
            }
        }

        shellRoot.showNotificationAll(app, summary, body, icon || "", customColor || "");
    }

    function showScreenshotPreviewAll(filePath) {
        shellRoot.forEachWindow((window) => {
            if (window && window.showScreenshotPreview)
                window.showScreenshotPreview(filePath);
        });
    }

    function startScreenshotSnippingAll() {
        shellRoot.forFocusedWindow((window) => {
            if (window && window.startScreenshotSnipping)
                window.startScreenshotSnipping();
        });
    }

    function showScreenshotEditorAll(filePath) {
        shellRoot.forEachWindow((window) => {
            if (window && window.openScreenshotEditor)
                window.openScreenshotEditor(filePath);
        });
    }

    function showChargingAll(capacity, isCharging) {
        shellRoot.forEachWindow((window) => {
            if (window && window.showCharging)
                window.showCharging(capacity, isCharging);

        });
    }

    function showLowBatteryAll(capacity) {
        shellRoot.forEachWindow((window) => {
            if (window && window.showLowBattery)
                window.showLowBattery(capacity);

        });
    }

    function showSilentRingAll(isMuted) {
        shellRoot.forEachWindow((window) => {
            if (window && window.showSilentRing)
                window.showSilentRing(isMuted);

        });
    }

    function showDiscordCallAll(callerName, subtitle, avatarUrl) {
        shellRoot.forEachWindow((window) => {
            if (window && window.showDiscordCall)
                window.showDiscordCall(callerName, subtitle, avatarUrl);

        });
    }

    function closeDiscordCallAll() {
        shellRoot.forEachWindow((window) => {
            if (window && window.closeDiscordCall)
                window.closeDiscordCall();

        });
    }

    function anyOverviewOpen() {
        if (CompositorBackend.compositor === "niri")
            return false;

        const windows = panelVariants.instances ? panelVariants.instances : [];
        for (let index = 0; index < windows.length; index++) {
            const window = windows[index];
            if (window && window.overviewPhase !== "closed")
                return true;

        }
        return false;
    }

    function prepareOverviewAll() {
        if (CompositorBackend.compositor === "niri")
            return ;

        shellRoot.forEachWindow((window) => {
            return window.prepareOverview();
        });
    }

    function cancelPreparedOverviewAll() {
        if (CompositorBackend.compositor === "niri")
            return ;

        shellRoot.forEachWindow((window) => {
            return window.cancelPreparedOverview();
        });
    }

    function openOverviewAll() {
        if (CompositorBackend.compositor === "niri")
            return ;

        shellRoot.forEachWindow((window) => {
            return window.openOverview();
        });
    }

    function closeOverviewAll() {
        if (CompositorBackend.compositor === "niri")
            return ;

        shellRoot.forEachWindow((window) => {
            return window.closeOverview();
        });
    }

    function toggleOverviewAll() {
        if (CompositorBackend.compositor === "niri")
            return ;

        if (shellRoot.anyOverviewOpen())
            shellRoot.closeOverviewAll();
        else
            shellRoot.openOverviewAll();
    }

    function anyIslandShown() {
        const windows = panelVariants.instances ? panelVariants.instances : [];
        for (let index = 0; index < windows.length; index++) {
            const window = windows[index];
            if (window && window.autoHideTargetVisible && !window.autoHideForcedHidden)
                return true;

        }
        return false;
    }

    function showIslandAll() {
        shellRoot.forEachWindow((window) => {
            if (window && window.showIslandWindow)
                window.showIslandWindow();

        });
    }

    function hideIslandAll() {
        shellRoot.forEachWindow((window) => {
            if (window && window.hideIslandWindow)
                window.hideIslandWindow();

        });
    }

    function toggleIslandAll() {
        if (shellRoot.anyIslandShown())
            shellRoot.hideIslandAll();
        else
            shellRoot.showIslandAll();
    }

    function refreshIslandAutoHideAll() {
        shellRoot.forEachWindow((window) => {
            if (window && window.refreshAutoHideWindow)
                window.refreshAutoHideWindow();

        });
    }

    function refreshOverviewWallpaperCaches(wallpaperPath) {
        shellRoot.forEachWindow((window) => {
            if (window && wallpaperPath !== undefined && wallpaperPath !== null && String(wallpaperPath) !== "")
                window.wallpaperPickerActiveWallpaper = String(wallpaperPath);

            if (window && window.refreshWallpaperSources)
                window.refreshWallpaperSources();

            if (window && window.prewarmWallpaperCache)
                window.prewarmWallpaperCache();

        });
    }

    function forFocusedWindow(callback) {
        const windows = panelVariants.instances ? panelVariants.instances : [];
        let fallbackWindow = null;
        for (let index = 0; index < windows.length; index++) {
            const window = windows[index];
            if (window && !fallbackWindow)
                fallbackWindow = window;

            if (window && window.monitorFocused) {
                callback(window);
                return ;
            }
        }
        if (fallbackWindow)
            callback(fallbackWindow);

    }

    Component.onDestruction: {
        shuttingDown = true;
    }
    Component.onCompleted: {
        SystemServices.ensureUserConfigAvailable();
        SystemServices.requestScreenRecordingSnapshot();
    }

    DynamicConfig {
        id: dynamicConfig
    }

    PolkitAgent {
        id: polkitAgent

        onIsActiveChanged: {
            console.log("[DynamicIsland] PolkitAgent isActive:", isActive);
            if (isActive)
                shellRoot.showPolkitPromptAll();
            else
                shellRoot.handlePolkitFinishedAll();
        }
    }

    IpcHandler {
        function toggle() {
            shellRoot.toggleOverviewAll();
        }

        function open() {
            shellRoot.openOverviewAll();
        }

        function close() {
            shellRoot.closeOverviewAll();
        }

        function refreshWallpaperCache() {
            shellRoot.refreshOverviewWallpaperCaches();
        }

        target: "overview"
    }

    IpcHandler {
        function promptScreenShareSelection(fifoPath: string) {
            shellRoot.forFocusedWindow((window) => {
                if (window && window.promptScreenShareSelection)
                    window.promptScreenShareSelection(fifoPath);

            });
        }

        function show() {
            shellRoot.showIslandAll();
        }

        function showIsland() {
            shellRoot.showIslandAll();
        }

        function open() {
            shellRoot.showIslandAll();
        }

        function reveal() {
            shellRoot.showIslandAll();
        }

        function hide() {
            shellRoot.hideIslandAll();
        }

        function toggle() {
            shellRoot.toggleIslandAll();
        }

        function enableAutoHide() {
            shellRoot.islandAutoHideRuntimeEnabled = true;
            shellRoot.refreshIslandAutoHideAll();
        }

        function disableAutoHide() {
            shellRoot.islandAutoHideRuntimeEnabled = false;
            shellRoot.showIslandAll();
        }

        function showReload(failed: bool, error: string) {
            shellRoot.showReloadAll(failed, error);
        }

        function showScreenshotPreview(filePath: string) {
            shellRoot.showScreenshotPreviewAll(filePath);
        }

        function screenshot() {
            shellRoot.startScreenshotSnippingAll();
        }

        function showScreenshotSnipping() {
            shellRoot.startScreenshotSnippingAll();
        }

        function showScreenshotEditor(filePath: string) {
            shellRoot.showScreenshotEditorAll(filePath);
        }

        function testScreenshotFly() {
            shellRoot.forEachWindow((window) => {
                if (window && window.executeSnip)
                    window.executeSnip(200, 300, 480, 270, false);
            });
        }

        function testWifiDisconnect() {
            shellRoot.showNotificationAll("Wi-Fi", "Wi-Fi disconnesso", "da TIM-94674062", "", "#ff9f0a");
        }

        function testCharging(capacity: int) {
            const cap = (capacity !== undefined && capacity > 0) ? capacity : 78;
            shellRoot.showChargingAll(cap, true);
        }

        function testLowBattery(capacity: int) {
            const cap = (capacity !== undefined && capacity > 0) ? capacity : 20;
            shellRoot.showLowBatteryAll(cap);
        }

        function testSilentRing(muted: bool) {
            const m = muted !== undefined ? muted : true;
            shellRoot.showSilentRingAll(m);
        }

        function testDiscordCall(name: string) {
            const n = (name !== undefined && name !== "") ? name : "Discord Call";
            shellRoot.showDiscordCallAll(n, "Chiamata in arrivo...", "");
            avatarResolverProc.pendingCaller = n;
            avatarResolverProc.pendingSubtitle = "Chiamata in arrivo...";
            avatarResolverProc.command = [shellRoot.homeDir + "/.config/quickshell/dynamic-island/scripts/resolve_discord_avatar.py", n];
            avatarResolverProc.running = false;
            avatarResolverProc.running = true;
        }

        function testDiscordCallWithAvatar(name: string, avatar: string) {
            const n = (name !== undefined && name !== "") ? name : "Discord Call";
            shellRoot.showDiscordCallAll(n, "Chiamata in arrivo...", avatar || "");
        }

        function incomingCall(name: string, subtitle: string, avatar: string) {
            shellRoot.showDiscordCallAll(name || "Discord Call", subtitle || "Chiamata in arrivo...", avatar || "");
        }

        function testDiscordCallOngoing(name: string) {
            const n = (name !== undefined && name !== "") ? name : "St0rm";
            shellRoot.forEachWindow((window) => {
                if (window && window.showDiscordOngoingCall)
                    window.showDiscordOngoingCall(n, "00:42", "");

            });
        }

        function acceptCall() {
            shellRoot.forEachWindow((window) => {
                if (window && window.acceptDiscordCall)
                    window.acceptDiscordCall();

            });
        }

        function declineCall() {
            shellRoot.forEachWindow((window) => {
                if (window && window.declineDiscordCall)
                    window.declineDiscordCall();

            });
        }

        function callAccepted() {
            shellRoot.forEachWindow((window) => {
                if (window && window.setDiscordCallOngoing)
                    window.setDiscordCallOngoing();

            });
        }

        function closeCall() {
            shellRoot.closeDiscordCallAll();
        }

        function endCall() {
            shellRoot.closeDiscordCallAll();
        }

        function cancelCall() {
            shellRoot.closeDiscordCallAll();
        }

        function testVolume(level: int) {
            const lvl = (level !== undefined && level >= 0) ? level : 65;
            shellRoot.forEachWindow((window) => {
                if (window && window.showOsdWindow)
                    window.showOsdWindow("", lvl / 100, "");

            });
        }

        function testBrightness(level: int) {
            const lvl = (level !== undefined && level >= 0) ? level : 80;
            shellRoot.forEachWindow((window) => {
                if (window && window.showOsdWindow)
                    window.showOsdWindow("", lvl / 100, "");

            });
        }

        function testWorkspace(ws: int) {
            const w = (ws !== undefined && ws > 0) ? ws : 2;
            shellRoot.forEachWindow((window) => {
                if (window && window.showWorkspaceWindow)
                    window.showWorkspaceWindow(w);

            });
        }

        function testPolkit() {
            shellRoot.showPolkitPromptAll();
        }

        function testPolkitSuccess() {
            shellRoot.forFocusedWindow((window) => {
                if (window && window.testPolkitSuccess)
                    window.testPolkitSuccess();
            });
        }

        function testFingerprint() {
            shellRoot.forFocusedWindow((window) => {
                if (window && window.testFingerprint)
                    window.testFingerprint();
            });
        }

        function testFingerprintSuccess() {
            shellRoot.forFocusedWindow((window) => {
                if (window && window.testFingerprintSuccess)
                    window.testFingerprintSuccess();
            });
        }

        function testFaceId() {
            shellRoot.forFocusedWindow((window) => {
                if (window && window.testFaceId)
                    window.testFaceId();
            });
        }

        function testFaceIdSuccess() {
            shellRoot.forFocusedWindow((window) => {
                if (window && window.testFaceIdSuccess)
                    window.testFaceIdSuccess();
            });
        }

        function closePolkit() {
            shellRoot.closePolkitPromptAll();
        }

        function testNotification(app: string, summary: string, body: string) {
            shellRoot.showNotificationAll(app || "WhatsApp", summary || "Nuovo messaggio da Marco", body || "Ciao, ci vediamo dopo?", "", "");
        }

        function postNotification(appName: string, summary: string, body: string, icon: string, customColor: string) {
            shellRoot.handleIncomingNotification(appName, summary, body, icon, customColor);
        }

        function testDetailPanel(kind: string, open: bool) {
            const k = (kind !== undefined && kind !== "") ? kind : "wifi";
            const o = (open !== undefined) ? open : true;
            shellRoot.forEachWindow((window) => {
                if (window && window.setConnectivityDetailWindow)
                    window.setConnectivityDetailWindow(k, o);

            });
        }

        function toggleClipboard() {
            shellRoot.forFocusedWindow((window) => {
                if (window && window.toggleClipboardWindow)
                    window.toggleClipboardWindow();

            });
        }

        function showClipboard() {
            shellRoot.forFocusedWindow((window) => {
                if (window && window.showClipboardWindow)
                    window.showClipboardWindow();

            });
        }

        function toggleSettingsApp() {
            shellRoot.toggleSettingsAppWindow();
        }

        function showSettingsApp() {
            shellRoot.openSettingsAppWindow();
        }

        function setLanguage(lang: string) {
            if (shellRoot.dynamicConfig && lang) {
                shellRoot.dynamicConfig.set("language", lang);
            }
        }

        function setSettingsCategory(catIndex: int) {
            if (settingsAppWindow && settingsAppWindow.setCategory)
                settingsAppWindow.setCategory(catIndex);
            shellRoot.forFocusedWindow((window) => {
                if (window && window.setSettingsCategory)
                    window.setSettingsCategory(catIndex);

            });
        }

        function setSettingsSubView(sub: string) {
            shellRoot.forFocusedWindow((window) => {
                if (window && window.setSettingsSubView)
                    window.setSettingsSubView(sub);

            });
        }

        function openFontBrowser(target: string) {
            shellRoot.forFocusedWindow((window) => {
                if (window && window.openSettingsFontBrowser)
                    window.openSettingsFontBrowser(target);

            });
        }

        function showClock() {
            shellRoot.forFocusedWindow((window) => {
                return window.showClockWindow();
            });
        }

        function showTimer() {
            shellRoot.forFocusedWindow((window) => {
                return window.showTimerWindow();
            });
        }

        function showCustom() {
            shellRoot.forFocusedWindow((window) => {
                return window.showCustomInfoWindow();
            });
        }

        function showLyrics() {
            shellRoot.forFocusedWindow((window) => {
                return window.showLyricsWindow();
            });
        }

        function swipeRight() {
            shellRoot.forFocusedWindow((window) => {
                return window.swipeRightWindow();
            });
        }

        function swipeLeft() {
            shellRoot.forFocusedWindow((window) => {
                return window.swipeLeftWindow();
            });
        }

        function togglePlayer() {
            shellRoot.forFocusedWindow((window) => {
                return window.togglePlayerWindow();
            });
        }

        function toggleHeadphones() {
            shellRoot.forFocusedWindow((window) => {
                return window.toggleHeadphonesWindow();
            });
        }

        function setHeadphonesHidden(hidden: bool) {
            shellRoot.forFocusedWindow((window) => {
                if (window && window.setHeadphonesHidden)
                    window.setHeadphonesHidden(hidden);
            });
        }

        function toggleControlCenter() {
            shellRoot.forFocusedWindow((window) => {
                return window.toggleControlCenterWindow();
            });
        }

        function togglePowerMenu() {
            shellRoot.forFocusedWindow((window) => {
                return window.togglePowerMenuWindow();
            });
        }

        function toggleNotificationCenter() {
            shellRoot.forFocusedWindow((window) => {
                return window.toggleNotificationCenterWindow();
            });
        }

        function toggleWallpaperPicker() {
            shellRoot.forFocusedWindow((window) => {
                return window.toggleWallpaperPickerWindow();
            });
        }

        function toggleThemePicker() {
            shellRoot.forFocusedWindow((window) => {
                return window.toggleThemePickerWindow();
            });
        }

        function toggleApplicationLauncher() {
            shellRoot.forFocusedWindow((window) => {
                return window.toggleApplicationLauncherWindow();
            });
        }

        function toggleFileShelf() {
            shellRoot.forFocusedWindow((window) => {
                return window.toggleFileShelfWindow();
            });
        }

        function toggleFocusTime() {
            shellRoot.forFocusedWindow((window) => {
                return window.toggleFocusTimeWindow();
            });
        }

        function showFocusTime() {
            shellRoot.forFocusedWindow((window) => {
                return window.showFocusTimeWindow();
            });
        }

        function testFocusTimeWeekView(weekView: bool) {
            shellRoot.forFocusedWindow((window) => {
                if (window.setFocusTimeWeekView)
                    window.setFocusTimeWeekView(weekView);
            });
        }

        function testFocusTimeApp(appClass: string) {
            shellRoot.forFocusedWindow((window) => {
                if (window.setFocusTimeSelectedApp)
                    window.setFocusTimeSelectedApp(appClass);
            });
        }

        function toggleLyrics() {
            shellRoot.forFocusedWindow((window) => {
                return window.toggleLyricsWindow();
            });
        }

        function startScreenshot() {
            shellRoot.forFocusedWindow((window) => {
                if (window && window.startScreenshotSnipping)
                    window.startScreenshotSnipping();
            });
        }

        function cancelScreenshot() {
            shellRoot.forFocusedWindow((window) => {
                if (window && window.cancelScreenshotSnipping)
                    window.cancelScreenshotSnipping();
            });
        }

        function reload() {
            try {
                Quickshell.reload(false);
            } catch (e) {
                console.log("Error calling Quickshell.reload():", e);
            }
        }

        target: "island"
    }



    Connections {
        function onReloadCompleted() {
            try {
                Quickshell.inhibitReloadPopup();
            } catch (e) {
                console.log("inhibit error:", e);
            }
            shellRoot.showReloadAll(false, "");
        }

        function onReloadFailed(error: string) {
            try {
                Quickshell.inhibitReloadPopup();
            } catch (e) {
                console.log("inhibit error:", e);
            }
            shellRoot.showReloadAll(true, error);
        }

        target: Quickshell
    }

    Process {
        id: avatarResolverProc

        property string pendingCaller: ""
        property string pendingSubtitle: ""

        running: false

        stdout: SplitParser {
            onRead: function(data) {
                const avatar = String(data || "").trim();
                if (avatar !== "")
                    shellRoot.showDiscordCallAll(avatarResolverProc.pendingCaller, avatarResolverProc.pendingSubtitle, avatar);

            }
        }

    }

    Process {
        id: discordCallMonitorProc

        command: [shellRoot.homeDir + "/.config/quickshell/dynamic-island/scripts/discord_call_monitor.py"]
        running: !shellRoot.shuttingDown
    }

    Process {
        id: notificationMonitorProc

        command: [shellRoot.homeDir + "/.config/quickshell/dynamic-island/scripts/notification_monitor.py"]
        running: !shellRoot.shuttingDown
    }

    NotificationServer {
        id: notificationServer
        keepOnReload: false
        actionsSupported: true
        bodyHyperlinksSupported: true
        bodyImagesSupported: true
        bodyMarkupSupported: true
        imageSupported: true
        persistenceSupported: true

        onNotification: function(notif) {
            shellRoot.handleIncomingNotification(
                notif.appName,
                notif.summary,
                notif.body,
                notif.appIcon || notif.image || "",
                ""
            );
        }
    }

    Connections {
        target: SystemServices
        function onNotificationReceived(appName, summary, body) {
            shellRoot.handleIncomingNotification(appName, summary, body, "", "");
        }
    }

    Variants {
        id: backgroundVariants

        model: Quickshell.screens

        BackgroundWindow {
            required property var modelData

            screen: modelData
            shellRootController: shellRoot
            dynamicConfig: shellRoot.dynamicConfig
        }
    }

    Variants {
        id: panelVariants

        model: Quickshell.screens

        DynamicIslandWindow {
            required property var modelData

            screen: modelData
            shellRootController: shellRoot
            dynamicConfig: shellRoot.dynamicConfig
        }

    }

}
