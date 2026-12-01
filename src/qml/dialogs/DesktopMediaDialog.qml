import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Kirigami.Dialog {
    id: root

    property var mediaRequest: null
    property url pageUrl: ""

    title: i18n("Share Your Screen")
    standardButtons: Kirigami.Dialog.Cancel
    preferredWidth: Kirigami.Units.gridUnit * 20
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
        QQC2.Label {
            Layout.fillWidth: true
            text: i18nc("@info", "Page: %1", root.pageUrl.toString())
            wrapMode: Text.Wrap
        }
        QQC2.Label { text: i18nc("@title:group", "Screens") }
        ListView {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, Kirigami.Units.gridUnit * 8)
            clip: true
            model: root.mediaRequest ? root.mediaRequest.screensModel : null
            delegate: QQC2.ItemDelegate {
                required property int index
                required property var model
                width: ListView.view.width
                text: model.display
                onClicked: root.selectSource(root.mediaRequest.screensModel, index, true)
            }
        }
        QQC2.Label { text: i18nc("@title:group", "Windows") }
        ListView {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(contentHeight, Kirigami.Units.gridUnit * 8)
            clip: true
            model: root.mediaRequest ? root.mediaRequest.windowsModel : null
            delegate: QQC2.ItemDelegate {
                required property int index
                required property var model
                width: ListView.view.width
                text: model.display
                onClicked: root.selectSource(root.mediaRequest.windowsModel, index, false)
            }
        }
    }
}
