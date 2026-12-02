import QtQuick
import Quickshell.Io
import qs.Common
import qs.Modals.Common
import qs.DCommon.Widgets
import qs.Modules.Plugins

// `dms ipc call ovpn show` opens a DMS modal with the profile manager (desktop entry and
// SUPER+ALT+V call it).
// Everything is done by the `ovpn` script (chezmoi: dot_local/bin/ovpn); this only shows it.
PluginComponent {
    id: root

    // The tallest the dialog has been on the servers page: its implicit height shrinks on the
    // credentials page and the modal must not follow it.
    property real dialogHeight: 0

    IpcHandler {
        target: "ovpn"

        function show(): string {
            modal.open();
            return "OVPN_SHOWN";
        }
    }

    DModal {
        id: modal

        layerNamespace: "dms:ovpn"
        keepPopoutsOpen: true
        shouldBeVisible: false
        shouldHaveFocus: true
        modalWidth: Math.min(Theme.dialogMaxWidth, screenWidth - Theme.spacingXL * 2)
        modalHeight: Math.min(root.dialogHeight > 0 ? root.dialogHeight : 560, screenHeight - Theme.spacingXL * 2)
        onBackgroundClicked: close()

        content: DDialog {
            title: "OpenVPN"
            onRejected: modal.close()
            onImplicitHeightChanged: {
                if (!form.editCreds)
                    root.dialogHeight = Math.max(root.dialogHeight, implicitHeight);
            }

            OvpnForm {
                id: form

                width: parent.width
                pluginId: root.pluginId
                pluginService: root.pluginService
                transientSurfaceTracker: modal.transientSurfaceTracker
            }
        }
    }
}
