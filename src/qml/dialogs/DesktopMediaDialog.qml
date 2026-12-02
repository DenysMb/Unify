import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kirigamiaddons.formcard as FormCard

Kirigami.Dialog {
    id: root

    property var mediaRequest: null
    property url pageUrl: ""
    property string serviceName: ""
    property string workspaceName: ""

    title: i18n("Share Your Screen")
    standardButtons: Kirigami.Dialog.Cancel
    preferredWidth: Kirigami.Units.gridUnit * 26
    padding: Kirigami.Units.largeSpacing

    onClosed: {
        if (mediaRequest)
            mediaRequest.cancel();
        mediaRequest = null;
    }

    Component.onDestruction: {
        if (mediaRequest)
            mediaRequest.cancel();
    }

    function show(request) {
        if (mediaRequest)
            mediaRequest.cancel();
        mediaRequest = request;
        open();
    }

    function selectSource(model, row, isScreen) {
        if (!mediaRequest || !model)
            return;
        var selected = model.index(row, 0);
        if (!selected.valid)
            return;
        var request = mediaRequest;
        mediaRequest = null;
        if (isScreen)
            request.selectScreen(selected);
        else
            request.selectWindow(selected);
        close();
    }

    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing
        QQC2.Label {
            Layout.fillWidth: true
            text: i18n("Choose a screen or window to share:")
            wrapMode: Text.WordWrap
        }
        FormCard.FormCard {
            Layout.fillWidth: true
            FormCard.FormButtonDelegate {
                id: screenOption
                objectName: "screenOption"
                text: i18nc("@action:button", "Screen")
                description: i18nc("@info", "Choose a screen in the system dialog")
                icon.name: "monitor-symbolic"
                enabled: root.mediaRequest && root.mediaRequest.screensModel && root.mediaRequest.screensModel.index(0, 0).valid
                onClicked: root.selectSource(root.mediaRequest.screensModel, 0, true)
            }
            FormCard.FormDelegateSeparator {
                above: screenOption
                below: windowOption
            }
            FormCard.FormButtonDelegate {
                id: windowOption
                objectName: "windowOption"
                text: i18nc("@action:button", "Window")
                description: i18nc("@info", "Choose a window in the system dialog")
                icon.name: "window"
                enabled: root.mediaRequest && root.mediaRequest.windowsModel && root.mediaRequest.windowsModel.index(0, 0).valid
                onClicked: root.selectSource(root.mediaRequest.windowsModel, 0, false)
            }
        }
        Flow {
            Layout.fillWidth: true
            spacing: Kirigami.Units.smallSpacing

            QQC2.Label {
                text: i18nc("@label", "Service:")
                color: Kirigami.Theme.disabledTextColor
            }
            QQC2.Label {
                id: serviceInfo
                objectName: "serviceInfo"
                text: root.serviceName || i18nc("@label", "Unknown service")
                font.underline: true
                activeFocusOnTab: true
                width: Math.min(implicitWidth, parent.width)
                wrapMode: Text.WrapAnywhere
                Accessible.name: i18nc("@info", "Service: %1. Current page: %2", text, root.pageUrl.toString())
                QQC2.ToolTip.text: i18nc("@info:tooltip", "Current page: %1", root.pageUrl.toString())
                QQC2.ToolTip.visible: serviceHover.hovered || activeFocus
                QQC2.ToolTip.delay: Kirigami.Units.toolTipDelay
                HoverHandler {
                    id: serviceHover
                }
            }
            QQC2.Label {
                text: "·"
            }
            QQC2.Label {
                text: i18nc("@label", "Workspace:")
                color: Kirigami.Theme.disabledTextColor
            }
            QQC2.Label {
                objectName: "workspaceInfo"
                text: root.workspaceName || i18nc("@label", "Unknown workspace")
                wrapMode: Text.WrapAnywhere
                width: Math.min(implicitWidth, parent.width)
            }
        }
    }
}
