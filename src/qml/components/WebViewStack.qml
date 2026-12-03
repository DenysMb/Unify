import QtQuick
import QtQuick.Layouts
import QtWebEngine
import "SpellCheck.js" as SpellCheck

import "./" as Components
import org.kde.kirigami as Kirigami

Item {
    id: root

    // Public API
    property var services: [] // array of { id, title, url }
    property var disabledServices: ({})
    property var mutedServices: ({})
    property var serviceTabs: ({})
    property bool globalMute: false
    // Number of services visible in the current workspace (for empty state logic)
    property int filteredCount: 0
    // Current workspace name (for customizing empty state message)
    property string currentWorkspace: ""
    // Profile provided by Main.qml (persistent)
    property WebEngineProfile webProfile
    property var permissionBroker
    // Callback to update badge from title
    property var onTitleUpdated: null
    // Callback to update badge from content (querySelector)
    property var notificationCountCallback: null
    // Workspace isolated storage info (provided by Main.qml)
    property var workspaceIsolatedStorage: ({})
    // Shared WebChannel carrying the TLS proxy bridge (provided by Main.qml)
    property var sharedWebChannel
    // Callback to handle WebEngineProfile.downloadRequested for isolated profiles
    // (Main.qml's persistent profile handles its own downloads directly; isolated
    // profiles created below have no dialog of their own, so they route here)
    property var downloadRequestedCallback: null

    // Signal to propagate service URL update requests
    signal updateServiceUrlRequested(string serviceId, string newUrl)

    // Signal to propagate fullscreen requests to main window
    signal fullscreenRequested(var webEngineView, bool toggleOn)

    // Signal to propagate zoom factor changes
    signal serviceZoomFactorChanged(string serviceId, real zoomFactor)

    // Signal to propagate tab changes for persistence
    signal tabsUpdated(string serviceId, var tabs)

    // Signal to propagate notification count from content extraction
    signal notificationCountUpdated(string serviceId, int count)

    // Internal properties
    property string currentServiceId: ""
    property var webViewCache: ({}) // serviceId -> WebView component instance
    property var isolatedProfiles: ({}) // serviceId -> WebEngineProfile for isolated services
    property var workspaceProfiles: ({}) // workspaceName -> WebEngineProfile for isolated workspaces
    property bool isInitialized: false

    // Track which services are currently playing audio
    property var audibleServices: ({})

    // Track media metadata for services playing audio
    property var mediaMetadata: ({})

    // Signal when media metadata for a specific service changes
    signal serviceMediaMetadataUpdated(string serviceId, var metadata)

    // Expose currentIndex property to allow external control
    property alias currentIndex: stackLayout.currentIndex

    function isDisabled(id) {
        return disabledServices && disabledServices.hasOwnProperty(id);
    }

    // Update all webviews when disabledServices changes
    onDisabledServicesChanged: {
        for (var serviceId in webViewCache) {
            if (webViewCache.hasOwnProperty(serviceId)) {
                var view = webViewCache[serviceId];
                if (view) {
                    view.isServiceDisabled = isDisabled(serviceId);
                }
            }
        }
    }

    // Update all webviews when mutedServices changes
    onMutedServicesChanged: {
        for (var serviceId in webViewCache) {
            if (webViewCache.hasOwnProperty(serviceId)) {
                var view = webViewCache[serviceId];
                if (view) {
                    view.isMuted = mutedServices && mutedServices.hasOwnProperty(serviceId);
                }
            }
        }
    }

    // Update all webviews when globalMute changes
    onGlobalMuteChanged: {
        for (var serviceId in webViewCache) {
            if (webViewCache.hasOwnProperty(serviceId)) {
                var view = webViewCache[serviceId];
                if (view) {
                    view.globalMute = root.globalMute;
                }
            }
        }
    }

    // Helper function to find the actual index of a child in the StackLayout
    function findChildIndex(item) {
        var children = stackLayout.children;
        for (var i = 0; i < children.length; i++) {
            if (children[i] === item) {
                return i;
            }
        }
        return -1;
    }

    function setCurrentByServiceId(serviceId) {
        root.currentServiceId = serviceId;

        // Show empty state if no services in workspace or serviceId is empty
        if (filteredCount === 0 || !serviceId || serviceId === "") {
            stackLayout.currentIndex = 0;
            return;
        }

        // Switch to the view (all services are pre-loaded, so it should always exist)
        if (webViewCache[serviceId]) {
            // Find the actual index in the StackLayout (may differ from stackIndex after reparenting)
            var actualIndex = findChildIndex(webViewCache[serviceId]);
            if (actualIndex >= 0) {
                stackLayout.currentIndex = actualIndex;
            } else {
                // Fallback to stored stackIndex if item not found (shouldn't happen)
                stackLayout.currentIndex = webViewCache[serviceId].stackIndex;
            }
        } else {
            // This shouldn't happen with pre-loading, but keep as fallback
            console.warn("Service not pre-loaded:", serviceId, "- creating now");
            createWebViewForService(serviceId);
            if (webViewCache[serviceId]) {
                var idx = findChildIndex(webViewCache[serviceId]);
                stackLayout.currentIndex = idx >= 0 ? idx : webViewCache[serviceId].stackIndex;
            } else {
                stackLayout.currentIndex = 0;
            }
        }
    }

    function refreshCurrent() {
        if (webViewCache[currentServiceId]) {
            var wv = webViewCache[currentServiceId];
            if (wv.contents && wv.contents.reload) {
                wv.contents.reload();
            }
        }
    }

    function recreateService(serviceId) {
        var oldService = webViewCache[serviceId];
        if (oldService) {
            oldService.destroy();
            delete webViewCache[serviceId];
        }

        var profiles = root.isolatedProfiles;
        if (profiles[serviceId]) {
            delete profiles[serviceId];
        }
        root.isolatedProfiles = profiles;

        createWebViewForService(serviceId);
        setCurrentByServiceId(serviceId);
    }

    function refreshByServiceId(serviceId) {
        if (webViewCache[serviceId]) {
            var wv = webViewCache[serviceId];
            if (wv.contents && wv.contents.refreshCurrent) {
                wv.contents.refreshCurrent();
            }
        }
    }

    function getWebViewByServiceId(serviceId) {
        if (webViewCache[serviceId]) {
            return webViewCache[serviceId].contents;
        }
        return null;
    }

    // Get the ServiceWebView container (not just WebEngineView contents)
    function getServiceWebViewByServiceId(serviceId) {
        if (webViewCache[serviceId]) {
            return webViewCache[serviceId];
        }
        return null;
    }

    function getCurrentWebView() {
        if (currentServiceId && webViewCache[currentServiceId]) {
            return webViewCache[currentServiceId];
        }
        return null;
    }

    // Set zoom factor for a specific service
    function setZoomFactor(serviceId, zoomFactor) {
        if (webViewCache[serviceId]) {
            webViewCache[serviceId].zoomFactor = zoomFactor;
        }
    }

    // Get zoom factor for a specific service
    function getZoomFactor(serviceId) {
        if (webViewCache[serviceId]) {
            return webViewCache[serviceId].zoomFactor;
        }
        return 1.0;
    }

    // Detach a ServiceWebView from the stack (for reparenting to external window)
    // Returns the ServiceWebView instance that was detached
    function detachWebView(serviceId) {
        if (!webViewCache[serviceId]) {
            console.warn("Cannot detach: WebView not found for service:", serviceId);
            return null;
        }

        var serviceWebView = webViewCache[serviceId];

        console.log("Detaching WebView for service:", serviceId, "from stack index:", serviceWebView.stackIndex);

        // Return the ServiceWebView - caller will reparent it
        return serviceWebView;
    }

    // Reattach a previously detached ServiceWebView back to the stack
    function reattachWebView(serviceId, serviceWebView) {
        if (!serviceWebView) {
            console.warn("Cannot reattach: ServiceWebView is null");
            return false;
        }

        // Clear any anchors set by the detached window before reparenting
        serviceWebView.anchors.fill = undefined;
        serviceWebView.anchors.top = undefined;
        serviceWebView.anchors.bottom = undefined;
        serviceWebView.anchors.left = undefined;
        serviceWebView.anchors.right = undefined;

        // Reparent back to the stack layout
        // StackLayout manages child sizes automatically, so we don't need anchors
        serviceWebView.parent = stackLayout;

        // Reset z to default (StackLayout manages visibility, not z-order)
        serviceWebView.z = 0;

        // StackLayout controls visibility of its children based on currentIndex
        // We need to explicitly set visible to false so StackLayout can manage it
        // The current view's visibility will be set to true by StackLayout
        serviceWebView.visible = false;

        // Force StackLayout to re-evaluate its layout by toggling currentIndex
        var currentIdx = stackLayout.currentIndex;
        stackLayout.currentIndex = -1;
        stackLayout.currentIndex = currentIdx;

        console.log("Reattached WebView for service:", serviceId, "- StackLayout refreshed");
        return true;
    }

    function getOrCreateIsolatedProfile(serviceId, userAgent) {
        // Check if we already have an isolated profile for this service
        if (isolatedProfiles[serviceId]) {
            console.log("Reusing existing isolated profile for:", serviceId);
            // Update user agent if it changed
            if (userAgent && isolatedProfiles[serviceId].httpUserAgent !== userAgent) {
                isolatedProfiles[serviceId].httpUserAgent = userAgent;
                console.log("Updated user agent for isolated profile:", serviceId);
            }
            return isolatedProfiles[serviceId];
        }

        console.log("Creating NEW isolated profile for service:", serviceId);

        // Create a new isolated profile for this service
        // Note: storageName MUST be set at creation time and cannot be changed later
        var profile = isolatedProfileComponent.createObject(root, {
            "storageName": "unify-isolated-" + serviceId,
            "httpUserAgent": userAgent || ""
        });

        if (profile) {
            var profiles = root.isolatedProfiles;
            profiles[serviceId] = profile;
            root.isolatedProfiles = profiles;
            console.log("Created isolated profile for service:", serviceId, "storageName:", profile.storageName, "offTheRecord:", profile.offTheRecord);
        } else {
            console.error("Failed to create isolated profile component for:", serviceId);
        }

        return profile;
    }

    function getOrCreateWorkspaceProfile(workspaceName, userAgent) {
        // Check if we already have an isolated profile for this workspace
        if (workspaceProfiles[workspaceName]) {
            console.log("Reusing existing workspace profile for:", workspaceName);
            // Update user agent if it changed
            if (userAgent && workspaceProfiles[workspaceName].httpUserAgent !== userAgent) {
                workspaceProfiles[workspaceName].httpUserAgent = userAgent;
                console.log("Updated user agent for workspace profile:", workspaceName);
            }
            return workspaceProfiles[workspaceName];
        }

        console.log("Creating NEW workspace isolated profile for:", workspaceName);

        // Create a new isolated profile for this workspace
        // Note: storageName MUST be set at creation time and cannot be changed later
        // Use a sanitized workspace name for the storage path
        var sanitizedName = workspaceName.replace(/[^a-zA-Z0-9_-]/g, "_").toLowerCase();
        var profile = isolatedProfileComponent.createObject(root, {
            "storageName": "unify-workspace-" + sanitizedName,
            "httpUserAgent": userAgent || ""
        });

        if (profile) {
            var profiles = root.workspaceProfiles;
            profiles[workspaceName] = profile;
            root.workspaceProfiles = profiles;
            console.log("Created workspace profile for:", workspaceName, "storageName:", profile.storageName, "offTheRecord:", profile.offTheRecord);
        } else {
            console.error("Failed to create workspace profile component for:", workspaceName);
        }

        return profile;
    }

    // Helper to check if a workspace has isolated storage
    function isWorkspaceIsolated(workspaceName) {
        return workspaceIsolatedStorage && workspaceIsolatedStorage.hasOwnProperty(workspaceName) && workspaceIsolatedStorage[workspaceName] === true;
    }

    function createWebViewForService(serviceId) {
        // Don't create if profile is not ready
        if (!root.webProfile) {
            console.warn("WebProfile not ready, delaying service creation:", serviceId);
            return;
        }

        // Find service data
        var serviceData = null;
        for (var i = 0; i < services.length; i++) {
            if (services[i].id === serviceId) {
                serviceData = services[i];
                break;
            }
        }

        if (!serviceData) {
            console.warn("Cannot create WebView for unknown service:", serviceId);
            return;
        }

        // Don't recreate if already exists
        if (webViewCache[serviceId]) {
            return;
        }

        // Create the component
        var component = Qt.createComponent("ServiceWebView.qml");
        if (component.status !== Component.Ready) {
            console.error("Error loading ServiceWebView component:", component.errorString());
            return;
        }

        // Calculate next stack index (empty state is 0, views start at 1)
        var nextIndex = Object.keys(webViewCache).length + 1;

        // Create the instance with delayed URL loading for disabled services
        var initialUrl = root.isDisabled(serviceData.id) ? "about:blank" : serviceData.url;

        // Determine which profile to use based on priority:
        // 1. Service-level isolated profile (highest priority)
        // 2. Service with custom User-Agent (auto-isolated)
        // 3. Workspace-level isolated profile
        // 4. Shared profile (default)
        var profileToUse = root.webProfile;
        var userAgent = (serviceData.userAgent && serviceData.userAgent !== "") ? serviceData.userAgent : root.webProfile.httpUserAgent;
        var isolationType = "shared";
        
        if (serviceData.isolatedProfile || (serviceData.userAgent && serviceData.userAgent !== "")) {
            // Service-level isolation (explicit or auto for custom UA)
            profileToUse = getOrCreateIsolatedProfile(serviceData.id, userAgent);
            isolationType = serviceData.isolatedProfile ? "service-isolated" : "service-isolated:auto-ua";
            if (!profileToUse) {
                console.error("Failed to create isolated profile for service:", serviceId);
                profileToUse = root.webProfile; // Fallback to shared profile
                isolationType = "shared";
            }
        } else if (serviceData.workspace && isWorkspaceIsolated(serviceData.workspace)) {
            // Workspace-level isolation
            profileToUse = getOrCreateWorkspaceProfile(serviceData.workspace, userAgent);
            isolationType = "workspace-isolated:" + serviceData.workspace;
            if (!profileToUse) {
                console.error("Failed to create workspace profile for:", serviceData.workspace);
                profileToUse = root.webProfile; // Fallback to shared profile
                isolationType = "shared";
            }
        }

        var instance = component.createObject(stackLayout, {
            "serviceTitle": serviceData.title,
            "serviceId": serviceData.id,
            "initialUrl": initialUrl,
            "configuredUrl": serviceData.url,
            "webProfile": profileToUse,
            "permissionBroker": root.permissionBroker,
            "permissionScope": JSON.stringify([profileToUse.storageName, serviceData.workspace || "", serviceData.id]),
            "sharedWebChannel": root.sharedWebChannel,
            "isServiceDisabled": root.isDisabled(serviceData.id),
            "isMuted": root.mutedServices && root.mutedServices.hasOwnProperty(serviceData.id),
            "globalMute": root.globalMute,
            "onTitleUpdated": root.onTitleUpdated,
            "notificationCountCallback": root.notificationCountCallback,
            "querySelector": serviceData.querySelector || "",
            "stackIndex": nextIndex,
            "zoomFactor": serviceData.zoomFactor || 1.0,
            "restoredTabs": root.serviceTabs && root.serviceTabs[serviceData.id] ? root.serviceTabs[serviceData.id] : []
        });

        if (!instance) {
            console.error("Failed to create ServiceWebView instance");
            return;
        }



        // Connect the updateServiceUrlRequested signal
        instance.updateServiceUrlRequested.connect(function (svcId, newUrl) {
            root.updateServiceUrlRequested(svcId, newUrl);
        });

        // Connect the fullscreen request signal
        instance.fullscreenRequested.connect(function (webEngineView, toggleOn) {
            root.fullscreenRequested(webEngineView, toggleOn);
        });

        // Connect the zoom factor change signal
        instance.zoomFactorUpdated.connect(function (svcId, zoomFactor) {
            root.serviceZoomFactorChanged(svcId, zoomFactor);
        });

        // Monitor audio playback state changes
        instance.audioStateChanged.connect(function (svcId, isPlaying) {
            // Create a new object to ensure QML property change is detected
            var audible = Object.assign({}, root.audibleServices);
            if (isPlaying) {
                audible[svcId] = true;
            } else {
                delete audible[svcId];
            }
            root.audibleServices = audible;
            console.log("🔊 Updated audibleServices:", JSON.stringify(root.audibleServices));
        });

        // Monitor media metadata changes
        instance.mediaMetadataChanged.connect(function (svcId, metadata) {
            var meta = Object.assign({}, root.mediaMetadata);
            if (metadata) {
                meta[svcId] = metadata;
            } else {
                delete meta[svcId];
            }
            root.mediaMetadata = meta;
            root.serviceMediaMetadataUpdated(svcId, metadata);
            console.log("🎵 Updated mediaMetadata:", JSON.stringify(root.mediaMetadata));
        });

        // Monitor tab changes for persistence
        instance.serviceTabsUpdated.connect(function (svcId, tabs) {
            root.tabsUpdated(svcId, tabs);
        });

        // Monitor notification count from content extraction
        instance.notificationCountFromContent.connect(function (svcId, count) {
            root.notificationCountUpdated(svcId, count);
            // Also call the callback directly
            if (root.notificationCountCallback && typeof root.notificationCountCallback === "function") {
                root.notificationCountCallback(svcId, count);
            }
        });

        // Store in cache
        var cache = root.webViewCache;
        cache[serviceId] = instance;
        root.webViewCache = cache;

        console.log("Created WebView for service:", serviceId, "at index:", nextIndex, "(" + isolationType + ")");
    }

    function updateWebViewForService(serviceId, serviceData) {
        var view = webViewCache[serviceId];
        if (!view) {
            return;
        }

        // Ensure serviceData has required properties
        if (!serviceData || !serviceData.url) {
            console.warn("Invalid serviceData for:", serviceId);
            return;
        }

        // Update properties
        view.serviceTitle = serviceData.title;
        view.isServiceDisabled = root.isDisabled(serviceData.id);

        // Only reload the WebView if the configured URL changed
        var newUrl = root.isDisabled(serviceData.id) ? "about:blank" : serviceData.url;
        var currentConfiguredUrl = view.configuredUrl ? view.configuredUrl.toString() : "";
        if (currentConfiguredUrl !== serviceData.url) {
            view.configuredUrl = serviceData.url;
            if (view.contents) {
                view.contents.url = newUrl;
                console.log("URL changed for service:", serviceId, "reloading to:", newUrl);
            }
        }
    }

    function destroyWebViewForService(serviceId) {
        if (webViewCache[serviceId]) {
            webViewCache[serviceId].destroy();
            var cache = root.webViewCache;
            delete cache[serviceId];
            root.webViewCache = cache;
            console.log("Destroyed WebView for service:", serviceId);
        }

        // Also destroy isolated profile if it exists
        if (isolatedProfiles[serviceId]) {
            isolatedProfiles[serviceId].destroy();
            var profiles = root.isolatedProfiles;
            delete profiles[serviceId];
            root.isolatedProfiles = profiles;
            console.log("Destroyed isolated profile for service:", serviceId);
        }

        // Remove from audible services if present
        if (audibleServices[serviceId]) {
            var audible = Object.assign({}, root.audibleServices);
            delete audible[serviceId];
            root.audibleServices = audible;
        }

        // Remove from media metadata if present
        if (mediaMetadata[serviceId]) {
            var meta = Object.assign({}, root.mediaMetadata);
            delete meta[serviceId];
            root.mediaMetadata = meta;
        }
    }

    // Sync views when services list changes
    onServicesChanged: {
        // Don't process if profile is not ready or services is empty/null
        if (!root.webProfile || !services || services.length === 0) {
            return;
        }

        var currentServiceIds = [];

        // PRE-LOAD: Create or update views for ALL services immediately
        // This ensures instant switching between services with no loading delay
        for (var i = 0; i < services.length; i++) {
            var svc = services[i];
            currentServiceIds.push(svc.id);

            if (!webViewCache[svc.id]) {
                // Create new view (will load immediately)
                console.log("Pre-loading service:", svc.title);
                createWebViewForService(svc.id);
            } else {
                // Update existing view properties
                updateWebViewForService(svc.id, svc);
            }
        }

        // Destroy views for removed services
        var cachedIds = Object.keys(webViewCache);
        for (var k = 0; k < cachedIds.length; k++) {
            var cachedId = cachedIds[k];
            if (currentServiceIds.indexOf(cachedId) === -1) {
                destroyWebViewForService(cachedId);
            }
        }

        root.isInitialized = true;
    }

    // Monitor webProfile changes to initialize services when profile becomes available
    onWebProfileChanged: {
        if (root.webProfile && services && services.length > 0 && !root.isInitialized) {
            console.log("WebProfile now available, initializing services...");
            // Trigger services reload
            var svcCopy = services;
            services = [];
            services = svcCopy;
        }
    }

    StackLayout {
        id: stackLayout
        anchors.fill: parent
        currentIndex: filteredCount > 0 ? 1 : 0

        // Empty state when no services
        Item {
            Components.EmptyState {
                anchors.centerIn: parent
                width: parent.width
                iconName: root.currentWorkspace === "__favorites__" ? "favorite" : ""
                text: root.currentWorkspace === "__favorites__" ? i18n("No favorite services yet") : i18n("No services in workspace")
                explanation: root.currentWorkspace === "__favorites__" ? i18n("Right-click on any service and select 'Add to Favorites' to see it here") : i18n("Add your first web service to get started")
            }
        }

        // WebViews will be dynamically added here by createWebViewForService
    }

    // Component for creating isolated WebEngine profiles dynamically
    Component {
        id: isolatedProfileComponent

        WebEngineProfile {
            // storageName and httpUserAgent will be set when creating the object
            offTheRecord: false
            spellCheckEnabled: true
            spellCheckLanguages: SpellCheck.languages()
            httpCacheType: WebEngineProfile.DiskHttpCache
            persistentCookiesPolicy: WebEngineProfile.ForcePersistentCookies
            persistentPermissionsPolicy: WebEngineProfile.PersistentPermissionsPolicy.AskEveryTime

            onDownloadRequested: function (download) {
                if (root.downloadRequestedCallback) {
                    root.downloadRequestedCallback(download);
                } else {
                    console.warn("No downloadRequestedCallback set for isolated profile; download discarded:", download.suggestedFileName);
                }
            }

            Component.onCompleted: {
                if (typeof tlsProxyShimSource !== "undefined" && tlsProxyShimSource !== "") {
                    var shim = WebEngine.script();
                    shim.name = "tlsProxyShim";
                    shim.sourceCode = tlsProxyShimSource;
                    shim.injectionPoint = WebEngineScript.DocumentCreation;
                    shim.worldId = WebEngineScript.MainWorld;
                    // Subframes included: captcha iframes (hCaptcha) need the proxy
                shim.runsOnSubFrames = true;
                    userScripts.insert(shim);
                }
            }
        }
    }
}
