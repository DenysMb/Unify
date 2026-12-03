import QtQuick
import QtTest
import QtWebEngine

TestCase {
    id: testCase
    name: "WebEngineLegacyPersistence"
    when: windowShown
    width: 800
    height: 600
    property string notificationState: "unknown"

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
    }

    function test_legacyGrantPersisted() {
        tryCompare(webView, "loading", false, 15000);
        compare(webView.title, "Permission fixture");
        webView.runJavaScript("Notification.permission", function(value) { testCase.notificationState = value; });
        tryCompare(testCase, "notificationState", "granted", 15000);
    }
}
