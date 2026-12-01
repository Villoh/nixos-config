import QtQuick
import Quickshell
import Quickshell.Io
import qs.Common
import qs.DCommon.Widgets
import qs.Widgets

// Search + pick a profile for `ovpn start` / `ovpn stop`. Profiles come from `ovpn list --all`:
// the active and imported NetworkManager ones, plus every local .ovpn of the configured providers
// (`ovpn start` imports those on first use). The last pick is kept as plugin state.
Column {
    id: root

    property string pluginId: ""
    property var pluginService: null
    property var transientSurfaceTracker: null

    property var all: []
    property string query: ""
    property string selected: ""
    property bool busy: false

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
    readonly property var results: {
        const words = query.toLowerCase().split(/\s+/).filter(w => w !== "");
        // Without a query only what is already usable; the local files are found by typing.
        const hits = all.filter(p => words.length ? words.every(w => p.name.indexOf(w) >= 0) : p.state !== "available");
        return hits.slice(0, maxRows);
    }

    signal done

    spacing: Theme.spacingM

    onResultsChanged: {
        if (!results.some(p => p.name === selected))
            selected = results.length ? results[0].name : "";
    }
    onVisibleChanged: {
        if (visible)
            refresh();
    }
    Component.onCompleted: refresh()

    function refresh() {
        listProc.running = true;
        search.forceActiveFocus();
    }

    function parse(text) {
        const rows = text.split("\n").filter(l => l !== "").map(l => l.split("\t"));
        all = rows.map(r => ({
                    name: r[0],
                    state: r[1]
                })).sort((a, b) => rank[a.state] - rank[b.state] || (a.name < b.name ? -1 : 1));
        if (selected === "")
            selected = pluginService?.loadPluginState(pluginId, "selected", "") ?? "";
        // Re-evaluate the selection against the fresh list.
        resultsChanged();
    }

    function run(args) {
        busy = true;
        act.command = [ovpn].concat(args);
        act.running = true;
    }

    function connect() {
        if (selected === "" || busy)
            return;
        pluginService?.savePluginState(pluginId, "selected", selected);
        // Profile name = <provider>-<server>-<protocol>; server names may contain dashes.
        const parts = selected.split("-");
        run(["start", parts.slice(1, -1).join("-"), parts[parts.length - 1], parts[0]]);
    }

    function disconnect() {
        if (active !== "" && !busy)
            run(["stop", "all"]);
    }

    Process {
        id: listProc

        command: [root.ovpn, "list", "--all"]
        stdout: StdioCollector {
            onStreamFinished: root.parse(text)
        }
    }

    Process {
        id: act

        stderr: StdioCollector {
            id: err
        }
        onExited: code => {
            root.busy = false;
            root.refresh();
            if (code === 0) {
                root.done();
                return;
            }
            const lines = err.text.trim().split("\n");
            Quickshell.execDetached(["dms", "ipc", "call", "toast", "error", "ovpn: " + (lines[lines.length - 1] || "failed")]);
        }
    }

    StyledText {
        width: root.width
        text: root.busy ? "Working…" : root.active !== "" ? "Connected: " + root.active : "Disconnected"
        font.pixelSize: Theme.fontSizeMedium
        color: root.active !== "" ? Theme.primary : Theme.surfaceVariantText
    }

    DSearchField {
        id: search

        width: root.width
        placeholderText: "Search profiles (es114, nordvpn udp, vpnd…)"
        onTextChanged: root.query = text
    }

    ListView {
        id: list

        width: root.width
        height: Math.min(contentHeight, 8 * 36)
        clip: true
        model: root.results
        currentIndex: root.results.findIndex(p => p.name === root.selected)
        onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)

        delegate: Rectangle {
            required property var modelData

            width: list.width
            height: 36
            radius: Theme.cornerRadius
            color: modelData.name === root.selected ? Theme.primaryContainer : "transparent"

            StyledText {
                anchors.left: parent.left
                anchors.leftMargin: Theme.spacingM
                anchors.verticalCenter: parent.verticalCenter
                text: modelData.name
                color: modelData.name === root.selected ? Theme.primaryContainerText : Theme.surfaceText
            }

            StyledText {
                anchors.right: parent.right
                anchors.rightMargin: Theme.spacingM
                anchors.verticalCenter: parent.verticalCenter
                text: modelData.state === "available" ? "" : modelData.state
                font.pixelSize: Theme.fontSizeSmall
                color: modelData.state === "active" ? Theme.primary : Theme.surfaceVariantText
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.selected = modelData.name
                onDoubleClicked: {
                    root.selected = modelData.name;
                    root.connect();
                }
            }
        }
    }

    StyledText {
        width: root.width
        visible: root.results.length === 0
        wrapMode: Text.WordWrap
        text: root.all.length === 0 ? "No profiles. Put the .ovpn files in ~/.config/openvpn/{nordvpn,vpnd}/ or run `ovpn import`." : "No profile matches."
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
    }

    StyledText {
        width: root.width
        visible: root.query === "" && root.all.length > root.results.length
        text: "Type to search the " + (root.all.length - root.results.length) + " profiles not imported yet."
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.surfaceVariantText
    }
}
