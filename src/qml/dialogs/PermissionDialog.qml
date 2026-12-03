import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import QtWebEngine

Kirigami.Dialog {
    id: root

    property var store: permissionStore
    property var queue: []
    property var activeGrants: []
    property var currentRequest: null
    property alias rememberChoice: remember.checked

    title: i18nc("@title:window", "Permission Request")
    padding: Kirigami.Units.largeSpacing
    preferredWidth: Kirigami.Units.gridUnit * 25

    function permissionName(type) {
        switch (type) {
        case WebEnginePermission.PermissionType.Geolocation: return i18n("Location");
        case WebEnginePermission.PermissionType.MediaAudioCapture: return i18n("Microphone");
        case WebEnginePermission.PermissionType.MediaVideoCapture: return i18n("Camera");
        case WebEnginePermission.PermissionType.MediaAudioVideoCapture: return i18n("Microphone and camera");
        case WebEnginePermission.PermissionType.Notifications: return i18n("Notifications");
        case WebEnginePermission.PermissionType.DesktopVideoCapture: return i18n("Screen or window");
        case WebEnginePermission.PermissionType.DesktopAudioVideoCapture: return i18n("Screen or window and audio");
        case WebEnginePermission.PermissionType.MouseLock: return i18n("Mouse pointer lock");
        case WebEnginePermission.PermissionType.ClipboardReadWrite: return i18n("Clipboard");
        case WebEnginePermission.PermissionType.LocalFontsAccess: return i18n("Local fonts");
        default: return "";
        }
    }

    function request(permission, scope, owner) {
        if (!permission.isValid || !scope || !permissionName(permission.permissionType)) {
            permission.deny();
            return;
        }
        if (root.store.isGranted(scope, permission.origin, permission.permissionType)) {
            grant({permission: permission, profile: scope, owner: owner});
            return;
        }
        var next = queue.slice();
        next.push({permission: permission, profile: scope, owner: owner});
        queue = next;
        showNext();
    }

    function showNext() {
        if (currentRequest || visible || queue.length === 0)
            return;
        var next = queue.slice();
        currentRequest = next.shift();
        queue = next;
        if (!currentRequest.owner || !currentRequest.permission.isValid) {
            currentRequest = null;
            Qt.callLater(showNext);
            return;
        }
        var window = currentRequest.owner.Window.window;
        if (!window) {
            finish(false);
            return;
        }
        parent = window.contentItem;
        remember.checked = false;
        open();
    }

    function grant(item) {
        item.permission.grant();
        var active = activeGrants.slice();
        active.push(item);
        activeGrants = active;
    }

    function finish(allow) {
        var item = currentRequest;
        currentRequest = null;
        if (item && item.permission.isValid) {
            if (allow) {
                if (remember.checked)
                    root.store.remember(item.profile, item.permission.origin, item.permission.permissionType);
                grant(item);
            } else {
                item.permission.deny();
                if (item.permission.isPersistent(item.permission.permissionType))
                    item.permission.reset();
            }
        }
        close();
        Qt.callLater(showNext);
    }

    function revoke(scope, origin, type) {
        root.store.revoke(scope, origin, type);
        var retained = [];
        for (var item of activeGrants) {
            if (item.profile === scope && item.permission.permissionType === type && root.store.sameOrigin(item.permission.origin, origin)) {
                if (item.permission.isValid)
                    item.permission.reset();
            } else {
                retained.push(item);
            }
        }
        activeGrants = retained;
    }

    function cancelForView(owner) {
        var retainedGrants = [];
        for (var grantItem of activeGrants) {
            if (grantItem.owner === owner) {
                if (grantItem.permission.isValid)
                    grantItem.permission.reset();
            } else {
                retainedGrants.push(grantItem);
            }
        }
        activeGrants = retainedGrants;
        var retained = [];
        for (var item of queue) {
            if (item.owner === owner) {
                if (item.permission.isValid)
                    item.permission.deny();
            } else {
                retained.push(item);
            }
        }
        queue = retained;
        if (currentRequest && currentRequest.owner === owner)
            finish(false);
    }

    onClosed: {
        if (currentRequest)
            finish(false);
        else
            Qt.callLater(showNext);
    }

    ColumnLayout {
        Controls.Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: root.currentRequest ? i18n("Allow %1 to use %2?", root.currentRequest.permission.origin.toString(), root.permissionName(root.currentRequest.permission.permissionType)) : ""
        }
        Controls.Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: root.currentRequest && root.currentRequest.owner ? i18n("Page: %1", root.currentRequest.owner.url.toString()) : ""
        }
        Controls.CheckBox {
            id: remember
            text: i18nc("@option:check", "Remember this permission")
        }
        RowLayout {
            Layout.alignment: Qt.AlignRight
            Controls.Button {
                text: i18nc("@action:button", "Deny")
                onClicked: root.finish(false)
            }
            Controls.Button {
                text: i18nc("@action:button", "Allow")
                onClicked: root.finish(true)
            }
        }
    }
}
