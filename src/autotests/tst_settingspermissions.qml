import QtQuick
import QtTest
import "../qml/settings" as Settings

TestCase {
    name: "SettingsPermissions"
    when: windowShown
    visible: true
    width: 600
    height: 600

    function i18nc(context, text, first, second) {
        return text.replace("%1", first).replace("%2", second);
    }

    QtObject {
        id: store
        property var grants: []
    }

    QtObject {
        id: broker
        property var lastRevocation: null
        function permissionName(type) { return "Permission " + type; }
        function revoke(profile, origin, type) { lastRevocation = {profile: profile, origin: origin, type: type}; }
    }

    Settings.SettingsPermissions {
        id: page
        width: 600
        height: 600
        store: store
        permissionBroker: broker
        services: [{id: "a", title: "WhatsApp", workspace: "Personal"}, {id: "b", title: "Discord", workspace: "Personal"}]
    }

    function test_grouping() {
        var a = JSON.stringify(["shared", "Personal", "a"]);
        var b = JSON.stringify(["shared", "Personal", "b"]);
        var groups = page.groupGrants([
            {profile: a, origin: "https://one.test", type: 1},
            {profile: b, origin: "https://two.test", type: 1},
            {profile: a, origin: "https://third-party.test", type: 2}
        ]);
        compare(groups.length, 2);
        compare(groups[0].grants.length, 2);
        compare(groups[0].grants[1].origin, "https://third-party.test");
        compare(page.serviceName(groups[0].scope), "WhatsApp");
        compare(page.serviceName(groups[1].scope), "Discord");
    }

    function test_missingAndInvalidScope() {
        var groups = page.groupGrants([{profile: "invalid", origin: "https://one.test", type: 1}]);
        compare(groups.length, 1);
        compare(groups[0].scope, null);
        compare(page.serviceName(groups[0].scope), "Unknown service");
        compare(page.serviceName(["shared", "Old workspace", "a"]), "Service unavailable");
    }

    function test_revokeAction() {
        var scope = JSON.stringify(["shared", "Personal", "a"]);
        store.grants = [{profile: scope, origin: "https://one.test", type: 1}];
        tryVerify(function() { return findChild(page, "revokePermission") !== null; });
        var button = findChild(page, "revokePermission");
        button.clicked();
        compare(broker.lastRevocation.profile, scope);
        compare(broker.lastRevocation.origin, "https://one.test");
        compare(broker.lastRevocation.type, 1);
        var details = findChild(page, "technicalDetails");
        verify(details !== null);
        verify(details.visible);
        compare(details.text, "Profile: shared\nService ID: a");
        store.grants = [];
    }
}
