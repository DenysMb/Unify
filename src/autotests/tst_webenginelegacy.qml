import QtQuick
import QtTest
import QtWebEngine

TestCase {
    id: testCase
    name: "WebEngineLegacyGrant"
    when: windowShown
    width: 800
    height: 600
    property int requests: 0
    property string result: "pending"

    WebEngineProfile {
        id: profile
        storageName: "unify-permission-test"
        offTheRecord: false
        persistentPermissionsPolicy: WebEngineProfile.PersistentPermissionsPolicy.StoreOnDisk
    }

    WebEngineView {
        id: webView
        width: 640
        height: 480
        profile: profile
        url: "http://127.0.0.1:18731/"
        onPermissionRequested: function(permission) {
            testCase.requests++;
            permission.grant();
        }
    }

    function test_storeLegacyGrant() {
        tryCompare(webView, "loading", false, 15000);
        compare(webView.title, "Permission fixture");
        webView.runJavaScript("window.permissionResult = 'pending'; Notification.requestPermission().then(result => window.permissionResult = result)");
        tryCompare(testCase, "requests", 1, 15000);
        webView.runJavaScript("window.permissionResult", function(value) { testCase.result = value; });
        tryCompare(testCase, "result", "granted", 15000);
    }
}
