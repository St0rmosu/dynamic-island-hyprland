import IslandBackend
import QtCore
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets

FocusScope {
    id: root

    property bool showCondition: false
    property var dynamicConfig: null
    readonly property string homeDir: Quickshell.env("HOME") || "/home/" + (Quickshell.env("USER") || "user")
    property string iconFontFamily: ""
    property string textFontFamily: ""
    readonly property var userConfig: UserConfig
    property color accentColor: "#60a5fa"
    property bool pywalEnabled: (dynamicConfig && dynamicConfig.pywalEnabled !== undefined) ? dynamicConfig.pywalEnabled : userConfig.wallpaperPywalEnabled
    property bool customCommandEnabled: true
    property string customCommand: (dynamicConfig && dynamicConfig.wallpaperCustomCommand) ? dynamicConfig.wallpaperCustomCommand : (userConfig.wallpaperCustomCommand || "")
    property int transitionFps: boundedInt(userConfig.wallpaperTransitionFps, 60, 1, 240)
    property int transitionStep: boundedInt(userConfig.wallpaperTransitionStep, 5, 1, 255)
    property real transitionDuration: boundedReal(userConfig.wallpaperTransitionDuration, 3, 0, 120)
    property int transitionAngle: boundedInt(userConfig.wallpaperTransitionAngle, 45, 0, 360)
    property string transitionPosition: nonEmptyString(userConfig.wallpaperTransitionPosition, "center")
    property string transitionBezier: nonEmptyString(userConfig.wallpaperTransitionBezier, ".54,0,.34,.99")
    property string transitionWave: nonEmptyString(userConfig.wallpaperTransitionWave, "20,20")
    readonly property string activeTheme: (dynamicConfig && dynamicConfig.activeTheme && dynamicConfig.activeTheme !== "") ? dynamicConfig.activeTheme : "all"
    property string wallpaperDir: {
        if (activeTheme !== "all")
            return root.homeDir + "/.config/dynamic-island/themes/" + activeTheme;

        if (dynamicConfig && dynamicConfig.wallpaperLibrary && dynamicConfig.wallpaperLibrary !== "")
            return dynamicConfig.wallpaperLibrary;

        if (userConfig && userConfig.wallpaperLibraryPath && userConfig.wallpaperLibraryPath !== "")
            return userConfig.wallpaperLibraryPath;

        return root.homeDir + "/Sfondi";
    }
    onWallpaperDirChanged: {
        wallpapersLoaded = false;
        if (showCondition)
            startScan();
    }
    property int thumbnailWidth: 640
    property int thumbnailHeight: 360
    property int thumbnailQuality: 80
    property bool wallpapersLoaded: false
    property string activeWallpaper: ""
    property string latestAppliedWallpaper: ""
    property bool acceptingScanResults: false
    property bool closeAfterApply: false
    property bool releasingResources: false
    property var wallpaperIndexByPath: ({
    })
    property string searchQuery: ""
    property var filteredIndexByPath: ({
    })
    property var pendingThumbnails: []
    property var pendingThumbnailKeys: ({
    })
    property bool thumbnailInFlight: false
    property string inFlightThumbnailSourcePath: ""
    property string inFlightThumbnailCachePath: ""
    readonly property string effectiveActiveWallpaper: latestAppliedWallpaper !== "" ? latestAppliedWallpaper : activeWallpaper
    readonly property string cacheRoot: localPath(StandardPaths.writableLocation(StandardPaths.GenericCacheLocation)) + "/quickshell/dynamic_island/wallpaper-picker"
    readonly property string scanScript: "import hashlib,json,os,sys\n" + "cache_dir=sys.argv[1]\n" + "wallpaper_dir=os.path.expanduser(sys.argv[2])\n" + "tw,th,quality=sys.argv[3],sys.argv[4],sys.argv[5]\n" + "exts={'.jpg','.jpeg','.png','.webp','.gif','.avif','.tiff','.bmp'}\n" + "dir_hash=hashlib.sha1(wallpaper_dir.encode('utf-8','surrogateescape')).hexdigest()[:12]\n" + "index_path=os.path.join(cache_dir,'wallpapers-'+dir_hash+'.json')\n" + "os.makedirs(cache_dir,exist_ok=True)\n" + "def thumb_path(path,st):\n" + "    key='{}|{}|{}|{}x{}|q{}'.format(os.path.realpath(path),st.st_mtime_ns,st.st_size,tw,th,quality)\n" + "    return os.path.join(cache_dir,'wallpaper-'+hashlib.sha1(key.encode('utf-8','surrogateescape')).hexdigest()[:24]+'.jpg')\n" + "def record(path):\n" + "    st=os.stat(path)\n" + "    cache_path=thumb_path(path,st)\n" + "    return {'filePath':path,'fileName':os.path.basename(path),'cachePath':cache_path,'cacheAvailable':os.path.isfile(cache_path),'mtime':st.st_mtime_ns,'size':st.st_size}\n" + "def emit(phase,records):\n" + "    for rec in records:\n" + "        rec=dict(rec)\n" + "        rec['phase']=phase\n" + "        print(json.dumps(rec,separators=(',',':')),flush=True)\n" + "def valid_path(path):\n" + "    return os.path.splitext(path)[1].lower() in exts and os.path.isfile(path)\n" + "cached=[]\n" + "try:\n" + "    with open(index_path,'r',encoding='utf-8') as f:\n" + "        for item in json.load(f):\n" + "            path=item.get('filePath','')\n" + "            if valid_path(path):\n" + "                cached.append(record(path))\n" + "except Exception:\n" + "    pass\n" + "emit('index',cached)\n" + "fresh=[]\n" + "if os.path.isdir(wallpaper_dir):\n" + "    for entry in sorted(os.scandir(wallpaper_dir),key=lambda e:e.name.lower()):\n" + "        if entry.is_file() and os.path.splitext(entry.name)[1].lower() in exts:\n" + "            try:\n" + "                fresh.append(record(entry.path))\n" + "            except OSError:\n" + "                pass\n" + "emit('scan',fresh)\n" + "try:\n" + "    tmp=index_path+'.tmp'\n" + "    with open(tmp,'w',encoding='utf-8') as f:\n" + "        json.dump(fresh,f,separators=(',',':'))\n" + "    os.replace(tmp,index_path)\n" + "except Exception:\n" + "    pass\n"
    readonly property string applyScript: "import os,shutil,subprocess,sys\n" + "source,target,transition,step,duration,fps,angle,pos,bezier,wave,invert_y,pywal_enabled=sys.argv[1:13]\n" + "if not source:\n" + "    sys.exit(2)\n" + "applied=source\n" + "if target:\n" + "    target=os.path.expanduser(target)\n" + "    if os.path.realpath(source) != os.path.realpath(target):\n" + "        os.makedirs(os.path.dirname(target) or '.',exist_ok=True)\n" + "        shutil.copy2(source,target)\n" + "    applied=target\n" + "cmd=['awww','img',applied,'--transition-type',transition,'--transition-step',step,'--transition-duration',duration,'--transition-fps',fps,'--transition-angle',angle,'--transition-pos',pos,'--transition-bezier',bezier,'--transition-wave',wave]\n" + "if invert_y == 'true':\n" + "    cmd.append('--invert-y')\n" + "result=subprocess.run(cmd,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)\n" + "if result.returncode == 0 and pywal_enabled == 'true':\n" + "    if not shutil.which('wal'):\n" + "        print(\"Pywal is enabled, but the 'wal' command was not found in PATH.\",file=sys.stderr)\n" + "        sys.exit(127)\n" + "    result=subprocess.run(['wal','-n','-q','-i',source])\n" + "sys.exit(result.returncode)\n"
    readonly property var transitionTypes: ["none", "simple", "fade", "left", "right", "top", "bottom", "wipe", "wave", "grow", "center", "any", "outer", "random"]
    readonly property string configuredTransitionType: validTransitionType(userConfig.wallpaperTransitionType)
    readonly property real topPad: 14
    readonly property real botPad: 10
    readonly property real hPad: 18
    readonly property real headerH: 34
    readonly property real headerGap: 8
    readonly property real labelH: 20
    readonly property real labelGap: 6
    property real cardTargetW: width > 100 ? width : 1060
    property real cardTargetH: height > 100 ? height : 268
    readonly property real slotW: (cardTargetW - hPad * 2) / 5
    readonly property real cardW: Math.round(slotW * 1.14)
    readonly property real cardH: Math.round(cardW * 0.56)
    readonly property real spacing: slotW * 1.18
    readonly property real sideScale: 0.8
    readonly property real cardAreaH: Math.max(120, cardTargetH - topPad - headerH - headerGap - botPad)
    readonly property real cardPathY: cardAreaH / 2
    property int _wheelAccum: 0

    function cleanDisplayName(fileName) {
        if (!fileName)
            return "";
        const base = String(fileName).split("/").pop();
        return base.replace(/\.[^.]+$/, "");
    }

    signal closeRequested()
    signal openThemesRequested()
    signal wallpaperApplied(string filePath)
    signal wallpaperApplySucceeded(string filePath)

    function matchesSearch(fileName) {
        if (root.searchQuery === "")
            return true;

        return fileName.toLowerCase().indexOf(root.searchQuery.toLowerCase()) >= 0;
    }

    function rebuildFilteredWallpapers() {
        filteredWallpapers.clear();
        filteredIndexByPath = ({
        });
        for (let i = 0; i < allWallpapers.count; i++) {
            const item = allWallpapers.get(i);
            if (matchesSearch(item.fileName)) {
                filteredIndexByPath[item.filePath] = filteredWallpapers.count;
                filteredWallpapers.append(item);
            }
        }
        syncCurrentIndex();
    }

    function syncFilteredEntry(filePath) {
        const sourceIndex = wallpaperIndexByPath[filePath];
        if (sourceIndex === undefined)
            return ;

        const item = allWallpapers.get(sourceIndex);
        const matches = matchesSearch(item.fileName);
        const existingIndex = filteredIndexByPath[filePath];
        if (matches) {
            if (existingIndex === undefined) {
                filteredIndexByPath[filePath] = filteredWallpapers.count;
                filteredWallpapers.append(item);
            } else {
                filteredWallpapers.set(existingIndex, item);
            }
        } else if (existingIndex !== undefined) {
            filteredWallpapers.remove(existingIndex);
            delete filteredIndexByPath[filePath];
            for (const path in filteredIndexByPath) {
                if (filteredIndexByPath[path] > existingIndex)
                    filteredIndexByPath[path]--;

            }
        }
    }

    function startScan() {
        releasingResources = false;
        acceptingScanResults = true;
        wallpapersLoaded = false;
        wallpaperIndexByPath = ({
        });
        pendingThumbnails = [];
        pendingThumbnailKeys = ({
        });
        thumbnailInFlight = false;
        inFlightThumbnailSourcePath = "";
        inFlightThumbnailCachePath = "";
        allWallpapers.clear();
        filteredWallpapers.clear();
        filteredIndexByPath = ({
        });
        if (scanProcess.running)
            scanProcess.running = false;

        scanProcess.running = true;
    }

    function releaseResources() {
        if (releasingResources)
            return ;

        releasingResources = true;
        acceptingScanResults = false;
        closeAfterApply = false;
        if (scanProcess.running)
            scanProcess.running = false;

        if (applyProcess.running)
            applyProcess.running = false;

        // Do not kill customApplyProcess so apply-wallpaper.sh completes in background
        pendingThumbnails = [];
        pendingThumbnailKeys = ({
        });
        thumbnailInFlight = false;
        inFlightThumbnailSourcePath = "";
        inFlightThumbnailCachePath = "";
        // Preserva wallpapersLoaded e le liste durante la transizione di chiusura per evitare il rettangolo nero vuoto
        releasingResources = false;
    }

    function localPath(value) {
        if (value === undefined || value === null)
            return "";

        if (value.toLocalFile)
            return value.toLocalFile();

        const text = String(value);
        return text.startsWith("file://") ? text.substring(7) : text;
    }

    function toFileUrl(localFile) {
        return localFile === "" ? "" : ("file://" + encodeURI(localFile));
    }

    function thumbnailUrl(cachePath, revision) {
        return cachePath === "" ? "" : (toFileUrl(cachePath) + "?v=" + revision);
    }

    function displayPath(path) {
        return path === "" ? "wallpaperLibraryPath" : path;
    }

    function boundedInt(value, fallback, minimumValue, maximumValue) {
        const number = Number(value);
        if (!isFinite(number))
            return fallback;

        return Math.max(minimumValue, Math.min(maximumValue, Math.round(number)));
    }

    function boundedReal(value, fallback, minimumValue, maximumValue) {
        const number = Number(value);
        if (!isFinite(number))
            return fallback;

        return Math.max(minimumValue, Math.min(maximumValue, number));
    }

    function nonEmptyString(value, fallback) {
        const text = String(value === undefined || value === null ? "" : value).trim();
        return text.length > 0 ? text : fallback;
    }

    function validTransitionType(value) {
        const text = nonEmptyString(value, "center");
        return transitionTypes.indexOf(text) >= 0 ? text : "center";
    }

    function enqueueThumbnail(sourcePath, cachePath) {
        if (!root.showCondition || sourcePath === "" || cachePath === "")
            return ;

        if (cachePath === inFlightThumbnailCachePath)
            return ;

        if (pendingThumbnailKeys[cachePath])
            return ;

        pendingThumbnailKeys[cachePath] = true;
        pendingThumbnails.push({
            "sourcePath": sourcePath,
            "cachePath": cachePath
        });
        startNextThumbnail();
    }

    function startNextThumbnail() {
        if (!root.showCondition || thumbnailInFlight || pendingThumbnails.length === 0)
            return ;

        const next = pendingThumbnails.shift();
        inFlightThumbnailSourcePath = next.sourcePath;
        inFlightThumbnailCachePath = next.cachePath;
        delete pendingThumbnailKeys[next.cachePath];
        thumbnailInFlight = true;
        SystemServices.generateWallpaperThumbnail(next.sourcePath, next.cachePath, root.cacheRoot, root.thumbnailWidth, root.thumbnailHeight, root.thumbnailQuality);
    }

    function upsertWallpaper(record) {
        if (!record || !record.filePath)
            return ;

        const filePath = String(record.filePath);
        const cachePath = String(record.cachePath || "");
        const cacheRevision = Number(record.mtime || 0);
        const cacheAvailable = !!record.cacheAvailable;
        const existingIndex = wallpaperIndexByPath[filePath];
        const modelItem = {
            "filePath": filePath,
            "fileName": String(record.fileName || filePath),
            "cachePath": cachePath,
            "thumbnailSource": cacheAvailable ? thumbnailUrl(cachePath, cacheRevision) : "",
            "thumbnailReady": cacheAvailable,
            "thumbnailRequested": cacheAvailable,
            "cacheRevision": cacheRevision
        };
        if (existingIndex === undefined) {
            wallpaperIndexByPath[filePath] = allWallpapers.count;
            allWallpapers.append(modelItem);
        } else {
            allWallpapers.set(existingIndex, modelItem);
        }
        if (!cacheAvailable)
            enqueueThumbnail(filePath, cachePath);

        syncFilteredEntry(filePath);
    }

    function syncCurrentIndex() {
        if (root.effectiveActiveWallpaper === "")
            return ;

        for (let i = 0; i < filteredWallpapers.count; i++) {
            if (filteredWallpapers.get(i).filePath === root.effectiveActiveWallpaper) {
                pathView.currentIndex = i;
                return ;
            }
        }
    }

    function grabKeyboardFocus() {
        root.focus = true;
        root.forceActiveFocus();
    }

    function focusSearch() {
        searchBar.expanded = true;
        searchInput.forceActiveFocus();
    }

    function moveNext() {
        pathView.incrementCurrentIndex();
    }

    function movePrevious() {
        pathView.decrementCurrentIndex();
    }

    function applyWallpaper(filePath) {
        if (filePath === "")
            return ;

        latestAppliedWallpaper = filePath;
        wallpaperApplied(filePath);
        if (dynamicConfig)
            dynamicConfig.set("wallpaperPath", filePath);

        closeAfterApply = true;
        var defaultScript = root.homeDir + '/.config/quickshell/dynamic-island/scripts/apply-wallpaper.sh "$1"';
        var cmdPattern = (dynamicConfig && dynamicConfig.wallpaperCustomCommand && dynamicConfig.wallpaperCustomCommand !== "") ? dynamicConfig.wallpaperCustomCommand : defaultScript;
        if (cmdPattern.indexOf("~/.scripts/apply-wallpaper.sh") !== -1 || cmdPattern.indexOf("/.scripts/apply-wallpaper.sh") !== -1)
            cmdPattern = defaultScript;

        var trType = (dynamicConfig && (dynamicConfig.wallpaperTransitionType || dynamicConfig.wallpaperTransition)) ? (dynamicConfig.wallpaperTransitionType || dynamicConfig.wallpaperTransition) : "random";
        var cmdStr = cmdPattern.indexOf("$1") !== -1 ? cmdPattern.replace('"$1"', '"' + filePath + '" "' + trType + '"').replace("$1", '"' + filePath + '" "' + trType + '"') : (cmdPattern + ' "' + filePath + '" "' + trType + '"');
        var detachedStarted = false;
        try {
            Quickshell.execDetached(["bash", "-c", cmdStr]);
            detachedStarted = true;
            root.wallpaperApplySucceeded(filePath);
        } catch (e) {
            console.warn("[WallpaperPickerLayer] execDetached failed, fallback to Process:", e);
        }
        if (!detachedStarted) {
            if (customApplyProcess.running)
                customApplyProcess.running = false;

            customApplyProcess.wallpaperPath = filePath;
            customApplyProcess.command = ["bash", "-c", cmdStr];
            customApplyProcess.targetPath = root.targetWallpaperPath;
            customApplyProcess.running = true;
        }
        root.closeRequested();
    }

    onSearchQueryChanged: rebuildFilteredWallpapers()
    focus: showCondition
    activeFocusOnTab: true
    anchors.fill: parent
    onShowConditionChanged: {
        if (showCondition) {
            if (!wallpapersLoaded)
                startScan();
            else
                syncCurrentIndex();
            root.grabKeyboardFocus();
        } else {
            releaseResources();
        }
    }
    Component.onDestruction: {
        releaseResources();
        allWallpapers.clear();
        filteredWallpapers.clear();
    }
    Keys.onPressed: (event) => {
        switch (event.key) {
        case Qt.Key_Escape:
            root.closeRequested();
            event.accepted = true;
            break;
        case Qt.Key_Slash:
            root.focusSearch();
            event.accepted = true;
            break;
        case Qt.Key_Right:
        case Qt.Key_L:
        case Qt.Key_Tab:
            root.moveNext();
            event.accepted = true;
            break;
        case Qt.Key_Left:
        case Qt.Key_H:
        case Qt.Key_Backtab:
            root.movePrevious();
            event.accepted = true;
            break;
        case Qt.Key_Return:
        case Qt.Key_Enter:
            if (filteredWallpapers.count > 0)
                root.applyWallpaper(filteredWallpapers.get(pathView.currentIndex).filePath);

            event.accepted = true;
            break;
        }
    }

    ListModel {
        id: filteredWallpapers
    }

    ListModel {
        id: allWallpapers
    }

    Process {
        id: scanProcess

        command: ["python3", "-c", root.scanScript, root.cacheRoot, root.wallpaperDir, String(root.thumbnailWidth), String(root.thumbnailHeight), String(root.thumbnailQuality)]
        onExited: {
            if (!root.acceptingScanResults)
                return ;

            root.acceptingScanResults = false;
            root.wallpapersLoaded = true;
            root.syncCurrentIndex();
            root.startNextThumbnail();
        }

        stdout: SplitParser {
            onRead: (data) => {
                if (!root.acceptingScanResults)
                    return ;

                try {
                    root.upsertWallpaper(JSON.parse(data));
                } catch (error) {
                }
            }
        }

    }

    Connections {
        function onWallpaperThumbnailFinished(sourcePath, finishedCachePath, cacheAvailable, updated, errorString) {
            if (sourcePath !== root.inFlightThumbnailSourcePath || finishedCachePath !== root.inFlightThumbnailCachePath)
                return ;

            root.thumbnailInFlight = false;
            root.inFlightThumbnailSourcePath = "";
            root.inFlightThumbnailCachePath = "";
            if (root.showCondition && cacheAvailable && errorString === "") {
                const modelIndex = root.wallpaperIndexByPath[sourcePath];
                if (modelIndex !== undefined && modelIndex >= 0 && modelIndex < allWallpapers.count) {
                    const revision = Date.now();
                    allWallpapers.setProperty(modelIndex, "thumbnailReady", true);
                    allWallpapers.setProperty(modelIndex, "thumbnailRequested", true);
                    allWallpapers.setProperty(modelIndex, "thumbnailSource", root.thumbnailUrl(finishedCachePath, revision));
                    allWallpapers.setProperty(modelIndex, "cacheRevision", revision);
                    const filteredIdx = root.filteredIndexByPath[sourcePath];
                    if (filteredIdx !== undefined) {
                        filteredWallpapers.setProperty(filteredIdx, "thumbnailReady", true);
                        filteredWallpapers.setProperty(filteredIdx, "thumbnailRequested", true);
                        filteredWallpapers.setProperty(filteredIdx, "thumbnailSource", root.thumbnailUrl(finishedCachePath, revision));
                        filteredWallpapers.setProperty(filteredIdx, "cacheRevision", revision);
                    }
                }
            }
            root.startNextThumbnail();
        }

        target: SystemServices
    }

    Process {
        id: applyProcess

        property string wallpaperPath: ""
        property string targetPath: ""
        property string transitionType: "center"

        command: ["python3", "-c", root.applyScript, wallpaperPath, targetPath, transitionType, String(root.transitionStep), String(root.transitionDuration), String(root.transitionFps), String(root.transitionAngle), root.transitionPosition, root.transitionBezier, root.transitionWave, root.transitionInvertY ? "true" : "false", root.pywalEnabled ? "true" : "false"]
        onExited: function(exitCode) {
            running = false;
            if (exitCode === 0)
                root.wallpaperApplySucceeded(wallpaperPath);

            if (root.closeAfterApply) {
                root.closeAfterApply = false;
                root.closeRequested();
            }
        }
    }

    Process {
        id: customApplyProcess

        property string wallpaperPath: ""
        property string targetPath: ""

        command: ["bash", "-c", root.homeDir + "/.scripts/apply-wallpaper.sh \"" + wallpaperPath + "\""]
        onExited: function(exitCode) {
            running = false;
            if (exitCode === 0)
                root.wallpaperApplySucceeded(wallpaperPath);

            if (root.closeAfterApply) {
                root.closeAfterApply = false;
                root.closeRequested();
            }
        }

        stdout: SplitParser {
            onRead: (data) => {
                return console.log("[wallpaper stdout]", data);
            }
        }

        stderr: SplitParser {
            onRead: (data) => {
                return console.warn("[wallpaper stderr]", data);
            }
        }

    }

    // ── UI (Clean Dynamic Island Morphing Gallery) ───────────────────────────
    Item {
        id: galleryRoot

        anchors.fill: parent
        opacity: root.showCondition ? 1 : 0
        scale: root.showCondition ? 1 : 0.96

        Behavior on opacity {
            NumberAnimation {
                duration: root.showCondition ? 220 : 120
                easing.type: Easing.OutCubic
            }
        }

        Behavior on scale {
            NumberAnimation {
                duration: 240
                easing.type: Easing.OutQuint
            }
        }

        Column {
            anchors.fill: parent
            anchors.topMargin: root.topPad
            anchors.leftMargin: root.hPad
            anchors.rightMargin: root.hPad
            anchors.bottomMargin: root.botPad
            spacing: root.headerGap

            // ── Header Bar (Title + Active Info + Collapsible Search Pill) ────
            Item {
                id: searchBar

                property bool expanded: false

                width: parent.width
                height: root.headerH

                // Left: Gallery title, count badge & active wallpaper name
                Row {
                    id: headerLeftRow

                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Rectangle {
                        width: 26
                        height: 26
                        radius: 13
                        anchors.verticalCenter: parent.verticalCenter
                        color: Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.16)
                        border.width: 1
                        border.color: Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.35)

                        Text {
                            anchors.centerIn: parent
                            text: "\uf03e"
                            font.family: root.iconFontFamily
                            font.pixelSize: 11
                            color: root.accentColor
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: I18n.tr("Sfondi")
                        font.family: root.textFontFamily
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        color: "#f5f5f7"
                    }

                    Rectangle {
                        visible: filteredWallpapers.count > 0
                        anchors.verticalCenter: parent.verticalCenter
                        height: 19
                        width: countLabel.implicitWidth + 12
                        radius: 9.5
                        color: Qt.rgba(1, 1, 1, 0.08)

                        Text {
                            id: countLabel

                            anchors.centerIn: parent
                            text: String(filteredWallpapers.count)
                            font.family: root.textFontFamily
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            color: Qt.rgba(1, 1, 1, 0.65)
                        }
                    }

                    // Active Theme chip (click to switch theme)
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        height: 22
                        width: themeChipRow.implicitWidth + 16
                        radius: 11
                        color: themeChipMouse.containsMouse
                            ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.22)
                            : Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.12)
                        border.width: 1
                        border.color: themeChipMouse.containsMouse
                            ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.55)
                            : Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.28)

                        Row {
                            id: themeChipRow
                            anchors.centerIn: parent
                            spacing: 5

                            Rectangle {
                                width: 6
                                height: 6
                                radius: 3
                                anchors.verticalCenter: parent.verticalCenter
                                color: root.accentColor
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.activeTheme === "all" ? I18n.tr("Tutti i temi") : root.activeTheme
                                font.family: root.textFontFamily
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                                color: "#ffffff"
                            }
                        }

                        MouseArea {
                            id: themeChipMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.openThemesRequested()
                        }
                    }

                    Text {
                        visible: root.effectiveActiveWallpaper !== ""
                        anchors.verticalCenter: parent.verticalCenter
                        text: "·  " + root.cleanDisplayName(root.effectiveActiveWallpaper)
                        font.family: root.textFontFamily
                        font.pixelSize: 11
                        color: Qt.rgba(1, 1, 1, 0.42)
                        elide: Text.ElideRight
                        width: Math.min(implicitWidth, Math.max(0, searchBar.width - 490))
                    }
                }

                // Right: Collapsible pill search bar
                Rectangle {
                    id: searchBg

                    width: searchBar.expanded ? Math.min(250, parent.width - 180) : 32
                    height: 32
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    radius: 16
                    color: Qt.rgba(1, 1, 1, searchBar.expanded ? 0.08 : (iconMouse.containsMouse ? 0.12 : 0.06))
                    border.width: 1
                    border.color: searchInput.activeFocus ? root.accentColor : Qt.rgba(1, 1, 1, searchBar.expanded ? 0.12 : 0.06)

                    Behavior on width {
                        NumberAnimation {
                            duration: 200
                            easing.type: Easing.OutQuint
                        }
                    }

                    Behavior on border.color {
                        ColorAnimation {
                            duration: 140
                        }
                    }
                }

                Rectangle {
                    id: iconButton

                    width: 32
                    height: 32
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    color: "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "\uf002"
                        font.family: root.iconFontFamily
                        font.pixelSize: 11
                        color: searchBar.expanded ? root.accentColor : Qt.rgba(1, 1, 1, iconMouse.containsMouse ? 0.85 : 0.5)
                    }

                    MouseArea {
                        id: iconMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !searchBar.expanded
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.focusSearch()
                    }
                }

                TextInput {
                    id: searchInput

                    visible: searchBar.expanded
                    anchors.left: searchBg.left
                    anchors.right: clearButton.visible ? clearButton.left : iconButton.left
                    anchors.leftMargin: 12
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    color: "#ffffff"
                    selectionColor: Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.4)
                    font.pixelSize: 12
                    font.family: root.textFontFamily
                    clip: true
                    selectByMouse: true
                    onTextChanged: root.searchQuery = text
                    onActiveFocusChanged: {
                        if (!activeFocus && text === "")
                            searchBar.expanded = false;
                    }
                    Keys.onEscapePressed: {
                        if (text !== "")
                            text = "";
                        else
                            searchBar.expanded = false;
                    }
                }

                Text {
                    visible: searchBar.expanded && searchInput.text === ""
                    text: I18n.tr("Cerca sfondi...")
                    font.pixelSize: 12
                    font.family: root.textFontFamily
                    color: Qt.rgba(1, 1, 1, 0.34)
                    anchors.left: searchInput.left
                    anchors.verticalCenter: parent.verticalCenter
                }

                Rectangle {
                    id: clearButton

                    visible: searchBar.expanded && searchInput.text !== ""
                    width: 20
                    height: 20
                    radius: 10
                    color: clearMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent"
                    anchors.right: iconButton.left
                    anchors.rightMargin: 2
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        anchors.centerIn: parent
                        text: "\uf00d"
                        font.family: root.iconFontFamily
                        font.pixelSize: 10
                        color: Qt.rgba(1, 1, 1, 0.55)
                    }

                    MouseArea {
                        id: clearMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: searchInput.text = ""
                    }
                }
            }

            // ── Carousel ───────────────────────────────────────────────────────
            Item {
                id: carouselContainer

                width: parent.width
                height: root.cardAreaH
                clip: true

                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: (event) => {
                        let delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
                        if (delta === 0)
                            return;
                        root._wheelAccum += delta;
                        if (Math.abs(root._wheelAccum) >= 60) {
                            if (root._wheelAccum > 0)
                                root.movePrevious();
                            else
                                root.moveNext();
                            root._wheelAccum = 0;
                        }
                    }
                }

                // Empty state
                Column {
                    anchors.centerIn: parent
                    spacing: 8
                    visible: root.showCondition && (!root.wallpapersLoaded || filteredWallpapers.count === 0)

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: !root.wallpapersLoaded ? "Scanning…" : "\uf03e"
                        font.pixelSize: !root.wallpapersLoaded ? 12 : 26
                        font.family: !root.wallpapersLoaded ? root.textFontFamily : root.iconFontFamily
                        color: Qt.rgba(1, 1, 1, 0.25)
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: root.wallpapersLoaded && filteredWallpapers.count === 0
                        text: allWallpapers.count === 0 ? ("No wallpapers found\nin " + root.displayPath(root.wallpaperDir)) : ("No wallpapers match \"" + root.searchQuery + "\"")
                        horizontalAlignment: Text.AlignHCenter
                        color: Qt.rgba(1, 1, 1, 0.28)
                        font.pixelSize: 11
                        font.family: root.textFontFamily
                        lineHeight: 1.5
                    }
                }

                PathView {
                    id: pathView

                    anchors.fill: parent
                    model: filteredWallpapers
                    visible: filteredWallpapers.count > 0
                    clip: false
                    pathItemCount: Math.min(filteredWallpapers.count, 5)
                    cacheItemCount: 4
                    snapMode: PathView.SnapToItem
                    preferredHighlightBegin: 0.5
                    preferredHighlightEnd: 0.5
                    highlightRangeMode: PathView.StrictlyEnforceRange
                    highlightMoveDuration: 220

                    path: Path {
                        startX: pathView.width / 2 - root.spacing * 2
                        startY: root.cardPathY

                        PathLine {
                            x: pathView.width / 2 + root.spacing * 2
                            y: root.cardPathY
                        }
                    }

                    delegate: Item {
                        id: del

                        readonly property bool isCurrent: PathView.isCurrentItem
                        readonly property bool onPath: PathView.onPath
                        readonly property bool isActiveWall: model.filePath === root.effectiveActiveWallpaper
                        property real sc: isCurrent ? (cardMouse.containsMouse ? 1.03 : 1.0) : (onPath ? (cardMouse.containsMouse ? root.sideScale + 0.04 : root.sideScale) : 0)
                        property real op: isCurrent ? 1 : (onPath ? (cardMouse.containsMouse ? 0.85 : 0.62) : 0)

                        width: root.cardW
                        height: root.cardH + root.labelGap + root.labelH
                        z: isCurrent ? 4 : (cardMouse.containsMouse ? 3 : 1)

                        Item {
                            id: inner

                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: parent.top
                            width: root.cardW
                            height: root.cardH + root.labelGap + root.labelH
                            scale: del.sc
                            opacity: del.op
                            transformOrigin: Item.Center

                            // Clipped image
                            ClippingRectangle {
                                id: thumb

                                anchors.top: parent.top
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: root.cardW
                                height: root.cardH
                                radius: 16
                                color: "#161618"
                                antialiasing: true

                                Image {
                                    anchors.fill: parent
                                    source: root.showCondition && model.thumbnailSource ? model.thumbnailSource : ""
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: false
                                    smooth: true
                                    mipmap: false
                                    sourceSize: Qt.size(root.cardW * 2, root.cardH * 2)

                                    Rectangle {
                                        anchors.fill: parent
                                        color: "#222226"
                                        opacity: parent.status === Image.Ready ? 0 : 1

                                        Behavior on opacity {
                                            NumberAnimation {
                                                duration: 200
                                            }
                                        }
                                    }
                                }

                                // Subtle bottom vignette for depth
                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    height: 28
                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: "transparent" }
                                        GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.35) }
                                    }
                                }

                                // Active wallpaper pill badge
                                Rectangle {
                                    visible: del.isActiveWall
                                    anchors.top: parent.top
                                    anchors.right: parent.right
                                    anchors.topMargin: 8
                                    anchors.rightMargin: 8
                                    height: 20
                                    width: activeBadgeRow.implicitWidth + 12
                                    radius: 10
                                    color: Qt.rgba(0, 0, 0, 0.72)
                                    border.width: 1
                                    border.color: Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.65)

                                    Row {
                                        id: activeBadgeRow

                                        anchors.centerIn: parent
                                        spacing: 4

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "\uf00c"
                                            font.family: root.iconFontFamily
                                            font.pixelSize: 9
                                            color: root.accentColor
                                        }

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: I18n.tr("Attivo")
                                            font.family: root.textFontFamily
                                            font.pixelSize: 9
                                            font.weight: Font.DemiBold
                                            color: "#ffffff"
                                        }
                                    }
                                }
                            }

                            // Crisp border overlay
                            Rectangle {
                                anchors.top: parent.top
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: root.cardW
                                height: root.cardH
                                radius: 16
                                color: "transparent"
                                border.width: del.isActiveWall ? 2 : (del.isCurrent ? 1.5 : 1)
                                border.color: del.isActiveWall ? root.accentColor : (del.isCurrent ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(1, 1, 1, cardMouse.containsMouse ? 0.2 : 0.08))

                                Behavior on border.color {
                                    ColorAnimation {
                                        duration: 150
                                    }
                                }
                            }

                            // Click & hover area
                            MouseArea {
                                id: cardMouse

                                anchors.top: parent.top
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: root.cardW
                                height: root.cardH
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    pathView.currentIndex = index;
                                    root.applyWallpaper(model.filePath);
                                }
                            }

                            // Clean filename label (extension stripped)
                            Text {
                                anchors.top: thumb.bottom
                                anchors.topMargin: root.labelGap
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: root.cardW - 8
                                text: root.cleanDisplayName(model.fileName)
                                color: del.isActiveWall ? root.accentColor : (del.isCurrent ? "#ffffff" : Qt.rgba(1, 1, 1, 0.48))
                                font.pixelSize: del.isCurrent ? 11 : 10
                                font.family: root.textFontFamily
                                font.weight: (del.isCurrent || del.isActiveWall) ? Font.DemiBold : Font.Normal
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideMiddle

                                Behavior on color {
                                    ColorAnimation {
                                        duration: 150
                                    }
                                }
                            }
                        }

                        Behavior on sc {
                            NumberAnimation {
                                duration: 200
                                easing.type: Easing.OutCubic
                            }
                        }

                        Behavior on op {
                            NumberAnimation {
                                duration: 180
                                easing.type: Easing.OutCubic
                            }
                        }
                    }
                }

                // Subtle Left/Right nav arrows
                Rectangle {
                    visible: filteredWallpapers.count > 1
                    anchors.left: parent.left
                    anchors.leftMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: -10
                    width: 28
                    height: 28
                    radius: 14
                    z: 6
                    color: prevArrowMouse.containsMouse ? Qt.rgba(0, 0, 0, 0.82) : Qt.rgba(0, 0, 0, 0.5)
                    border.width: 1
                    border.color: prevArrowMouse.containsMouse ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.5) : Qt.rgba(1, 1, 1, 0.12)

                    Text {
                        anchors.centerIn: parent
                        text: "\uf053"
                        font.family: root.iconFontFamily
                        font.pixelSize: 10
                        color: prevArrowMouse.containsMouse ? "#ffffff" : Qt.rgba(1, 1, 1, 0.7)
                    }

                    MouseArea {
                        id: prevArrowMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.movePrevious()
                    }
                }

                Rectangle {
                    visible: filteredWallpapers.count > 1
                    anchors.right: parent.right
                    anchors.rightMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: -10
                    width: 28
                    height: 28
                    radius: 14
                    z: 6
                    color: nextArrowMouse.containsMouse ? Qt.rgba(0, 0, 0, 0.82) : Qt.rgba(0, 0, 0, 0.5)
                    border.width: 1
                    border.color: nextArrowMouse.containsMouse ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.5) : Qt.rgba(1, 1, 1, 0.12)

                    Text {
                        anchors.centerIn: parent
                        text: "\uf054"
                        font.family: root.iconFontFamily
                        font.pixelSize: 10
                        color: nextArrowMouse.containsMouse ? "#ffffff" : Qt.rgba(1, 1, 1, 0.7)
                    }

                    MouseArea {
                        id: nextArrowMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.moveNext()
                    }
                }
            }
        }
    }

}
