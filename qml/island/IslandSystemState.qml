import QtQuick
import IslandBackend
import Quickshell.Io
import Quickshell.Services.Pipewire

Item {
    id: root

    visible: false
    width: 0
    height: 0

    signal transientRequested(string icon, real progress, string text)
    signal chargingAlertRequested(bool isCharging, int capacity)
    signal lowBatteryAlertRequested(int capacity)
    signal muteAlertRequested(bool isMuted)

    property var configuredLeftSwipeItems: []
    property string timeText: "00:00"
    property string dateText: "Mon, Jan 01"
    property string currentTrack: ""
    property string currentArtUrl: ""
    property int currentWorkspace: 1
    property bool customSwipeActive: false
    property bool lyricsCavaActive: false

    readonly property var configuredLeftSwipeIds: buildNormalizedSwipeItemIds(configuredLeftSwipeItems)
    readonly property bool usesSystemStatsModule: configuredLeftSwipeIds.indexOf("cpu") !== -1
        || configuredLeftSwipeIds.indexOf("ram") !== -1
    readonly property bool usesStorageModule: configuredLeftSwipeIds.indexOf("storage") !== -1
    readonly property bool usesCavaModule: configuredLeftSwipeIds.indexOf("cava") !== -1
    readonly property bool hasCustomLeftItems: customLeftItems.length > 0
    readonly property string systemServicesClientId: "island-system-state-" + Math.random().toString(36).slice(2)
    readonly property string defaultStatusIcon: "\ud83c\udfa7"
    readonly property string volumeStatusIcon: "\u{F057E}"
    readonly property string muteStatusIcon: "\u{F075F}"
    readonly property string brightnessLowStatusIcon: "\u{F00DE}"
    readonly property string brightnessMediumStatusIcon: "\u{F00DF}"
    readonly property string brightnessHighStatusIcon: "\u{F00E0}"
    readonly property string chargingStatusIcon: "\uf0e7"
    readonly property string dischargingStatusIcon: "\uf244"
    readonly property string cpuStatusIcon: "\u{F035B}"
    readonly property string ramStatusIcon: "\u{F061A}"
    readonly property string bluetoothStatusIcon: "\u{F02CB}"

    property bool hasBatteryHardware: true
    readonly property bool hasBattery: {
        if (SysBackend.hasBattery !== undefined) {
            return SysBackend.hasBattery && hasBatteryHardware;
        }
        return hasBatteryHardware && batteryCapacity >= 0;
    }

    property int batteryCapacity: SysBackend.batteryCapacity
    property bool isCharging: SysBackend.batteryStatus === "Charging" || SysBackend.batteryStatus === "Full"
    property real currentVolume: -1
    property bool isMuted: false
    property real currentBrightness: -1
    property real currentCpuUsage: -1
    property real currentRamUsage: -1
    property var cavaLevels: [0, 0, 0, 0, 0, 0, 0, 0]
    property real currentStorageUsage: -1
    readonly property string storageStatusIcon: "\u{F1C0}"
    property var customLeftItems: []

    property string _lastChargeStatus: SysBackend.batteryStatus
    property string _pendingVolType: ""
    property real _pendingVolVal: 0.0
    property string _lastVolType: ""
    property real _lastVolVal: -1.0
    property bool _bluetoothVolumeSuppressed: false
    property real _pendingBrightnessValue: 0.0
    property string _customLeftItemsSignature: ""
    property int _lastLowBatteryAlertCapacity: -1
    property bool _muteInitialized: false
    property bool _volInitialized: false
    property bool _brightnessInitialized: false

    onConfiguredLeftSwipeIdsChanged: {
        syncCustomLeftItems();
        refreshMissingValues();
        updateCavaSubscription();
    }
    onUsesSystemStatsModuleChanged: refreshMissingValues()
    onUsesStorageModuleChanged: refreshMissingValues()
    onUsesCavaModuleChanged: updateCavaSubscription()
    onCustomSwipeActiveChanged: updateCavaSubscription()
    onLyricsCavaActiveChanged: updateCavaSubscription()
    onBatteryCapacityChanged: syncCustomLeftItems()
    onIsChargingChanged: syncCustomLeftItems()
    onHasBatteryChanged: syncCustomLeftItems()
    onCurrentVolumeChanged: syncCustomLeftItems()
    onIsMutedChanged: syncCustomLeftItems()
    onCurrentBrightnessChanged: syncCustomLeftItems()
    onCurrentCpuUsageChanged: syncCustomLeftItems()
    onCurrentRamUsageChanged: syncCustomLeftItems()
    onCurrentStorageUsageChanged: syncCustomLeftItems()
    onCurrentWorkspaceChanged: syncCustomLeftItems()
    onTimeTextChanged: syncCustomLeftItems()
    onDateTextChanged: syncCustomLeftItems()
    onCurrentTrackChanged: syncCustomLeftItems()
    onCurrentArtUrlChanged: syncCustomLeftItems()
    Component.onCompleted: {
        syncCustomLeftItems();
        refreshMissingValues();
        updateCavaSubscription();
    }

    Component.onDestruction: {
        SystemServices.setCavaClientActive(systemServicesClientId, false);
    }

    function statusIcon(name) {
        switch (name) {
        case "default":
            return defaultStatusIcon;
        case "volume":
            return volumeStatusIcon;
        case "mute":
            return muteStatusIcon;
        case "brightnessLow":
            return brightnessLowStatusIcon;
        case "brightnessMedium":
            return brightnessMediumStatusIcon;
        case "brightnessHigh":
            return brightnessHighStatusIcon;
        case "charging":
            return chargingStatusIcon;
        case "discharging":
            return dischargingStatusIcon;
        case "cpu":
            return cpuStatusIcon;
        case "ram":
            return ramStatusIcon;
        case "bluetooth":
            return bluetoothStatusIcon;
        default:
            return "";
        }
    }

    function normalizeSwipeItemId(rawId) {
        return String(rawId === undefined || rawId === null ? "" : rawId).trim().toLowerCase();
    }

    function listValues(rawItems) {
        if (!rawItems)
            return [];
        if (Array.isArray(rawItems))
            return rawItems;

        const length = Number(rawItems.length);
        if (!isFinite(length) || length < 0)
            return [];

        const resolved = [];
        for (let index = 0; index < Math.floor(length); index++)
            resolved.push(rawItems[index]);
        return resolved;
    }

    function formatPercentText(value) {
        return Math.round(Math.max(0, value) * 100) + "%";
    }

    function clamp01(value) {
        return Math.max(0, Math.min(1, value));
    }

    function brightnessStatusIcon(value) {
        if (value < 0.3) return statusIcon("brightnessLow");
        if (value < 0.7) return statusIcon("brightnessMedium");
        return statusIcon("brightnessHigh");
    }

    function refreshMissingValues() {
        if (currentBrightness < 0)
            SystemServices.requestBrightness();
        if (currentVolume < 0)
            SystemServices.requestVolume();
        if (usesSystemStatsModule)
            SystemServices.requestSystemStats();
        if (usesStorageModule)
            storagePollTimer.restart();
    }

    function updateCavaSubscription() {
        const active = (usesCavaModule && customSwipeActive) || lyricsCavaActive;
        SystemServices.setCavaClientActive(systemServicesClientId, active);
        if (active)
            cavaLevels = SystemServices.cavaLevels;
    }

    function buildNormalizedSwipeItemIds(rawItems) {
        const source = listValues(rawItems);
        const resolved = [];
        const seen = {};

        for (let index = 0; index < source.length; index++) {
            const itemId = normalizeSwipeItemId(source[index]);
            if (itemId === "" || seen[itemId]) continue;
            seen[itemId] = true;
            resolved.push(itemId);
        }

        return resolved;
    }

    function buildCustomSwipeItem(itemId) {
        switch (itemId) {
        case "time":
            return { id: itemId, icon: "", text: timeText };
        case "date":
            return { id: itemId, icon: "", text: dateText };
        case "battery":
            if (!root.hasBattery || batteryCapacity < 0) return null;
            return {
                id: itemId,
                kind: "battery",
                level: Math.max(0, Math.min(100, batteryCapacity)),
                isCharging: isCharging,
                icon: "",
                text: Math.max(0, batteryCapacity) + "%"
            };
        case "volume":
            if (currentVolume < 0) return null;
            return {
                id: itemId,
                icon: isMuted ? statusIcon("mute") : statusIcon("volume"),
                text: formatPercentText(currentVolume)
            };
        case "brightness":
            if (currentBrightness < 0) return null;
            return {
                id: itemId,
                icon: brightnessStatusIcon(currentBrightness),
                text: formatPercentText(currentBrightness)
            };
        case "workspace":
            return { id: itemId, icon: "", text: "Workspace " + currentWorkspace };
        case "cpu":
            return {
                id: itemId,
                icon: statusIcon("cpu"),
                text: currentCpuUsage >= 0 ? formatPercentText(currentCpuUsage) : "--%"
            };
        case "ram":
            return {
                id: itemId,
                icon: statusIcon("ram"),
                text: currentRamUsage >= 0 ? formatPercentText(currentRamUsage) : "--%"
            };
        case "cava":
            return { id: itemId, kind: "cava" };
        case "albumcover":
            return {
                id: itemId,
                kind: "albumArt",
                icon: "",
                text: "",
                artUrl: currentArtUrl
            };
        case "trackname":
            return {
                id: itemId,
                kind: "trackName",
                icon: "",
                text: currentTrack !== "" ? currentTrack : "No music playing"
            };
        case "storage":
            return {
                id: itemId,
                icon: storageStatusIcon,
                text: currentStorageUsage >= 0 ? Math.round(currentStorageUsage) + "%" : "--%"
            };
        default:
            return null;
        }
    }

    function buildCustomSwipeItems(itemIds) {
        const source = listValues(itemIds);
        const resolved = [];

        for (let index = 0; index < source.length; index++) {
            const itemId = String(source[index] || "");
            if (itemId === "") continue;

            const nextItem = buildCustomSwipeItem(itemId);
            if (nextItem) resolved.push(nextItem);
        }

        return resolved;
    }

    function customSwipeItemsSignature(items) {
        const source = listValues(items);
        let signature = "";

        for (let index = 0; index < source.length; index++) {
            const item = source[index] || {};
            signature += String(item.id || "")
                + "\u001f" + String(item.kind || "")
                + "\u001f" + String(item.icon || "")
                + "\u001f" + String(item.text || "")
                + "\u001f" + String(item.artUrl || "")
                + "\u001f" + String(item.level === undefined ? "" : item.level)
                + "\u001f" + String(item.isCharging === undefined ? "" : item.isCharging)
                + "\u001e";
        }

        return signature;
    }

    function syncCustomLeftItems() {
        const nextItems = buildCustomSwipeItems(configuredLeftSwipeIds);
        const nextSignature = customSwipeItemsSignature(nextItems);
        if (nextSignature === _customLeftItemsSignature)
            return;

        _customLeftItemsSignature = nextSignature;
        customLeftItems = nextItems;
    }

    Timer {
        id: bluetoothVolumeSuppressionTimer

        interval: 2000

        onTriggered: root._bluetoothVolumeSuppressed = false
    }

    Timer {
        id: volumeDebounce

        interval: 16

        onTriggered: {
            if (root._bluetoothVolumeSuppressed) return;
            if (root._pendingVolType !== root._lastVolType
                    || Math.abs(root._pendingVolVal - root._lastVolVal) > 0.001) {
                root._lastVolType = root._pendingVolType;
                root._lastVolVal = root._pendingVolVal;
                root.transientRequested(
                    root._pendingVolType === "MUTE" ? root.statusIcon("mute") : root.statusIcon("volume"),
                    root._pendingVolVal,
                    ""
                );
            }
        }
    }

    Timer {
        id: brightnessDebounce

        interval: 16

        onTriggered: root.transientRequested(
            root.brightnessStatusIcon(root._pendingBrightnessValue),
            root._pendingBrightnessValue,
            ""
        )
    }

    Timer {
        id: systemStatsPollTimer

        interval: 3000
        repeat: true
        running: root.usesSystemStatsModule
        triggeredOnStart: true

        onTriggered: SystemServices.requestSystemStats()
    }
    Process {
        id: storagePollProcess
        command: ["df", "--output=pcent", "/"]
        running: false

        stdout: SplitParser {
            onRead: function(line) {
                const trimmed = line.trim();
                if (trimmed === "" || trimmed.indexOf("Use%") >= 0)
                    return;
                const pct = parseInt(trimmed.replace("%", ""));
                if (!isNaN(pct))
                    root.currentStorageUsage = pct;
            }
        }
    }

    Timer {
        id: storagePollTimer

        interval: 10000
        repeat: true
        running: root.usesStorageModule
        triggeredOnStart: true

        onTriggered: storagePollProcess.running = true
    }

    Process {
        id: batteryCheckProcess
        command: ["sh", "-c", "grep -qi 'Battery' /sys/class/power_supply/*/type 2>/dev/null && echo 1 || echo 0"]
        running: true
        stdout: SplitParser {
            onRead: function(line) {
                const val = line.trim();
                root.hasBatteryHardware = (val === "1");
                root.syncCustomLeftItems();
            }
        }
    }


    Connections {
        target: SystemServices

        function onBrightnessSnapshotReady(value, errorString) {
            if (errorString === "" && value >= 0)
                root.currentBrightness = root.clamp01(value);
        }

        function onVolumeSnapshotReady(value, muted, errorString) {
            if (errorString !== "" || value < 0)
                return;
            root.currentVolume = root.clamp01(value);
            root.isMuted = muted;
        }

        function onSystemStatsReady(cpuUsage, ramUsage, errorString) {
            if (errorString !== "")
                return;
            if (cpuUsage >= 0)
                root.currentCpuUsage = root.clamp01(cpuUsage);
            if (ramUsage >= 0)
                root.currentRamUsage = root.clamp01(ramUsage);
        }

        function onCavaLevelsChanged() {
            root.cavaLevels = SystemServices.cavaLevels;
        }
    }

    readonly property var pwSink: Pipewire.defaultAudioSink
    readonly property var pwAudio: pwSink ? pwSink.audio : null
    readonly property bool pwAudioReady: Boolean(pwSink && pwSink.ready && pwAudio)

    PwObjectTracker {
        objects: root.pwSink ? [root.pwSink] : []
    }

    Connections {
        target: root.pwSink

        function onReadyChanged() {
            if (root.pwAudioReady) {
                const v = root.clamp01(Number(root.pwAudio.volume));
                const m = Boolean(root.pwAudio.muted);
                root._volInitialized = true;
                root._muteInitialized = true;
                root._lastVolType = m ? "MUTE" : "VOL";
                root._lastVolVal = v;
                root._pendingVolType = root._lastVolType;
                root._pendingVolVal = v;
                root.currentVolume = v;
                root.isMuted = m;
            }
        }
    }

    Connections {
        target: root.pwAudio

        function onVolumeChanged() {
            if (!root.pwAudioReady)
                return;
            const rawVol = Number(root.pwAudio.volume);
            if (isNaN(rawVol))
                return;
            const v = root.clamp01(rawVol);
            const m = Boolean(root.pwAudio.muted);
            if (!root._volInitialized) {
                root._volInitialized = true;
                root._muteInitialized = true;
                root._lastVolType = m ? "MUTE" : "VOL";
                root._lastVolVal = v;
                root.currentVolume = v;
                root.isMuted = m;
                return;
            }
            if (Math.abs(root._lastVolVal - v) <= 0.002 && root._lastVolType === (m ? "MUTE" : "VOL"))
                return;
            root._lastVolType = m ? "MUTE" : "VOL";
            root._lastVolVal = v;
            root.currentVolume = v;
            root.isMuted = m;
            if (root._bluetoothVolumeSuppressed)
                return;
            root.transientRequested(m ? root.statusIcon("mute") : root.statusIcon("volume"), v, "");
        }

        function onMutedChanged() {
            if (!root.pwAudioReady)
                return;
            const m = Boolean(root.pwAudio.muted);
            const v = root.clamp01(Number(root.pwAudio.volume));
            if (!root._muteInitialized) {
                root._muteInitialized = true;
                root.isMuted = m;
                return;
            }
            if (root.isMuted === m)
                return;
            root.isMuted = m;
            root._lastVolType = m ? "MUTE" : "VOL";
            root._lastVolVal = v;
            if (root._bluetoothVolumeSuppressed)
                return;
            root.muteAlertRequested(m);
        }
    }

    Connections {
        target: SysBackend

        function onVolumeChanged(volPercentage, isMuted) {
            // Native PipeWire handles volume instantaneously (<1ms); only use SysBackend as fallback
            if (root.pwAudioReady)
                return;

            const nextVolType = isMuted ? "MUTE" : "VOL";
            const nextVolValue = root.clamp01(volPercentage / 100.0);

            if (!root._volInitialized) {
                root._volInitialized = true;
                root._muteInitialized = true;
                root._lastVolType = nextVolType;
                root._lastVolVal = nextVolValue;
                root._pendingVolType = nextVolType;
                root._pendingVolVal = nextVolValue;
                root.currentVolume = nextVolValue;
                root.isMuted = isMuted;
                return;
            }

            const muteToggled = root._muteInitialized && (root.isMuted !== isMuted);
            const unchanged = root.isMuted === isMuted
                && Math.abs(root.currentVolume - nextVolValue) <= 0.001
                && root._pendingVolType === nextVolType
                && Math.abs(root._pendingVolVal - nextVolValue) <= 0.001;

            root._muteInitialized = true;
            root.isMuted = isMuted;

            if (muteToggled) {
                root.muteAlertRequested(isMuted);
                return;
            }

            if (unchanged)
                return;

            root._pendingVolType = nextVolType;
            root._pendingVolVal = nextVolValue;
            root.currentVolume = nextVolValue;
            volumeDebounce.restart();
        }

        function onBatteryChanged(capacity, statusString) {
            if (!root.hasBattery)
                return;

            root.batteryCapacity = capacity;
            root.isCharging = (statusString === "Charging" || statusString === "Full");

            if (root._lastChargeStatus !== "" && root._lastChargeStatus !== statusString) {
                if (statusString === "Charging") {
                    root.chargingAlertRequested(true, capacity);
                } else if (statusString === "Discharging") {
                    root.chargingAlertRequested(false, capacity);
                }
            }
            root._lastChargeStatus = statusString;

            // Low Battery Alert: Trigger alert at <= 20% and <= 10% when discharging
            if (!root.isCharging && capacity > 0) {
                if (capacity <= 20 && (root._lastLowBatteryAlertCapacity > 20 || root._lastLowBatteryAlertCapacity === -1)) {
                    root._lastLowBatteryAlertCapacity = capacity;
                    root.lowBatteryAlertRequested(capacity);
                } else if (capacity <= 10 && root._lastLowBatteryAlertCapacity > 10) {
                    root._lastLowBatteryAlertCapacity = capacity;
                    root.lowBatteryAlertRequested(capacity);
                } else if (capacity > 25) {
                    root._lastLowBatteryAlertCapacity = -1;
                }
            } else if (root.isCharging) {
                root._lastLowBatteryAlertCapacity = -1;
            }
        }

        function onBrightnessChanged(value) {
            if (!root._brightnessInitialized) {
                root._brightnessInitialized = true;
                root._pendingBrightnessValue = value;
                root.currentBrightness = value;
                return;
            }
            root._pendingBrightnessValue = value;
            root.currentBrightness = value;
            root.transientRequested(root.brightnessStatusIcon(value), value, "");
        }

        function onBluetoothChanged(isConnected) {
            root._bluetoothVolumeSuppressed = true;
            bluetoothVolumeSuppressionTimer.restart();
            if (isConnected)
                return;

            root.transientRequested(root.statusIcon("bluetooth"), -1.0, "Disconnected");
        }
    }
}
