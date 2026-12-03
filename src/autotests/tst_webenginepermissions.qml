import QtQuick
import QtTest
import QtWebEngine
import "../qml/dialogs" as Dialogs

TestCase {
    id: testCase
    name: "WebEnginePermissions"
    when: windowShown
    width: 800
    height: 600
    property string notificationState: "unknown"
    property string requestResult: "pending"
    property int requestCount: 0
    property string mediaResult: "pending"

    function i18n(text) { return text; }
    function i18nc(context, text) { return text; }

    QtObject {
        id: fakeStore
        property int remembered: 0
        property bool granted: false
        function isGranted(scope, origin, type) { return granted; }
        function remember(scope, origin, type) { remembered++; granted = true; }
        function revoke(scope, origin, type) { granted = false; }
        function sameOrigin(first, second) { return first.toString() === second.toString(); }
    }

    WebEngineProfile {
        id: testProfile
        storageName: "unify-permission-test"
        offTheRecord: false
        persistentPermissionsPolicy: WebEngineProfile.PersistentPermissionsPolicy.AskEveryTime
    }

    WebEngineView {
        id: webView
        width: 640
        height: 480
        profile: testProfile
        url: "http://127.0.0.1:18731/"
        onPermissionRequested: function(permission) {
            testCase.requestCount++;
            dialog.request(permission, "test-profile", webView);
        }
        onLoadingChanged: function(request) {
            if (request.status === WebEngineView.LoadStartedStatus)
                dialog.cancelForView(webView);
        }
    }

    WebEngineView {
        id: otherWebView
        width: 640
        height: 480
        profile: testProfile
        url: "http://127.0.0.1:18731/"
        onPermissionRequested: function(permission) {
            dialog.request(permission, "other-service", otherWebView);
        }
    }

    Dialogs.PermissionDialog {
        id: dialog
        store: fakeStore
    }

    function test_oneTimePermissionAfterReload() {
        tryCompare(webView, "loading", false, 15000);
        compare(webView.title, "Permission fixture");
        webView.runJavaScript("window.permissionResult = 'pending'; Notification.requestPermission().then(result => window.permissionResult = result)");
        tryVerify(function() { return dialog.currentRequest !== null; }, 15000);
        compare(dialog.currentRequest.permission.origin.toString(), "http://127.0.0.1:18731/");
        verify(dialog.currentRequest.permission.isPersistent(dialog.currentRequest.permission.permissionType));
        dialog.finish(true);
        webView.runJavaScript("window.permissionResult", function(result) { testCase.requestResult = result; });
        tryCompare(testCase, "requestResult", "granted", 15000);
        compare(fakeStore.remembered, 0);
        webView.runJavaScript("Notification.permission", function(result) { testCase.notificationState = result; });
        tryVerify(function() { return testCase.notificationState !== "unknown"; }, 15000);
        compare(testCase.notificationState, "granted");
        tryCompare(otherWebView, "loading", false, 15000);
        testCase.notificationState = "unknown";
        otherWebView.runJavaScript("Notification.permission", function(result) { testCase.notificationState = result; });
        tryVerify(function() { return testCase.notificationState !== "unknown"; }, 15000);
        compare(testCase.notificationState, "default");
        otherWebView.runJavaScript("Notification.requestPermission()");
        tryVerify(function() { return dialog.currentRequest !== null; }, 5000);
        compare(dialog.currentRequest.owner, otherWebView);
        dialog.finish(false);
        testCase.notificationState = "unknown";
        webView.reload();
        tryCompare(webView, "loading", true, 15000);
        tryCompare(webView, "loading", false, 15000);
        webView.runJavaScript("Notification.permission", function(result) { testCase.notificationState = result; });
        tryVerify(function() { return testCase.notificationState !== "unknown"; }, 15000);
        compare(testCase.notificationState, "default");
        webView.runJavaScript("Notification.requestPermission()");
        tryVerify(function() { return dialog.currentRequest !== null; }, 15000);
        dialog.finish(false);
        webView.runJavaScript("Notification.requestPermission()");
        tryVerify(function() { return dialog.currentRequest !== null; }, 15000);
        dialog.rememberChoice = true;
        dialog.finish(true);
        compare(fakeStore.remembered, 1);
        webView.reload();
        tryCompare(webView, "loading", true, 15000);
        tryCompare(webView, "loading", false, 15000);
        webView.runJavaScript("Notification.requestPermission()");
        tryVerify(function() { return testCase.requestCount >= 4; }, 15000);
        verify(dialog.currentRequest === null);
        dialog.revoke("test-profile", "http://127.0.0.1:18731/", WebEnginePermission.PermissionType.Notifications);
        verify(!fakeStore.granted);
        testCase.notificationState = "unknown";
        webView.runJavaScript("Notification.permission", function(result) { testCase.notificationState = result; });
        tryCompare(testCase, "notificationState", "default", 15000);
        webView.runJavaScript("window.mediaResult = 'pending'; navigator.mediaDevices.getUserMedia({audio: true, video: true}).then(stream => { window.mediaResult = 'granted'; stream.getTracks().forEach(track => track.stop()); }).catch(error => window.mediaResult = error.name)");
        tryVerify(function() { return dialog.currentRequest !== null; }, 15000);
        compare(dialog.currentRequest.permission.permissionType, WebEnginePermission.PermissionType.MediaAudioVideoCapture);
        verify(!dialog.currentRequest.permission.isPersistent(dialog.currentRequest.permission.permissionType));
        dialog.finish(true);
        wait(500);
        webView.runJavaScript("window.mediaResult", function(result) { testCase.mediaResult = result; });
        tryCompare(testCase, "mediaResult", "granted", 15000);
        otherWebView.runJavaScript("navigator.mediaDevices.getUserMedia({audio: true, video: true}).then(stream => stream.getTracks().forEach(track => track.stop())).catch(() => {})");
        tryVerify(function() { return dialog.currentRequest !== null; }, 5000);
        compare(dialog.currentRequest.owner, otherWebView);
        dialog.finish(false);
        webView.reload();
        tryCompare(webView, "loading", true, 15000);
        tryCompare(webView, "loading", false, 15000);
        webView.runJavaScript("window.mediaResult = 'pending'; navigator.mediaDevices.getUserMedia({audio: true, video: true}).then(stream => { window.mediaResult = 'granted'; stream.getTracks().forEach(track => track.stop()); }).catch(error => window.mediaResult = error.name)");
        wait(500);
        webView.runJavaScript("window.mediaResult", function(result) { testCase.mediaResult = result; });
        wait(100);
        compare(testCase.mediaResult, "pending");
        tryVerify(function() { return dialog.currentRequest !== null; }, 15000);
        dialog.finish(false);
    }
}
