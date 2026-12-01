import QtQuick
import Quickshell.Io
import qs.Common
import qs.Modals.Common
import qs.DCommon.Widgets
import qs.Modules.Plugins

// `dms ipc call ovpn show` opens a DMS modal to connect or disconnect an OpenVPN profile.
// Everything is done by the `ovpn` script (chezmoi: dot_local/bin/ovpn); this only shows it.
PluginComponent {
    id: root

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
        modalHeight: contentLoader.item ? Math.min(contentLoader.item.implicitHeight, screenHeight - Theme.spacingXL * 2) : 320
        onBackgroundClicked: close()

        content: DDialog {
            title: "OpenVPN"
            onAccepted: form.connect()
            onRejected: modal.close()

            OvpnForm {
                id: form

                width: parent.width
                pluginId: root.pluginId
                pluginService: root.pluginService
                transientSurfaceTracker: modal.transientSurfaceTracker
                onDone: modal.close()
            }

            actions: [
                DButton {
                    text: "Close"
                    variant: "text"
                    onClicked: modal.close()
                },
                DButton {
                    text: "Disconnect"
                    variant: "text"
                    iconName: "link_off"
                    enabled: form.active !== "" && !form.busy
                    onClicked: form.disconnect()
                },
                DButton {
                    text: "Connect"
                    iconName: "vpn_key"
                    enabled: form.selected !== "" && !form.busy
                    onClicked: form.connect()
                }
            ]
        }
    }
}
