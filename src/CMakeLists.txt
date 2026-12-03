# SPDX-FileCopyrightText: 2025 Denys Madureira
# SPDX-License-Identifier: GPL-3.0-or-later

add_executable(unify)

ecm_add_qml_module(unify
    URI
    io.github.denysmb.unify
)

target_sources(unify
    PRIVATE
    main.cpp
    core/configmanager.cpp
    core/configmanager.h
    core/permissionstore.cpp
    core/permissionstore.h
    core/notificationpresenter.cpp
    core/notificationpresenter.h
    core/tlsproxybridge.cpp
    core/tlsproxybridge.h
    ui/trayiconmanager.cpp
    ui/trayiconmanager.h
    utils/faviconcache.cpp
    utils/faviconcache.h
    utils/keyeventfilter.cpp
    utils/keyeventfilter.h
    utils/fileutils.cpp
    utils/fileutils.h
    utils/printhandler.cpp
    utils/printhandler.h
    utils/widevinemanager.cpp
    utils/widevinemanager.h
    resources.qrc
)

ecm_target_qml_sources(unify
    SOURCES
    qml/Main.qml
    qml/components/ServiceIconButton.qml
    qml/components/ServicesSidebar.qml
    qml/components/EmptyState.qml
    qml/components/ServiceWebView.qml
    qml/components/ServiceTabBar.qml
    qml/components/TabWebView.qml
    qml/components/DetachedServiceWindow.qml
    qml/components/PopupWindow.qml
    qml/components/WebViewStack.qml
    qml/components/DownloadHandler.qml
    qml/components/WorkspacesBar.qml
    qml/components/NowPlayingIndicator.qml
    qml/components/GlobalSwitcher.qml
    qml/dialogs/ServiceDialog.qml
    qml/dialogs/PermissionDialog.qml
    qml/dialogs/WorkspaceDialog.qml
    qml/dialogs/DesktopMediaDialog.qml
    qml/dialogs/TipsDialog.qml
    qml/drawers/WorkspaceDrawer.qml
    qml/settings/SettingsPage.qml
    qml/settings/SettingsAppearance.qml
    qml/settings/SettingsBehavior.qml
    qml/settings/SettingsNetwork.qml
    qml/settings/SettingsPermissions.qml
    qml/settings/SettingsWidevine.qml
    qml/utils/Services.js
    qml/utils/AntiDetection.js
    qml/utils/SpellCheck.js
)

target_link_libraries(unify
    PRIVATE
    Qt6::Quick
    Qt6::Qml
    Qt6::Gui
    Qt6::QuickControls2
    Qt6::Widgets
    Qt6::WebEngineQuick
    Qt6::WebChannel
    Qt6::DBus
    Qt6::Network
    Qt6::PrintSupport
    Qt6::Pdf
    KF6::I18n
    KF6::CoreAddons
    KF6::IconThemes
    KF6::Notifications
    KF6::Service
    KF6::KIOGui
    KF6::DBusAddons
    KF6::Archive
)

install(TARGETS unify ${KDE_INSTALL_TARGETS_DEFAULT_ARGS})

# TLS impersonation sidecar used by TlsProxyBridge (requires python3 + curl_cffi)
install(FILES proxy/cf-proxy.py DESTINATION ${KDE_INSTALL_DATADIR}/unify)

# Dev-build fallback so TlsProxyBridge finds cf-proxy.py without installing
target_compile_definitions(unify PRIVATE UNIFY_SOURCE_DIR="${CMAKE_SOURCE_DIR}")
