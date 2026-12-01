import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kirigamiaddons.formcard as FormCard

Kirigami.ScrollablePage {
    id: root

    property var permissionBroker
    property var store: permissionStore
    property var services: configManager ? configManager.services : []
    readonly property var groups: groupGrants(store.grants)
    title: i18nc("@title", "Website Permissions")
    Kirigami.ColumnView.fillWidth: true

    function parseScope(value) {
        try {
            var scope = JSON.parse(value);
            if (Array.isArray(scope) && scope.length === 3 && scope.every(function(part) { return typeof part === "string"; }))
                return scope;
        } catch (error) {
        }
        return null;
    }

    function groupGrants(grants) {
        var groups = [];
        for (var grant of grants) {
            var group = groups.find(function(item) { return item.key === grant.profile; });
            if (!group) {
                group = {key: grant.profile, scope: parseScope(grant.profile), grants: []};
                groups.push(group);
            }
            group.grants.push(grant);
        }
        return groups;
    }

    function findService(scope) {
        if (!scope)
            return null;
        return services.find(function(item) { return item.id === scope[2] && (item.workspace || "") === scope[1]; }) || null;
    }

    function serviceName(scope) {
        if (!scope)
            return i18nc("@label", "Unknown service");
        var service = findService(scope);
        return service ? service.title : i18nc("@label", "Service unavailable");
    }

    ColumnLayout {
        width: parent.width
        spacing: Kirigami.Units.largeSpacing

        Controls.Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            text: i18nc("@info", "Review and revoke permissions you chose to remember. Reload the page to stop an existing session.")
        }

        Kirigami.PlaceholderMessage {
            Layout.fillWidth: true
            visible: root.groups.length === 0
            text: i18nc("@info:placeholder", "No remembered permissions")
        }

        Repeater {
            model: root.groups

            delegate: Kirigami.AbstractCard {
                id: card
                required property var modelData
                readonly property var service: root.findService(modelData.scope)
                Layout.fillWidth: true

                contentItem: ColumnLayout {
                    spacing: Kirigami.Units.smallSpacing

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Kirigami.Units.smallSpacing

                        Item {
                            id: serviceIcon
                            Layout.preferredWidth: Kirigami.Units.iconSizes.medium
                            Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                            readonly property var service: card.service
                            readonly property string image: service ? (service.image || "") : ""
                            readonly property string serviceUrl: service ? (service.url || "") : ""
                            readonly property bool useFavicon: service ? !!service.useFavicon : false
                            readonly property int faviconSource: service && service.faviconSource !== undefined ? service.faviconSource : -1
                            readonly property bool imageIsUrl: /^(https?:\/\/|file:\/\/|qrc:\/)/.test(image)
                            property string cachedUrl: ""

                            function updateImage() {
                                cachedUrl = "";
                                if (typeof faviconCache === "undefined" || !faviconCache)
                                    return;
                                if (useFavicon && serviceUrl) {
                                    if (faviconSource >= 0) {
                                        cachedUrl = faviconCache.getFaviconForSource(serviceUrl, faviconSource);
                                        if (!cachedUrl)
                                            faviconCache.fetchFaviconFromSource(serviceUrl, faviconSource);
                                    } else {
                                        cachedUrl = faviconCache.getFavicon(serviceUrl, true);
                                    }
                                } else if (imageIsUrl) {
                                    cachedUrl = faviconCache.getImageUrl(image);
                                }
                            }
                            Component.onCompleted: updateImage()
                            onServiceChanged: updateImage()

                            Connections {
                                target: typeof faviconCache !== "undefined" ? faviconCache : null
                                function onFaviconReady(url, path) {
                                    if (serviceIcon.useFavicon && serviceIcon.faviconSource < 0 && serviceIcon.serviceUrl === url)
                                        serviceIcon.cachedUrl = path;
                                }
                                function onFaviconSourceReady(url, source, path) {
                                    if (serviceIcon.useFavicon && serviceIcon.serviceUrl === url && serviceIcon.faviconSource === source)
                                        serviceIcon.cachedUrl = path;
                                }
                                function onImageReady(url, path) {
                                    if (!serviceIcon.useFavicon && serviceIcon.image === url)
                                        serviceIcon.cachedUrl = path;
                                }
                            }
                            Image {
                                id: cachedImage
                                anchors.fill: parent
                                source: serviceIcon.cachedUrl
                                visible: status === Image.Ready
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                            }
                            Kirigami.Icon {
                                anchors.fill: parent
                                visible: cachedImage.status !== Image.Ready
                                source: !serviceIcon.useFavicon && serviceIcon.image && !serviceIcon.imageIsUrl ? serviceIcon.image : "internet-web-browser-symbolic"
                                fallback: "internet-web-browser-symbolic"
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Controls.Label {
                                Layout.fillWidth: true
                                text: root.serviceName(card.modelData.scope)
                                font.bold: true
                                wrapMode: Text.Wrap
                            }
                            Controls.Label {
                                Layout.fillWidth: true
                                visible: card.modelData.scope !== null
                                text: card.modelData.scope ? i18nc("@label", "Workspace: %1", card.modelData.scope[1]) : ""
                                color: Kirigami.Theme.disabledTextColor
                                wrapMode: Text.Wrap
                            }
                        }
                    }
                    Kirigami.Separator {
                        Layout.fillWidth: true
                    }

                    Repeater {
                        model: card.modelData.grants

                        delegate: RowLayout {
                            required property var modelData
                            Layout.fillWidth: true

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                Controls.Label {
                                    Layout.fillWidth: true
                                    text: root.permissionBroker.permissionName(modelData.type)
                                    wrapMode: Text.Wrap
                                }
                                Controls.Label {
                                    Layout.fillWidth: true
                                    text: modelData.origin
                                    wrapMode: Text.WrapAnywhere
                                    color: Kirigami.Theme.disabledTextColor
                                }
                            }
                            Controls.Button {
                                objectName: "revokePermission"
                                text: i18nc("@action:button", "Revoke")
                                Accessible.name: i18nc("@action:button", "Revoke %1 for %2", root.permissionBroker.permissionName(modelData.type), modelData.origin)
                                onClicked: root.permissionBroker.revoke(modelData.profile, modelData.origin, modelData.type)
                            }
                        }
                    }

                    FormCard.FormDelegateCollapsible {
                        id: details
                        objectName: "technicalDetails"
                        text: i18nc("@action:button", "Technical details")

                        FormCard.FormTextDelegate {
                            text: card.modelData.scope
                                ? i18nc("@info", "Profile: %1\nService ID: %2", card.modelData.scope[0], card.modelData.scope[2])
                                : i18nc("@info", "Unrecognized permission scope: %1", card.modelData.key)
                        }
                    }
                }
            }
        }
    }
}
