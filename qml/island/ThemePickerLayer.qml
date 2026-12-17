import IslandBackend
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets

FocusScope {
    id: root

    property bool showCondition: false
    property var dynamicConfig: null
    property string iconFontFamily: "JetBrainsMono Nerd Font"
    property string textFontFamily: "Google Sans Flex"
    property color accentColor: "#60a5fa"
    property string activeWallpaper: ""
    readonly property string homeDir: Quickshell.env("HOME") || "/home/" + (Quickshell.env("USER") || "user")
    readonly property string themesDir: homeDir + "/.config/dynamic-island/themes"
    readonly property string activeTheme: (dynamicConfig && dynamicConfig.activeTheme && dynamicConfig.activeTheme !== "") ? dynamicConfig.activeTheme : "all"

    property string searchQuery: ""
    property bool themesLoaded: false
    property int _wheelAccum: 0

    readonly property real topPad: 14
    readonly property real botPad: 10
    readonly property real hPad: 18
    readonly property real headerH: 34
    readonly property real headerGap: 8
    readonly property real cardTargetW: width > 100 ? width : 1060
    readonly property real cardTargetH: height > 100 ? height : 268
    readonly property real slotW: (cardTargetW - hPad * 2) / 5
    readonly property real cardW: Math.round(slotW * 1.14)
    readonly property real cardH: Math.round(cardW * 0.62)
    readonly property real spacing: slotW * 1.18
    readonly property real sideScale: 0.80
    readonly property real cardAreaH: Math.max(120, cardTargetH - topPad - headerH - headerGap - botPad)
    readonly property real cardPathY: cardAreaH / 2

    readonly property string scanThemesScript: "import json,os,sys\n" +
        "themes_dir=os.path.expanduser(sys.argv[1])\n" +
        "fallback_wall=sys.argv[2] if len(sys.argv)>2 else ''\n" +
        "exts={'.jpg','.jpeg','.png','.webp','.gif','.avif','.tiff','.bmp'}\n" +
        "results=[]\n" +
        "if os.path.isdir(themes_dir):\n" +
        "    for entry in sorted(os.scandir(themes_dir), key=lambda e: e.name.lower()):\n" +
        "        if not entry.is_dir() or entry.name.startswith('.'):\n" +
        "            continue\n" +
        "        tdir=entry.path\n" +
        "        walls=sorted([\n" +
        "            os.path.join(tdir, f) for f in os.listdir(tdir)\n" +
        "            if os.path.isfile(os.path.join(tdir, f)) and os.path.splitext(f)[1].lower() in exts\n" +
        "        ], key=lambda p: os.path.basename(p).lower())\n" +
        "        meta={}\n" +
        "        meta_path=os.path.join(tdir, 'theme.json')\n" +
        "        if os.path.isfile(meta_path):\n" +
        "            try:\n" +
        "                with open(meta_path, 'r', encoding='utf-8') as mf:\n" +
        "                    meta=json.load(mf)\n" +
        "            except Exception:\n" +
        "                meta={}\n" +
        "        palette=meta.get('palette') if isinstance(meta.get('palette'), list) and len(meta.get('palette'))>=3 else ['#ea6962','#e78a4e','#d8a657','#a9b665','#7daea3','#d3869b']\n" +
        "        accent=str(meta.get('accent') or palette[2])\n" +
        "        cover=walls[0] if walls else fallback_wall\n" +
        "        results.append({\n" +
        "            'themeId': entry.name,\n" +
        "            'name': str(meta.get('name') or entry.name),\n" +
        "            'accent': accent,\n" +
        "            'palette': palette[:5],\n" +
        "            'coverPath': cover,\n" +
        "            'wallCount': len(walls)\n" +
        "        })\n" +
        "results.append({\n" +
        "    'themeId': 'all',\n" +
        "    'name': 'Tutti gli sfondi',\n" +
        "    'accent': '#a1a1aa',\n" +
        "    'palette': ['#f38ba8','#fab387','#f9e2af','#a6e3a1','#89b4fa'],\n" +
        "    'coverPath': fallback_wall,\n" +
        "    'wallCount': -1\n" +
        "})\n" +
        "print(json.dumps(results, separators=(',',':')), flush=True)\n"

    signal closeRequested()
    signal openWallpapersRequested()
    signal themeApplied(string themeId, string coverPath)

    function toFileUrl(localFile) {
        return (!localFile || localFile === "") ? "" : ("file://" + encodeURI(localFile));
    }

    function formatTitle(rawName) {
        if (!rawName)
            return "";
        return String(rawName).replace(/[-_]+/g, " ").replace(/\b\w/g, (c) => c.toUpperCase());
    }

    function rebuildFiltered() {
        filteredThemes.clear();
        const q = root.searchQuery.trim().toLowerCase();
        for (let i = 0; i < allThemes.count; i++) {
            const it = allThemes.get(i);
            if (q === "" || it.name.toLowerCase().indexOf(q) >= 0 || it.themeId.toLowerCase().indexOf(q) >= 0) {
                filteredThemes.append(it);
            }
        }
        syncCurrentIndex();
    }

    function syncCurrentIndex() {
        for (let i = 0; i < filteredThemes.count; i++) {
            if (filteredThemes.get(i).themeId === root.activeTheme) {
                themePathView.currentIndex = i;
                return;
            }
        }
        if (filteredThemes.count > 0)
            themePathView.currentIndex = 0;
    }

    function startScan() {
        themesLoaded = false;
        if (scanThemesProcess.running)
            scanThemesProcess.running = false;
        scanThemesProcess.running = true;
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
        if (filteredThemes.count > 0)
            themePathView.incrementCurrentIndex();
    }

    function movePrevious() {
        if (filteredThemes.count > 0)
            themePathView.decrementCurrentIndex();
    }

    function selectTheme(themeId, coverPath) {
        if (!themeId || themeId === "")
            return;

        if (dynamicConfig)
            dynamicConfig.set("activeTheme", themeId);

        if (themeId !== "all" && coverPath && coverPath !== "") {
            var defaultScript = root.homeDir + '/.config/quickshell/dynamic-island/scripts/apply-wallpaper.sh "$1"';
            var cmdPattern = (dynamicConfig && dynamicConfig.wallpaperCustomCommand && dynamicConfig.wallpaperCustomCommand !== "") ? dynamicConfig.wallpaperCustomCommand : defaultScript;
            var trType = (dynamicConfig && (dynamicConfig.wallpaperTransitionType || dynamicConfig.wallpaperTransition)) ? (dynamicConfig.wallpaperTransitionType || dynamicConfig.wallpaperTransition) : "random";
            var cmdStr = cmdPattern.indexOf("$1") !== -1
                ? cmdPattern.replace('"$1"', '"' + coverPath + '" "' + trType + '"').replace("$1", '"' + coverPath + '" "' + trType + '"')
                : (cmdPattern + ' "' + coverPath + '" "' + trType + '"');
            try {
                Quickshell.execDetached(["bash", "-c", cmdStr]);
            } catch (e) {
                console.warn("[ThemePickerLayer] failed to apply theme cover wallpaper:", e);
            }
            if (dynamicConfig)
                dynamicConfig.set("wallpaperPath", coverPath);
        }

        root.themeApplied(themeId, coverPath || "");
        root.closeRequested();
    }

    anchors.fill: parent
    focus: showCondition
    activeFocusOnTab: true
    onSearchQueryChanged: rebuildFiltered()
    Component.onCompleted: {
        if (showCondition) {
            startScan();
            root.grabKeyboardFocus();
        }
    }
    onShowConditionChanged: {
        if (showCondition) {
            searchInput.text = "";
            searchBar.expanded = false;
            root.searchQuery = "";
            startScan();
            root.grabKeyboardFocus();
        }
    }

    Keys.onPressed: (event) => {
        switch (event.key) {
        case Qt.Key_Escape:
            if (searchInput.text !== "") {
                searchInput.text = "";
            } else if (searchBar.expanded) {
                searchBar.expanded = false;
            } else {
                root.closeRequested();
            }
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
            if (filteredThemes.count > 0 && themePathView.currentIndex >= 0 && themePathView.currentIndex < filteredThemes.count) {
                const it = filteredThemes.get(themePathView.currentIndex);
                root.selectTheme(it.themeId, it.coverPath);
            }
            event.accepted = true;
            break;
        }
    }

    ListModel {
        id: allThemes
    }

    ListModel {
        id: filteredThemes
    }

    Process {
        id: scanThemesProcess

        command: ["python3", "-c", root.scanThemesScript, root.themesDir, root.activeWallpaper]
        running: false

        stdout: StdioCollector {
            onStreamFinished: {
                const raw = String(this.text || "").trim();
                if (raw === "")
                    return;
                try {
                    const list = JSON.parse(raw);
                    allThemes.clear();
                    for (let i = 0; i < list.length; i++) {
                        const t = list[i];
                        allThemes.append({
                            "themeId": String(t.themeId || ""),
                            "name": String(t.name || t.themeId || ""),
                            "accent": String(t.accent || "#60a5fa"),
                            "paletteJson": JSON.stringify(t.palette || []),
                            "coverPath": String(t.coverPath || ""),
                            "wallCount": Number(t.wallCount !== undefined ? t.wallCount : 0)
                        });
                    }
                    root.themesLoaded = true;
                    root.rebuildFiltered();
                } catch (e) {
                    console.warn("[ThemePickerLayer] scan parse error:", e);
                }
            }
        }
    }

    Item {
        id: container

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

            // ── Header Bar (Cohesive with Dynamic Island WallpaperPicker) ────
            Item {
                id: searchBar

                property bool expanded: false

                width: parent.width
                height: root.headerH

                Row {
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
                            text: "\uf53f"
                            font.family: root.iconFontFamily
                            font.pixelSize: 11
                            color: root.accentColor
                        }
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: I18n.tr("Temi")
                        font.family: root.textFontFamily
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        color: "#f5f5f7"
                    }

                    Rectangle {
                        visible: filteredThemes.count > 0
                        anchors.verticalCenter: parent.verticalCenter
                        height: 19
                        width: themeCountTxt.implicitWidth + 12
                        radius: 9.5
                        color: Qt.rgba(1, 1, 1, 0.08)

                        Text {
                            id: themeCountTxt
                            anchors.centerIn: parent
                            text: String(filteredThemes.count)
                            font.family: root.textFontFamily
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            color: Qt.rgba(1, 1, 1, 0.65)
                        }
                    }

                    // Quick jump chip to Wallpapers
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        height: 22
                        width: wallChipRow.implicitWidth + 16
                        radius: 11
                        color: wallChipArea.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.06)
                        border.width: 1
                        border.color: wallChipArea.containsMouse ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.45) : Qt.rgba(1, 1, 1, 0.08)

                        Row {
                            id: wallChipRow
                            anchors.centerIn: parent
                            spacing: 5

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "\uf03e"
                                font.family: root.iconFontFamily
                                font.pixelSize: 9
                                color: wallChipArea.containsMouse ? root.accentColor : Qt.rgba(1, 1, 1, 0.65)
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: I18n.tr("Sfondi")
                                font.family: root.textFontFamily
                                font.pixelSize: 10
                                font.weight: Font.DemiBold
                                color: wallChipArea.containsMouse ? "#ffffff" : Qt.rgba(1, 1, 1, 0.72)
                            }
                        }

                        MouseArea {
                            id: wallChipArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.openWallpapersRequested()
                        }
                    }
                }

                // Right: Collapsible pill search bar
                Rectangle {
                    id: searchBg

                    width: searchBar.expanded ? Math.min(240, parent.width - 240) : 32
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
                        ColorAnimation { duration: 140 }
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
                    anchors.right: clearBtn.visible ? clearBtn.left : iconButton.left
                    anchors.leftMargin: 12
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    color: "#ffffff"
                    selectionColor: Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.4)
                    font.family: root.textFontFamily
                    font.pixelSize: 12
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
                    anchors.left: searchInput.left
                    anchors.verticalCenter: parent.verticalCenter
                    text: I18n.tr("Cerca temi...")
                    font.family: root.textFontFamily
                    font.pixelSize: 12
                    color: Qt.rgba(1, 1, 1, 0.34)
                }

                Rectangle {
                    id: clearBtn

                    visible: searchBar.expanded && searchInput.text !== ""
                    anchors.right: iconButton.left
                    anchors.rightMargin: 2
                    anchors.verticalCenter: parent.verticalCenter
                    width: 20
                    height: 20
                    radius: 10
                    color: clearArea.containsMouse ? Qt.rgba(1, 1, 1, 0.14) : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "\uf00d"
                        font.family: root.iconFontFamily
                        font.pixelSize: 10
                        color: Qt.rgba(1, 1, 1, 0.55)
                    }

                    MouseArea {
                        id: clearArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: searchInput.text = ""
                    }
                }
            }

            // ── Original Theme Cards Carousel ─────────────────────────────────
            Item {
                id: carouselArea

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

                PathView {
                    id: themePathView

                    anchors.fill: parent
                    model: filteredThemes
                    visible: filteredThemes.count > 0
                    clip: false
                    pathItemCount: Math.min(filteredThemes.count, 5)
                    cacheItemCount: 5
                    snapMode: PathView.SnapToItem
                    preferredHighlightBegin: 0.5
                    preferredHighlightEnd: 0.5
                    highlightRangeMode: PathView.StrictlyEnforceRange
                    highlightMoveDuration: 220

                    path: Path {
                        startX: themePathView.width / 2 - root.spacing * 2
                        startY: root.cardPathY

                        PathLine {
                            x: themePathView.width / 2 + root.spacing * 2
                            y: root.cardPathY
                        }
                    }

                    delegate: Item {
                        id: themeDel

                        readonly property bool isCurrent: PathView.isCurrentItem
                        readonly property bool onPath: PathView.onPath
                        readonly property bool isActiveTheme: model.themeId === root.activeTheme
                        readonly property var paletteList: {
                            try {
                                return JSON.parse(model.paletteJson || "[]");
                            } catch (e) {
                                return [];
                            }
                        }
                        property real sc: isCurrent ? (themeCardMouse.containsMouse ? 1.03 : 1.0) : (onPath ? (themeCardMouse.containsMouse ? root.sideScale + 0.04 : root.sideScale) : 0)
                        property real op: isCurrent ? 1 : (onPath ? (themeCardMouse.containsMouse ? 0.88 : 0.62) : 0)

                        width: root.cardW
                        height: root.cardH
                        z: isCurrent ? 4 : (themeCardMouse.containsMouse ? 3 : 1)

                        Item {
                            anchors.centerIn: parent
                            width: root.cardW
                            height: root.cardH
                            scale: themeDel.sc
                            opacity: themeDel.op
                            transformOrigin: Item.Center

                            ClippingRectangle {
                                id: cardClip

                                anchors.fill: parent
                                radius: 18
                                color: "#16161a"
                                antialiasing: true

                                Image {
                                    anchors.fill: parent
                                    source: root.showCondition && model.coverPath ? root.toFileUrl(model.coverPath) : ""
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                    cache: true
                                    smooth: true
                                    sourceSize: Qt.size(root.cardW * 2, root.cardH * 2)
                                }

                                // Soft editorial bottom-left gradient
                                Rectangle {
                                    anchors.fill: parent
                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.06) }
                                        GradientStop { position: 0.50; color: Qt.rgba(0, 0, 0, 0.25) }
                                        GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.88) }
                                    }
                                }

                                // Top-left Active pill badge (cohesive with WallpaperPicker)
                                Rectangle {
                                    visible: themeDel.isActiveTheme
                                    anchors.top: parent.top
                                    anchors.left: parent.left
                                    anchors.topMargin: 9
                                    anchors.leftMargin: 9
                                    height: 20
                                    width: activePillRow.implicitWidth + 12
                                    radius: 10
                                    color: Qt.rgba(0, 0, 0, 0.72)
                                    border.width: 1
                                    border.color: Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.65)

                                    Row {
                                        id: activePillRow
                                        anchors.centerIn: parent
                                        spacing: 4

                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "\uf00c"
                                            font.family: root.iconFontFamily
                                            font.pixelSize: 8
                                            color: model.accent || root.accentColor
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

                                // Right vertical frosted color swatch rail (signature original design)
                                Rectangle {
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    anchors.rightMargin: 9
                                    width: 14
                                    height: swatchCol.implicitHeight + 10
                                    radius: 7
                                    color: Qt.rgba(0, 0, 0, 0.58)
                                    border.width: 1
                                    border.color: Qt.rgba(1, 1, 1, 0.12)

                                    Column {
                                        id: swatchCol
                                        anchors.centerIn: parent
                                        spacing: 4

                                        Repeater {
                                            model: themeDel.paletteList

                                            delegate: Rectangle {
                                                required property var modelData
                                                width: 6
                                                height: 11
                                                radius: 3
                                                color: modelData
                                            }
                                        }
                                    }
                                }

                                // Bottom-left title + wallpaper count subtitle
                                Column {
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.bottom: parent.bottom
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 32
                                    anchors.bottomMargin: 10
                                    spacing: 1

                                    Text {
                                        width: parent.width
                                        text: root.formatTitle(model.name)
                                        font.family: root.textFontFamily
                                        font.pixelSize: themeDel.isCurrent ? 13 : 11
                                        font.weight: Font.DemiBold
                                        color: "#ffffff"
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        text: model.wallCount < 0 ? I18n.tr("Libreria completa") : (model.wallCount + " " + I18n.tr("sfondi"))
                                        font.family: root.textFontFamily
                                        font.pixelSize: 10
                                        color: Qt.rgba(1, 1, 1, 0.58)
                                    }
                                }
                            }

                            // Crisp border overlay
                            Rectangle {
                                anchors.fill: parent
                                radius: 18
                                color: "transparent"
                                border.width: themeDel.isActiveTheme ? 2 : (themeDel.isCurrent ? 1.5 : 1)
                                border.color: themeDel.isActiveTheme
                                    ? (model.accent || root.accentColor)
                                    : (themeDel.isCurrent ? Qt.rgba(1, 1, 1, 0.30) : Qt.rgba(1, 1, 1, themeCardMouse.containsMouse ? 0.2 : 0.08))

                                Behavior on border.color {
                                    ColorAnimation { duration: 150 }
                                }
                            }

                            MouseArea {
                                id: themeCardMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    themePathView.currentIndex = index;
                                    root.selectTheme(model.themeId, model.coverPath);
                                }
                            }
                        }

                        Behavior on sc {
                            NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                        }

                        Behavior on op {
                            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
                        }
                    }
                }

                // Left / Right nav arrows
                Rectangle {
                    visible: filteredThemes.count > 1
                    anchors.left: parent.left
                    anchors.leftMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    width: 28
                    height: 28
                    radius: 14
                    z: 6
                    color: prevBtnArea.containsMouse ? Qt.rgba(0, 0, 0, 0.82) : Qt.rgba(0, 0, 0, 0.5)
                    border.width: 1
                    border.color: prevBtnArea.containsMouse ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.5) : Qt.rgba(1, 1, 1, 0.12)

                    Text {
                        anchors.centerIn: parent
                        text: "\uf053"
                        font.family: root.iconFontFamily
                        font.pixelSize: 10
                        color: prevBtnArea.containsMouse ? "#ffffff" : Qt.rgba(1, 1, 1, 0.7)
                    }

                    MouseArea {
                        id: prevBtnArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.movePrevious()
                    }
                }

                Rectangle {
                    visible: filteredThemes.count > 1
                    anchors.right: parent.right
                    anchors.rightMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    width: 28
                    height: 28
                    radius: 14
                    z: 6
                    color: nextBtnArea.containsMouse ? Qt.rgba(0, 0, 0, 0.82) : Qt.rgba(0, 0, 0, 0.5)
                    border.width: 1
                    border.color: nextBtnArea.containsMouse ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.5) : Qt.rgba(1, 1, 1, 0.12)

                    Text {
                        anchors.centerIn: parent
                        text: "\uf054"
                        font.family: root.iconFontFamily
                        font.pixelSize: 10
                        color: nextBtnArea.containsMouse ? "#ffffff" : Qt.rgba(1, 1, 1, 0.7)
                    }

                    MouseArea {
                        id: nextBtnArea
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
