import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts

import org.kde.kirigami as Kirigami
import org.kde.kirigamiaddons.formcard as FormCard

Kirigami.ScrollablePage {
    id: root

    title: i18nc("@title", "Settings")

    padding: 0

    Kirigami.ColumnView.pinned: true
    Kirigami.ColumnView.preferredWidth: Kirigami.Units.gridUnit * 18
    Kirigami.ColumnView.minimumWidth: Kirigami.Units.gridUnit * 12
    Kirigami.ColumnView.maximumWidth: Kirigami.Units.gridUnit * 22

    property var permissionBroker

    signal exportRequested
    signal importRequested

    Component {
        id: appearancePage
        SettingsAppearance {}
    }

    Component {
        id: behaviorPage
        SettingsBehavior {}
    }

    Component {
        id: networkPage
        SettingsNetwork {}
    }

    Component {
        id: permissionsPage
        SettingsPermissions { permissionBroker: root.permissionBroker }
    }

    Component {
        id: widevinePage
        SettingsWidevine {}
    }

    FormCard.FormCard {
        id: formCard
        width: parent.width

        states: [
            State {
                name: "centered"
                when: !applicationWindow().pageStack.wideMode
                AnchorChanges {
                    target: formCard
                    anchors.verticalCenter: formCard.parent.verticalCenter
                }
            },
            State {
                name: "top"
                when: applicationWindow().pageStack.wideMode
                AnchorChanges {
                    target: formCard
                    anchors.top: formCard.parent.top
                }
            }
        ]

        FormCard.FormButtonDelegate {
            id: appearanceButton
            text: i18nc("@action:button", "Appearance")
            description: i18nc("@info:whatsthis", "Sidebar, header, and visual layout")
            icon.name: "preferences-desktop-theme"
            onClicked: Kirigami.PageStack.push(appearancePage)
        }

        FormCard.FormDelegateSeparator {
            above: appearanceButton
            below: behaviorButton
        }

        FormCard.FormButtonDelegate {
            id: behaviorButton
            text: i18nc("@action:button", "Behavior")
            description: i18nc("@info:whatsthis", "Audio, downloads, tray, and autostart")
            icon.name: "preferences-system"
            onClicked: Kirigami.PageStack.push(behaviorPage)
        }

        FormCard.FormDelegateSeparator {
            above: behaviorButton
            below: networkButton
        }

        FormCard.FormButtonDelegate {
            id: networkButton
            text: i18nc("@action:button", "Network")
            description: i18nc("@info:whatsthis", "TLS proxy hosts for Cloudflare-protected APIs")
            icon.name: "preferences-system-network"
            onClicked: Kirigami.PageStack.push(networkPage)
        }

        FormCard.FormDelegateSeparator {
            above: networkButton
            below: permissionsButton
        }

        FormCard.FormButtonDelegate {
            id: permissionsButton
            text: i18nc("@action:button", "Website Permissions")
            description: i18nc("@info:whatsthis", "Review and revoke remembered permissions")
            icon.name: "security-high"
            onClicked: Kirigami.PageStack.push(permissionsPage)
        }

        FormCard.FormDelegateSeparator {
            above: permissionsButton
            below: widevineButton
        }

        FormCard.FormButtonDelegate {
            id: widevineButton
            text: i18nc("@action:button", "Widevine (DRM)")
            description: i18nc("@info:whatsthis", "Install and manage Widevine CDM")
            icon.name: "preferences-plugin"
            onClicked: Kirigami.PageStack.push(widevinePage)
        }

        FormCard.FormDelegateSeparator {
            above: widevineButton
            below: exportButton
        }

        FormCard.FormButtonDelegate {
            id: exportButton
            text: i18nc("@action:button", "Export Configuration")
            description: i18nc("@info:whatsthis", "Save services, workspaces, and settings to a JSON file")
            icon.name: "document-export"
            onClicked: root.exportRequested()
        }

        FormCard.FormDelegateSeparator {
            above: exportButton
            below: importButton
        }

        FormCard.FormButtonDelegate {
            id: importButton
            text: i18nc("@action:button", "Import Configuration")
            description: i18nc("@info:whatsthis", "Replace current configuration from a JSON file")
            icon.name: "document-import"
            onClicked: root.importRequested()
        }
    }
}
