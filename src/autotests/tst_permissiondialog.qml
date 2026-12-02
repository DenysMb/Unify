import QtQuick
import QtTest
import QtWebEngine
import Qt.labs.qmlmodels
import "../qml/dialogs" as Dialogs

TestCase {
    id: testCase
    name: "PermissionDialog"
    when: windowShown

    function i18n(text) { return text; }
    function i18nc(context, text) { return text; }

    QtObject {
        id: fakeStore
        property bool granted: false
        property int remembered: 0
        property int revoked: 0
        function isGranted(scope, origin, type) { return granted; }
        function remember(scope, origin, type) { remembered++; }
        function revoke(scope, origin, type) { revoked++; }
        function sameOrigin(first, second) { return first.toString() === second.toString(); }
    }

    Item { id: owner; property url url: "https://example.test/" }
    Item { id: otherOwner; property url url: "https://other.test/" }

    Component {
        id: requestComponent
        QtObject {
            property bool isValid: true
            property url origin: "https://example.test"
            property int permissionType: WebEnginePermission.PermissionType.MediaAudioCapture
            property int grants: 0
            property int denials: 0
            property int resets: 0
            function grant() { grants++; }
            function deny() { denials++; }
            function reset() { resets++; }
            function isPersistent(type) { return true; }
        }
    }

    Dialogs.PermissionDialog {
        id: dialog
        store: fakeStore
    }

    Dialogs.DesktopMediaDialog { id: desktopDialog }

    TableModel {
        id: sourceModel
        TableModelColumn { display: "name" }
        rows: [{name: "First"}, {name: "Second"}, {name: "Third"}]
    }

    Component {
        id: mediaRequestComponent
        QtObject {
            property var screensModel: sourceModel
            property var windowsModel: sourceModel
            property int selectedScreen: -1
            property int selectedWindow: -1
            property int cancellations: 0
            function selectScreen(index) { selectedScreen = index.row; }
            function selectWindow(index) { selectedWindow = index.row; }
            function cancel() { cancellations++; }
        }
    }

    function init() {
        fakeStore.granted = false;
        fakeStore.remembered = 0;
        fakeStore.revoked = 0;
    }

    function cleanup() {
        dialog.cancelForView(owner);
        dialog.cancelForView(otherOwner);
        dialog.close();
        desktopDialog.close();
        wait(10);
    }

    function test_queueAndCancel() {
        var first = requestComponent.createObject(testCase);
        var second = requestComponent.createObject(testCase);
        dialog.request(first, "scope", owner);
        dialog.request(second, "scope", otherOwner);
        compare(dialog.currentRequest.permission.origin.toString(), "https://example.test");
        compare(dialog.queue.length, 1);
        dialog.cancelForView(owner);
        compare(first.denials, 1);
        tryCompare(dialog, "visible", true);
        tryCompare(dialog, "queue", []);
        dialog.finish(true);
        compare(second.grants, 1);
        compare(second.denials, 0);
        compare(fakeStore.remembered, 0);
        first.destroy();
        second.destroy();
    }

    function test_rememberedGrant() {
        var request = requestComponent.createObject(testCase);
        fakeStore.granted = true;
        dialog.request(request, "scope", owner);
        compare(request.grants, 1);
        compare(dialog.queue.length, 0);
        request.destroy();
    }

    function test_rememberChoice() {
        var request = requestComponent.createObject(testCase);
        dialog.request(request, "scope", owner);
        tryVerify(function() { return dialog.currentRequest !== null; });
        dialog.rememberChoice = true;
        dialog.finish(true);
        compare(request.grants, 1);
        compare(fakeStore.remembered, 1);
        request.destroy();
    }

    function test_revokeResetsActiveGrant() {
        var request = requestComponent.createObject(testCase);
        fakeStore.granted = true;
        dialog.request(request, "scope", owner);
        dialog.revoke("scope", request.origin, request.permissionType);
        compare(fakeStore.revoked, 1);
        compare(request.resets, 1);
        request.destroy();
    }

    function test_closeDenies() {
        var request = requestComponent.createObject(testCase);
        dialog.request(request, "scope", owner);
        dialog.close();
        tryCompare(request, "denials", 1);
        compare(request.grants, 0);
        request.destroy();
    }

    function test_desktopSourceSelection() {
        var request = mediaRequestComponent.createObject(testCase);
        desktopDialog.show(request);
        findChild(desktopDialog, "windowOption").clicked();
        compare(request.selectedWindow, 0);
        compare(request.selectedScreen, -1);
        compare(request.cancellations, 0);
        request.destroy();
    }

    function test_desktopScreenSelection() {
        var request = mediaRequestComponent.createObject(testCase);
        desktopDialog.show(request);
        var option = findChild(desktopDialog, "screenOption");
        compare(option.icon.name, "monitor-symbolic");
        option.clicked();
        compare(request.selectedScreen, 0);
        compare(request.selectedWindow, -1);
        compare(request.cancellations, 0);
        request.destroy();
    }

    function test_desktopServiceContext() {
        var request = mediaRequestComponent.createObject(testCase);
        desktopDialog.serviceName = "Discord";
        desktopDialog.workspaceName = "Personal";
        desktopDialog.pageUrl = "https://discord.com/channels/example";
        desktopDialog.show(request);
        var serviceInfo = findChild(desktopDialog, "serviceInfo");
        compare(serviceInfo.text, "Discord");
        verify(serviceInfo.font.underline);
        verify(serviceInfo.activeFocusOnTab);
        compare(findChild(desktopDialog, "workspaceInfo").text, "Personal");
        desktopDialog.close();
        request.destroy();
    }

    function test_desktopCancelAndReplacement() {
        var first = mediaRequestComponent.createObject(testCase);
        var second = mediaRequestComponent.createObject(testCase);
        desktopDialog.show(first);
        desktopDialog.show(second);
        compare(first.cancellations, 1);
        desktopDialog.close();
        tryCompare(second, "cancellations", 1);
        first.destroy();
        second.destroy();
    }

    function test_unknownDenied() {
        var request = requestComponent.createObject(testCase, {permissionType: WebEnginePermission.PermissionType.Unsupported});
        dialog.request(request, "scope", owner);
        compare(request.denials, 1);
        request.destroy();
    }
}
