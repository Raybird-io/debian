// Packages (kpkg) UI. Material style, coloured from Dux Shell's palette (backend.theme).
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import QtQuick.Dialogs

ApplicationWindow {
    id: win
    width: 1180; height: 760
    minimumWidth: 760; minimumHeight: 480
    visible: true
    title: "Packages"

    // Dux colours (Material 3 names from matugen)
    readonly property var t: backend.theme
    readonly property int radius: 16
    property int page: 0                 // 0 mine, 1 find, 2 repos
    property string filterKind: "all"    // all, debian, third, local, updates
    property string sortBy: "name"
    property var selected: ({})          // details of the selected package
    property var results: []

    Material.theme: t.dark ? Material.Dark : Material.Light
    Material.accent: t.primary
    Material.primary: t.primary
    Material.background: t.surface
    Material.foreground: t.on_surface
    color: t.surface

    function kindColor(kind) {
        return kind === "debian" ? t.secondary_container
             : kind === "third" ? t.primary_container
             : t.error_container
    }
    function kindText(kind) {
        return kind === "debian" ? t.on_secondary_container
             : kind === "third" ? t.on_primary_container
             : t.on_error_container
    }
    function select(name) { selected = backend.details(name) }
    function ask(action, names) { backend.preview(action, names) }
    function runUpdate() { job.start_(); backend.run("update", []) }

    readonly property var shown: {
        const q = filterField.text.toLowerCase()
        let rows = backend.installed.filter(r =>
            (filterKind === "all" || (filterKind === "updates" ? r.upgradable : r.kind === filterKind))
            && (q === "" || r.name.indexOf(q) >= 0 || r.summary.toLowerCase().indexOf(q) >= 0))
        if (sortBy === "size") rows.sort((a, b) => b.sizeBytes - a.sizeBytes)
        return rows
    }

    Connections {
        target: backend
        function onSearchResults(rows) { win.results = rows; searchBusy.running = false }
        function onPlan(action, names, info) { confirm.open_(action, names, info) }
        function onJobLine(line) { log.append(line) }
        function onJobFinished(ok, msg) { job.done = true; job.ok = ok; job.message = msg }
        function onError(msg) { toast.show(msg) }
        function onInstalledChanged() { if (win.selected.name) win.select(win.selected.name) }
    }

    Component.onCompleted: if (backend.startFile) ask("install-file", [backend.startFile])

    // ---------------- small building blocks ----------------
    component Chip: Rectangle {
        property alias text: label.text
        property color fg: t.on_surface
        implicitHeight: 26; implicitWidth: label.implicitWidth + 20
        radius: 13
        Label { id: label; anchors.centerIn: parent; color: parent.fg; font.pixelSize: 12 }
    }

    component FilterChip: Rectangle {
        property string kind
        property alias text: label.text
        readonly property bool on: win.filterKind === kind
        implicitHeight: 32; implicitWidth: label.implicitWidth + 28
        radius: 16
        color: on ? t.secondary_container : "transparent"
        border.width: on ? 0 : 1; border.color: t.outline_variant
        Label { id: label; anchors.centerIn: parent; font.pixelSize: 13
                color: parent.on ? t.on_secondary_container : t.on_surface_variant }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                    onClicked: win.filterKind = parent.kind }
    }

    component NavItem: Rectangle {
        property int index
        property alias text: label.text
        property alias icon: ico.text
        property string badge: ""
        readonly property bool on: win.page === index
        Layout.fillWidth: true
        implicitHeight: 44; radius: 22
        color: on ? t.secondary_container : (ma.containsMouse ? t.surface_container_high : "transparent")
        RowLayout {
            anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 12
            Label { id: ico; font.pixelSize: 16; color: label.color }
            Label { id: label; Layout.fillWidth: true; font.pixelSize: 14; font.weight: Font.Medium
                    color: parent.parent.on ? t.on_secondary_container : t.on_surface }
            Label { text: badge; color: t.on_surface_variant; font.pixelSize: 12 }
        }
        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor; onClicked: win.page = parent.index }
    }

    component ActionItem: Rectangle {
        property alias text: label.text
        property alias icon: ico.text
        signal clicked
        Layout.fillWidth: true
        implicitHeight: 40; radius: 20
        color: ma2.containsMouse ? t.surface_container_high : "transparent"
        RowLayout {
            anchors.fill: parent; anchors.leftMargin: 16; spacing: 12
            Label { id: ico; font.pixelSize: 15; color: t.primary }
            Label { id: label; Layout.fillWidth: true; color: t.on_surface_variant; font.pixelSize: 13 }
        }
        MouseArea { id: ma2; anchors.fill: parent; hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor; onClicked: parent.clicked() }
    }

    component PackageRow: Rectangle {
        required property var modelData
        width: ListView.view ? ListView.view.width : 0
        height: 64; radius: 12
        readonly property bool isSel: win.selected.name === modelData.name
        color: isSel ? t.surface_container_highest : (rowMa.containsMouse ? t.surface_container_high : t.surface_container)
        RowLayout {
            anchors.fill: parent; anchors.leftMargin: 16; anchors.rightMargin: 16; spacing: 12
            ColumnLayout {
                Layout.fillWidth: true; spacing: 2
                Label { text: modelData.name; font.pixelSize: 14; font.weight: Font.DemiBold
                        color: t.on_surface; elide: Text.ElideRight; Layout.fillWidth: true }
                Label { text: modelData.summary; font.pixelSize: 12; color: t.on_surface_variant
                        elide: Text.ElideRight; Layout.fillWidth: true }
            }
            Chip { visible: modelData.upgradable; text: "update"; color: t.primary; fg: t.on_primary }
            Chip { text: modelData.origin; color: win.kindColor(modelData.kind); fg: win.kindText(modelData.kind) }
            Label { text: modelData.version; color: t.on_surface_variant; font.pixelSize: 12
                    Layout.preferredWidth: 150; elide: Text.ElideMiddle; horizontalAlignment: Text.AlignRight }
            Label { text: modelData.installed ? modelData.size : "not installed"
                    color: t.on_surface_variant; font.pixelSize: 12
                    Layout.preferredWidth: 80; horizontalAlignment: Text.AlignRight }
        }
        MouseArea { id: rowMa; anchors.fill: parent; hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor; onClicked: win.select(modelData.name) }
    }

    component Pill: TextField {
        Layout.fillWidth: true
        implicitHeight: 44
        leftPadding: 20; rightPadding: 20
        color: t.on_surface
        placeholderTextColor: t.on_surface_variant
        background: Rectangle { radius: 22; color: t.surface_container_high
                                border.width: parent.activeFocus ? 2 : 0; border.color: t.primary }
    }

    component Section: Label {
        color: t.primary; font.pixelSize: 12; font.weight: Font.DemiBold
        topPadding: 10; Layout.fillWidth: true
    }

    // ---------------- layout ----------------
    RowLayout {
        anchors.fill: parent; anchors.margins: 12; spacing: 12

        // Sidebar
        Rectangle {
            Layout.fillHeight: true; Layout.preferredWidth: 236
            radius: win.radius; color: t.surface_container_low
            ColumnLayout {
                anchors.fill: parent; anchors.margins: 12; spacing: 4
                Label { text: "Packages"; font.pixelSize: 22; font.weight: Font.Medium
                        color: t.on_surface; leftPadding: 12; bottomPadding: 12; topPadding: 8 }
                NavItem { index: 0; icon: "▤"; text: "My packages"; badge: String(backend.installed.length) }
                NavItem { index: 1; icon: "⌕"; text: "Find & install" }
                NavItem { index: 2; icon: "⛁"; text: "Repositories"; badge: String(backend.sources.length) }
                Item { Layout.fillHeight: true }
                Rectangle { Layout.fillWidth: true; height: 1; color: t.outline_variant; Layout.bottomMargin: 6 }
                ActionItem { icon: "↻"; text: "Refresh repositories"; onClicked: win.runUpdate() }
                ActionItem { icon: "⌫"; text: "Clean up unused"; onClicked: win.ask("autoremove", []) }
                ActionItem { icon: "⤓"; text: "Install a .deb file…"; onClicked: debDialog.open() }
                Label { visible: backend.loading; text: "Reading packages…"; color: t.on_surface_variant
                        font.pixelSize: 12; leftPadding: 16; topPadding: 6 }
            }
        }

        // Main area
        StackLayout {
            Layout.fillWidth: true; Layout.fillHeight: true
            Layout.preferredWidth: 400; Layout.minimumWidth: 300
            currentIndex: win.page

            // 0: My packages
            ColumnLayout {
                spacing: 12
                RowLayout {
                    spacing: 12
                    Pill { id: filterField; placeholderText: "Filter my packages" }
                    ComboBox {
                        Layout.preferredWidth: 160
                        model: ["Sort: name", "Sort: size"]
                        onActivated: i => win.sortBy = i === 0 ? "name" : "size"
                    }
                }
                Flow {
                    Layout.fillWidth: true; spacing: 8
                    FilterChip { kind: "all"; text: "All" }
                    FilterChip { kind: "debian"; text: "Debian" }
                    FilterChip { kind: "third"; text: "Third-party repos" }
                    FilterChip { kind: "local"; text: "Local .deb" }
                    FilterChip { kind: "updates"; text: "Updates" }
                }
                Label { text: win.shown.length + " shown · only packages you installed on purpose"
                        color: t.on_surface_variant; font.pixelSize: 12
                        Layout.fillWidth: true; elide: Text.ElideRight }
                ListView {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    clip: true; spacing: 4
                    model: win.shown
                    delegate: PackageRow {}
                    ScrollBar.vertical: ScrollBar {}
                    BusyIndicator { anchors.centerIn: parent; running: backend.loading && parent.count === 0 }
                }
            }

            // 1: Find & install
            ColumnLayout {
                spacing: 12
                RowLayout {
                    spacing: 12
                    Pill { id: searchField; placeholderText: "Search all packages, press Enter"
                           onAccepted: { searchBusy.running = true; backend.search(text) } }
                    BusyIndicator { id: searchBusy; running: false; implicitWidth: 36; implicitHeight: 36 }
                }
                Label { text: win.results.length ? win.results.length + " results (max 300)"
                                                  : "Type at least 2 letters. Searches names and descriptions."
                        color: t.on_surface_variant; font.pixelSize: 12 }
                ListView {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    clip: true; spacing: 4
                    model: win.results
                    delegate: PackageRow {}
                    ScrollBar.vertical: ScrollBar {}
                }
            }

            // 2: Repositories
            ColumnLayout {
                spacing: 12
                Label { text: "Where your packages come from (/etc/apt/sources.list.d). Third-party repos are highlighted."
                        color: t.on_surface_variant; font.pixelSize: 13; wrapMode: Text.Wrap; Layout.fillWidth: true }
                ListView {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    clip: true; spacing: 6
                    model: backend.sources
                    ScrollBar.vertical: ScrollBar {}
                    delegate: Rectangle {
                        required property var modelData
                        width: ListView.view.width; height: repoCol.implicitHeight + 24; radius: 12
                        color: modelData.thirdParty ? t.primary_container : t.surface_container
                        readonly property color fg: modelData.thirdParty ? t.on_primary_container : t.on_surface
                        RowLayout {
                            anchors.fill: parent; anchors.margins: 12; spacing: 12
                            ColumnLayout {
                                id: repoCol; Layout.fillWidth: true; spacing: 2
                                Label { text: modelData.file.split("/").pop(); color: fg
                                        font.pixelSize: 14; font.weight: Font.DemiBold }
                                Label { text: modelData.uris; color: fg; opacity: 0.8; font.pixelSize: 12
                                        elide: Text.ElideRight; Layout.fillWidth: true }
                                Label { text: modelData.suites + "  " + modelData.components; color: fg
                                        opacity: 0.8; font.pixelSize: 12 }
                            }
                            Chip { visible: !modelData.enabled; text: "disabled"; color: t.error_container; fg: t.on_error_container }
                            Chip { text: modelData.count + " of my packages"; color: t.surface_container_highest }
                        }
                    }
                }
            }
        }

        // Details panel
        Rectangle {
            visible: !!win.selected.name
            Layout.fillHeight: true; Layout.preferredWidth: 380
            radius: win.radius; color: t.surface_container_low
            ScrollView {
                id: detailsScroll
                anchors.fill: parent; anchors.margins: 16
                contentWidth: availableWidth
                ColumnLayout {
                    width: detailsScroll.availableWidth; spacing: 6
                    RowLayout {
                        Layout.fillWidth: true
                        Label { text: win.selected.name || ""; font.pixelSize: 20; font.weight: Font.Medium
                                color: t.on_surface; Layout.fillWidth: true; elide: Text.ElideRight }
                        ToolButton { text: "✕"; onClicked: win.selected = ({}) }
                    }
                    Label { text: win.selected.summary || ""; color: t.on_surface_variant
                            wrapMode: Text.Wrap; Layout.fillWidth: true }
                    Flow {
                        Layout.fillWidth: true; spacing: 6; Layout.topMargin: 4
                        Chip { text: win.selected.origin || ""; color: win.kindColor(win.selected.kind)
                               fg: win.kindText(win.selected.kind) }
                        Chip { visible: !!win.selected.auto; text: "auto-installed"; color: t.surface_container_highest }
                        Chip { visible: !!win.selected.essential; text: "essential"; color: t.error_container; fg: t.on_error_container }
                    }
                    RowLayout {
                        Layout.topMargin: 8; spacing: 8
                        Button {
                            visible: !win.selected.installed; text: "Install"; highlighted: true
                            onClicked: win.ask("install", [win.selected.name])
                        }
                        Button {
                            visible: !!win.selected.upgradable; text: "Update"; highlighted: true
                            onClicked: win.ask("install", [win.selected.name])
                        }
                        Button {
                            visible: !!win.selected.installed; text: "Remove"
                            onClicked: win.ask("remove", [win.selected.name])
                        }
                        Button {
                            visible: !!win.selected.installed; text: "Purge"
                            Material.foreground: t.error
                            ToolTip.visible: hovered; ToolTip.text: "Remove, plus its system-wide settings in /etc"
                            onClicked: win.ask("purge", [win.selected.name])
                        }
                    }
                    Section { text: "VERSION" }
                    Label { text: (win.selected.installed ? "Installed " + win.selected.version : "Available " + win.selected.version)
                                  + (win.selected.upgradable ? "\nNewer: " + win.selected.candidate : "")
                            color: t.on_surface; wrapMode: Text.Wrap; Layout.fillWidth: true }
                    Section { text: "SOURCE" }
                    Label { text: win.selected.file ? win.selected.file : (win.selected.kind === "local"
                                  ? "Installed from a .deb file, not from any repository you have now." : "-")
                            color: t.on_surface; wrapMode: Text.Wrap; Layout.fillWidth: true }
                    Section { text: "SIZE ON DISK" }
                    Label { text: win.selected.size || ""; color: t.on_surface }
                    Section { visible: !!win.selected.homepage; text: "HOMEPAGE" }
                    Label { visible: !!win.selected.homepage; text: win.selected.homepage || ""
                            color: t.primary; wrapMode: Text.WrapAnywhere; Layout.fillWidth: true
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                        onClicked: Qt.openUrlExternally(win.selected.homepage) } }
                    Section { text: "DESCRIPTION" }
                    Label { text: win.selected.description || ""; color: t.on_surface_variant
                            wrapMode: Text.Wrap; Layout.fillWidth: true; font.pixelSize: 13 }
                    Section { text: "NEEDS (" + (win.selected.depends || []).length + ")" }
                    Flow {
                        Layout.fillWidth: true; spacing: 6
                        Repeater { model: win.selected.depends || []
                                   Chip { required property var modelData; text: modelData; color: t.surface_container_high } }
                    }
                    Section { text: "NEEDED BY, INSTALLED (" + (win.selected.requiredBy || []).length + ")" }
                    Flow {
                        Layout.fillWidth: true; spacing: 6
                        Repeater { model: win.selected.requiredBy || []
                                   Chip { required property var modelData; text: modelData; color: t.surface_container_high
                                          MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                                                      onClicked: win.select(modelData) } } }
                    }
                }
            }
        }
    }

    // ---------------- dialogs ----------------
    FileDialog {
        id: debDialog
        title: "Pick a .deb file"
        nameFilters: ["Debian packages (*.deb)"]
        onAccepted: win.ask("install-file", [backend.localPath(selectedFile.toString())])
    }

    Dialog {
        id: confirm
        property string action
        property var names: []
        property var info: ({})
        function open_(a, n, i) { action = a; names = n; info = i; open() }
        anchors.centerIn: parent
        width: Math.min(560, win.width - 80)
        modal: true
        title: ({ "install": "Install", "remove": "Remove", "purge": "Purge",
                  "autoremove": "Clean up unused packages", "install-file": "Install .deb file" })[action] || action
        header: Label { text: parent.title; color: t.on_surface; font.pixelSize: 22
                        padding: 24; bottomPadding: 8; elide: Text.ElideRight }
        background: Rectangle { radius: 28; color: t.surface_container_high }
        ColumnLayout {
            anchors.fill: parent; spacing: 8
            Label { visible: !confirm.info.ok; text: "apt says this won't work:\n" + (confirm.info.message || "")
                    color: t.error; wrapMode: Text.Wrap; Layout.fillWidth: true }
            Label { visible: !!confirm.info.ok && (confirm.info.remove || []).length > 0
                    text: "Will be removed (" + (confirm.info.remove || []).length + "):"
                    color: t.error; font.weight: Font.DemiBold }
            Label { visible: !!confirm.info.ok && (confirm.info.remove || []).length > 0
                    text: (confirm.info.remove || []).join(", "); color: t.on_surface
                    wrapMode: Text.Wrap; Layout.fillWidth: true; Layout.maximumHeight: 160; clip: true }
            Label { visible: !!confirm.info.ok && (confirm.info.install || []).length > 0
                    text: "Will be installed or updated (" + (confirm.info.install || []).length + "):"
                    color: t.primary; font.weight: Font.DemiBold }
            Label { visible: !!confirm.info.ok && (confirm.info.install || []).length > 0
                    text: (confirm.info.install || []).join(", "); color: t.on_surface
                    wrapMode: Text.Wrap; Layout.fillWidth: true; Layout.maximumHeight: 160; clip: true }
            Label { visible: !!confirm.info.ok && !(confirm.info.install || []).length && !(confirm.info.remove || []).length
                    text: "Nothing to do."; color: t.on_surface_variant }
        }
        footer: DialogButtonBox {
            background: null
            Button { text: "Cancel"; flat: true; DialogButtonBox.buttonRole: DialogButtonBox.RejectRole }
            Button {
                text: "Continue"; highlighted: true
                enabled: !!!!confirm.info.ok && ((confirm.info.install || []).length + (confirm.info.remove || []).length) > 0
                DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole
            }
        }
        onAccepted: { job.start_(); backend.run(action, names) }
    }

    Dialog {
        id: job
        property bool done: false
        property bool ok: false
        property string message: ""
        function start_() { done = false; ok = false; message = ""; log.text = ""; open() }
        anchors.centerIn: parent
        width: Math.min(820, win.width - 80); height: Math.min(560, win.height - 80)
        modal: true; closePolicy: Popup.NoAutoClose
        title: done ? message : "Working… (Dux asks for your password)"
        header: Label { text: parent.title; color: t.on_surface; font.pixelSize: 22
                        padding: 24; bottomPadding: 8; elide: Text.ElideRight }
        background: Rectangle { radius: 28; color: t.surface_container_high }
        ScrollView {
            id: logScroll
            anchors.fill: parent
            TextArea {
                id: log; readOnly: true; wrapMode: Text.WrapAnywhere
                font.family: "monospace"; font.pixelSize: 12; color: t.on_surface_variant
                background: Rectangle { radius: 12; color: t.surface_container_lowest }
                onTextChanged: cursorPosition = length
            }
        }
        footer: DialogButtonBox {
            background: null
            Button { text: "Close"; enabled: job.done; DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole }
        }
    }

    // Error toast
    Rectangle {
        id: toast
        function show(msg) { toastLabel.text = msg; visible = true; hideTimer.restart() }
        visible: false
        anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 24
        width: Math.min(toastLabel.implicitWidth + 40, win.width - 80); height: toastLabel.implicitHeight + 24
        radius: 12; color: t.error_container
        Label { id: toastLabel; anchors.centerIn: parent; width: parent.width - 40
                color: t.on_error_container; wrapMode: Text.Wrap }
        Timer { id: hideTimer; interval: 6000; onTriggered: toast.visible = false }
    }
}
