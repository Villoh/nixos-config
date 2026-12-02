import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.DCommon.Common
import qs.DCommon.Widgets
import qs.Widgets
import qs.Modules.ControlCenter.Widgets

// Same look as DMS's own VPN panel (Control Center): grouped rows, click a row to connect or
// disconnect, icon buttons on the row for import and delete. Everything goes through the `ovpn`
// script. `ovpn list --all` gives the NetworkManager profiles (active, imported) plus every online
// NordVPN server from NordVPN's API (available); connecting or importing one downloads its .ovpn.
Column {
    id: root

    property string pluginId: ""
    property var pluginService: null
    property var transientSurfaceTracker: null

    property var all: []
    property string query: ""
    property string proto: "tcp"
    property bool busy: false
    property string busyName: ""
    // A delete needs a second click on the same row within a few seconds.
    property string confirmName: ""
    property bool confirmAll: false
    // NordVPN service credentials live in ~/.config/ovpn/credentials (ovpn login); with them the
    // script connects any profile without asking, which a modal cannot do.
    property bool hasCreds: false
    property bool editCreds: false

    readonly property string ovpn: Quickshell.env("HOME") + "/.local/bin/ovpn"
    readonly property int maxRows: 50
    readonly property var rank: ({
            active: 0,
            imported: 1,
            available: 2
        })
    readonly property string active: (all.find(p => p.state === "active") || {
            name: ""
        }).name
    readonly property var matches: {
        const words = query.toLowerCase().split(/\s+/).filter(w => w !== "");
        // Without a query only what is already usable; the rest is found by typing.
        return all.filter(p => (proto === "all" || p.proto === proto) && (words.length ? words.every(w => p.hay.indexOf(w) >= 0) : p.state !== "available"));
    }
    readonly property var results: matches.slice(0, maxRows)
    readonly property var importable: matches.filter(p => p.state === "available" && p.name.startsWith("nordvpn-"))

    spacing: Theme.spacingM

    onVisibleChanged: {
        if (visible)
            refresh();
    }
    Component.onCompleted: refresh()

    function refresh() {
        listProc.running = true;
        credCheck.running = true;
        editCreds = false;
        search.forceActiveFocus();
    }

    function parse(text) {
        // name, state, country, city, load
        const rows = text.split("\n").filter(l => l !== "").map(l => l.split("\t"));
        all = rows.map(r => {
            const load = r[4] ? Number(r[4]) : 999;
            const where = [r[3], r[2]].filter(x => x);
            return {
                name: r[0],
                state: r[1],
                proto: r[0].substring(r[0].lastIndexOf("-") + 1),
                load: load,
                hay: (r[0] + " " + where.join(" ")).toLowerCase(),
                detail: where.join(", ") + (load < 999 ? (where.length ? " · " : "") + load + "%" : "")
            };
        }).sort((a, b) => root.rank[a.state] - root.rank[b.state] || a.load - b.load || (a.name < b.name ? -1 : 1));
    }

    function run(name, args, stdin) {
        busy = true;
        busyName = name;
        act.stdinText = stdin ?? "";
        act.stdinEnabled = stdin !== undefined;
        act.command = [ovpn].concat(args);
        act.running = true;
    }

    function toast(kind, message) {
        Quickshell.execDetached(["dms", "ipc", "call", "toast", kind, "ovpn: " + message]);
    }

    // Profile name = <provider>-<server>-<protocol>; server names may contain dashes.
    function parts(name) {
        const p = name.split("-");
        return {
            provider: p[0],
            server: p.slice(1, -1).join("-"),
            proto: p[p.length - 1]
        };
    }

    function connect(name) {
        if (busy)
            return;
        const p = parts(name);
        run(name, (hasCreds ? ["--auth", "file"] : []).concat(["start", p.server, p.proto, p.provider]));
    }

    function disconnect() {
        if (!busy && active !== "")
            run(active, ["stop", "all"]);
    }

    function importProfile(name) {
        const p = parts(name);
        if (!busy && p.provider === "nordvpn")
            run(name, ["import", "--servers", p.server, "--protocol", p.proto]);
    }

    function remove(name) {
        if (busy)
            return;
        if (confirmName !== name) {
            confirmName = name;
            confirmTimer.restart();
            return;
        }
        confirmName = "";
        run(name, ["creds", "delete", name, "--yes"]);
    }

    // Every NordVPN server the current search matches, not only the rows shown (with "all", the
    // udp and tcp profile of each). Slow for hundreds: each one is downloaded and added to
    // NetworkManager.
    function importMatches() {
        if (busy || importable.length === 0)
            return;
        if (!confirmAll) {
            confirmAll = true;
            confirmTimer.restart();
            return;
        }
        confirmAll = false;
        run("*", ["import", "--servers", Array.from(new Set(importable.map(p => parts(p.name).server))).join(","), "--protocol", proto === "all" ? "both" : proto, "--yes"]);
    }

    function saveCreds() {
        if (busy || userField.text === "" || passField.text === "")
            return;
        run("", ["login", "--stdin"], userField.text + "\n" + passField.text + "\n");
        passField.text = "";
        editCreds = false;
    }

    function updateServers() {
        if (!busy)
            run("", ["servers", "--refresh"]);
    }

    Timer {
        id: confirmTimer

        interval: 3000
        onTriggered: {
            root.confirmName = "";
            root.confirmAll = false;
        }
    }

    Process {
        id: listProc

        command: [root.ovpn, "list", "--all"]
        stdout: StdioCollector {
            onStreamFinished: root.parse(text)
        }
    }

    Process {
        id: credCheck

        command: [root.ovpn, "login", "--check"]
        onExited: code => root.hasCreds = code === 0
    }

    Process {
        id: act

        property string stdinText: ""

        stdout: StdioCollector {
            id: out
        }
        stderr: StdioCollector {
            id: err
        }
        onStarted: if (stdinEnabled)
            write(stdinText)
        onExited: code => {
            root.busy = false;
            root.busyName = "";
            root.refresh();
            if (code !== 0)
                root.toast("error", err.text.trim().split("\n").pop() || "failed");
        }
    }

    // ---- Servers page ----

    CcGroup {
        width: root.width
        visible: !root.editCreds

        CcListRow {
            iconName: "vpn_key"
            iconColor: root.active !== "" ? Theme.primary : Theme.surfaceText
            title: root.active !== "" ? "Active: " + root.active : "Active: None"

            DButton {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.active !== ""
                buttonHeight: Theme.buttonHeightXS
                iconName: "link_off"
                iconSize: Theme.iconSizeSmall
                text: "Disconnect"
                backgroundColor: Theme.errorHover
                textColor: Theme.error
                enabled: !root.busy
                onClicked: root.disconnect()
            }
        }
    }

    Row {
        width: root.width
        visible: !root.editCreds
        spacing: Theme.spacingS

        DSearchField {
            id: search

            width: parent.width - protoBox.width - refreshButton.width - parent.spacing * 2
            placeholderText: "Search country, city or server"
            onTextChanged: root.query = text
            onAccepted: if (root.results.length)
                root.connect(root.results[0].name)
        }

        DDropdown {
            id: protoBox

            anchors.verticalCenter: parent.verticalCenter
            // Compact keeps the trigger at dropdownWidth and still shows the value; same height and
            // rounding as the search field.
            compactMode: true
            dropdownWidth: 92
            triggerHeight: Style.fieldHeightLarge
            triggerRadius: Style.pillControls ? Style.fullRadius(dropdownWidth, triggerHeight) : Style.cornerRadiusL
            transientSurfaceTracker: root.transientSurfaceTracker
            currentValue: root.proto
            options: ["tcp", "udp", "all"]
            onValueChanged: value => root.proto = value
        }

        DActionButton {
            id: refreshButton

            anchors.verticalCenter: parent.verticalCenter
            iconName: "refresh"
            iconColor: Theme.surfaceText
            Accessible.name: "Update servers"
            enabled: !root.busy
            onClicked: root.updateServers()
        }
    }

    Row {
        width: root.width
        height: Theme.buttonHeightXS
        visible: !root.editCreds
        spacing: Theme.spacingS

        StyledText {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - importAll.width - parent.spacing
            elide: Text.ElideRight
            visible: root.query !== "" && root.matches.length > 0
            text: root.matches.length > root.maxRows ? "Showing " + root.maxRows + " of " + root.matches.length : root.matches.length + (root.matches.length === 1 ? " match" : " matches")
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.surfaceVariantText
        }

        DButton {
            id: importAll

            visible: root.query !== "" && root.importable.length > 0
            buttonHeight: Theme.buttonHeightXS
            iconName: root.confirmAll ? "check" : "download"
            iconSize: Theme.iconSizeSmall
            text: root.confirmAll ? "Confirm: import " + root.importable.length : "Import all " + root.importable.length
            variant: root.confirmAll ? "filled" : "tonal"
            busy: root.busy && root.busyName === "*"
            enabled: !root.busy
            onClicked: root.importMatches()
        }
    }

    Item {
        width: root.width
        height: 8 * 56
        visible: !root.editCreds

        CcEmptyState {
            anchors.centerIn: parent
            visible: root.results.length === 0
            iconName: "vpn_key_off"
            title: root.all.length === 0 ? "No servers" : root.query === "" ? "No " + (root.proto === "all" ? "" : root.proto + " ") + "profiles imported" : "No match"
            subtitle: root.all.length === 0 ? "Offline? Use refresh to download the NordVPN server list" : root.query === "" ? "Type a country, city or server to search NordVPN" : ""
        }

        DListView {
            id: list

            anchors.fill: parent
            visible: root.results.length > 0
            spacing: Theme.groupedListGap
            clip: true
            model: ScriptModel {
                values: root.results
                objectProp: "name"
            }

            delegate: CcListRow {
                id: row

                required property var modelData
                required property int index
                readonly property bool isActive: modelData.state === "active"
                readonly property bool isBusy: root.busy && root.busyName === modelData.name

                width: list.width
                topRadius: index === 0 ? Theme.groupedListOuterRadius : Theme.groupedListInnerRadius
                bottomRadius: index === list.count - 1 ? Theme.groupedListOuterRadius : Theme.groupedListInnerRadius
                iconName: isBusy ? "" : (isActive ? "vpn_lock" : "vpn_key_off")
                active: isActive
                title: modelData.name
                subtitle: modelData.detail
                clickable: true
                enabled: !(root.busy && !isBusy)
                onClicked: isActive ? root.disconnect() : root.connect(modelData.name)

                leading: DSpinner {
                    size: Theme.iconSizeMedium
                    color: Theme.warning
                    visible: row.isBusy
                    running: visible
                }

                DActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: row.isActive
                    buttonSize: Theme.buttonHeightXS
                    iconSize: Theme.iconSizeMedium
                    iconName: "link_off"
                    iconColor: row.contentColor
                    Accessible.name: "Disconnect"
                    onClicked: root.disconnect()
                }

                DActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: row.modelData.state === "available" && row.modelData.name.startsWith("nordvpn-")
                    buttonSize: Theme.buttonHeightXS
                    iconSize: Theme.iconSizeMedium
                    iconName: "download"
                    iconColor: Theme.surfaceText
                    Accessible.name: "Import"
                    onClicked: root.importProfile(row.modelData.name)
                }

                DActionButton {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: row.modelData.state !== "available"
                    buttonSize: Theme.buttonHeightXS
                    iconSize: Theme.iconSizeMedium
                    iconName: root.confirmName === row.modelData.name ? "check" : "delete"
                    iconColor: Theme.error
                    Accessible.name: root.confirmName === row.modelData.name ? "Confirm delete" : "Delete"
                    onClicked: root.remove(row.modelData.name)
                }
            }
        }
    }

    CcGroup {
        width: root.width
        visible: !root.editCreds

        CcListRow {
            iconName: "key"
            title: "NordVPN credentials"
            subtitle: root.hasCreds ? "Saved" : "Not saved: connecting would ask in a terminal"
            subtitleColor: root.hasCreds ? Theme.surfaceVariantText : Theme.warning
            clickable: true
            showChevron: true
            onClicked: {
                root.editCreds = true;
                userField.forceActiveFocus();
            }
        }
    }

    // ---- Credentials page ----

    CcGroup {
        width: root.width
        visible: root.editCreds

        CcListRow {
            iconName: "arrow_back"
            title: "NordVPN credentials"
            subtitle: "Service credentials, not your account login. Kept in ~/.config/ovpn/credentials (mode 600)."
            clickable: true
            onClicked: {
                root.editCreds = false;
                search.forceActiveFocus();
            }
        }
    }

    Column {
        width: root.width
        visible: root.editCreds
        spacing: Theme.spacingS

        DTextField {
            id: userField

            width: parent.width
            placeholderText: "Service username"
        }

        DTextField {
            id: passField

            width: parent.width
            placeholderText: root.hasCreds ? "Service password (saving replaces the stored one)" : "Service password"
            echoMode: TextInput.Password
            showPasswordToggle: true
            onAccepted: root.saveCreds()
        }

        DButton {
            text: "Save credentials"
            buttonHeight: Theme.buttonHeightXS
            enabled: userField.text !== "" && passField.text !== "" && !root.busy
            onClicked: root.saveCreds()
        }
    }
}
