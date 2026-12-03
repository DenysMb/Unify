#include "core/configmanager.h"
#include "core/notificationpresenter.h"
#include "core/permissionstore.h"
#include "core/tlsproxybridge.h"
#include "ui/trayiconmanager.h"
#include "utils/faviconcache.h"
#include "utils/fileutils.h"
#include "utils/keyeventfilter.h"
#include "utils/printhandler.h"
#include "utils/widevinemanager.h"
#include <KIconTheme>
#include <KLocalizedContext>
#include <KLocalizedString>
#include <QApplication>
#include <QDebug>
#include <QDir>
#include <QFile>
#include <QLocale>
#include <QQmlApplicationEngine>
#include <QQuickStyle>
#include <QRegularExpression>
#include <QUrl>
#include <QWebEngineNotification>
#include <QWebEngineProfile>
#include <QWebEngineScript>
#include <QWebEngineScriptCollection>
#include <QtQml>
#include <QtWebEngineQuick>

// Helper function to find installed Widevine library path
static QString findWidevinePath()
{
    const QString homePath = QDir::homePath();
    const QString widevinePath = homePath + QStringLiteral("/.var/app/io.github.denysmb.unify/plugins/WidevineCdm");
    QDir widevineDir(widevinePath);

    if (!widevineDir.exists()) {
        return QString();
    }

    // Look for version directories (e.g., 4.10.2830.0)
    const QStringList entries = widevineDir.entryList(QDir::Dirs | QDir::NoDotAndDotDot);
    for (const QString &entry : entries) {
        // Check if this looks like a version number
        if (entry.contains(QLatin1Char('.')) && !entry.isEmpty() && entry.at(0).isDigit()) {
            const QString libPath = widevinePath + QLatin1Char('/') + entry + QStringLiteral("/_platform_specific/linux_x64/libwidevinecdm.so");
            if (QFile::exists(libPath)) {
                return libPath;
            }
        }
    }

    return QString();
}

int main(int argc, char *argv[])
{
    // Check if Widevine is installed
    const QString widevinePath = findWidevinePath();
    const bool isInFlatpak = QFile::exists(QStringLiteral("/.flatpak-info")) || !qEnvironmentVariableIsEmpty("FLATPAK_ID");

    // Set Chromium command line arguments for better OAuth/Google compatibility
    // These flags help avoid detection as an automated/embedded browser.
    // IMPORTANT: In practice, QtWebEngine stability varies significantly depending on GPU/Wayland drivers.
    // We keep hardware acceleration enabled by default and allow forcing software rendering via env vars.
    // WebRTCPipeWireCapturer enables screen/window sharing via PipeWire on Wayland.
    QByteArray chromiumFlags;

    // If the user/Flatpak already set flags, respect them.
    chromiumFlags = qgetenv("QTWEBENGINE_CHROMIUM_FLAGS");

    if (chromiumFlags.isEmpty()) {
        // No flags set, use our defaults.
        chromiumFlags =
            "--enable-features=NetworkService,NetworkServiceInProcess,WebRTCPipeWireCapturer,HardwareMediaDecoding,PlatformEncryptedDolbyVision,"
            "PlatformHEVCEncoderSupport "
            "--disable-background-networking=false "
            "--disable-client-side-phishing-detection "
            "--disable-default-apps "
            "--disable-extensions "
            "--disable-hang-monitor "
            "--disable-popup-blocking "
            "--disable-prompt-on-repost "
            "--disable-sync "
            "--metrics-recording-only "
            "--no-first-run "
            "--safebrowsing-disable-auto-update "
            "--enable-widevine-cdm "
            "--autoplay-policy=no-user-gesture-required";
    }

    // GPU/Compositor workarounds
    // Default: enable GPU for WebGL compatibility (Cloudflare Turnstile, etc.).
    // Users can disable GPU acceleration by setting `UNIFY_WEBENGINE_DISABLE_GPU=1`.
    const bool disableGpu = qEnvironmentVariableIsSet("UNIFY_WEBENGINE_DISABLE_GPU") && qEnvironmentVariableIntValue("UNIFY_WEBENGINE_DISABLE_GPU") == 1;

    if (disableGpu) {
        chromiumFlags += " --disable-gpu --disable-gpu-compositing --disable-features=VizDisplayCompositor";
        qDebug() << "WebEngine GPU disabled (set UNIFY_WEBENGINE_DISABLE_GPU=0 to enable)";
    } else {
        qDebug() << "WebEngine GPU enabled (set UNIFY_WEBENGINE_DISABLE_GPU=1 to disable)";
    }

    if (qEnvironmentVariableIsSet("UNIFY_WEBENGINE_FORCE_USE_GBM") && qEnvironmentVariableIntValue("UNIFY_WEBENGINE_FORCE_USE_GBM") == 0) {
        // Matches the known workaround used by other QtWebEngine-based apps on Wayland.
        qputenv("QTWEBENGINE_FORCE_USE_GBM", "0");
        qDebug() << "QTWEBENGINE_FORCE_USE_GBM=0 (via UNIFY_WEBENGINE_FORCE_USE_GBM=0)";
    }

    // Add Widevine path if installed and not already present in flags
    if (!widevinePath.isEmpty() && !chromiumFlags.contains("--widevine-path=")) {
        qDebug() << "Found Widevine at:" << widevinePath;
        chromiumFlags += " --widevine-path=" + widevinePath.toUtf8();

        // Add --no-sandbox flag required for Widevine in Flatpak (if not already present)
        if (isInFlatpak && !chromiumFlags.contains("--no-sandbox")) {
            chromiumFlags += " --no-sandbox";
        }
    }

    qputenv("QTWEBENGINE_CHROMIUM_FLAGS", chromiumFlags);
    qDebug() << "QTWEBENGINE_CHROMIUM_FLAGS:" << chromiumFlags;

    // Initialize WebEngine before QApplication
    QtWebEngineQuick::initialize();

    KIconTheme::initTheme();
    QApplication app(argc, argv);
    KLocalizedString::setApplicationDomain("unify");
    QApplication::setOrganizationName(QStringLiteral("io.github.denysmb"));
    QApplication::setOrganizationDomain(QStringLiteral("io.github.denysmb"));
    QApplication::setApplicationName(QStringLiteral("Unify"));
    QApplication::setDesktopFileName(QStringLiteral("io.github.denysmb.unify"));

    QApplication::setStyle(QStringLiteral("breeze"));
    if (qEnvironmentVariableIsEmpty("QT_QUICK_CONTROLS_STYLE")) {
        QQuickStyle::setStyle(QStringLiteral("org.kde.desktop"));
    }

    // Create config manager instance
    ConfigManager *configManager = new ConfigManager(&app);

    // Create tray icon manager instance
    TrayIconManager *trayIconManager = new TrayIconManager(&app);
    trayIconManager->setVoiceChatService(configManager->voiceChatService());
    trayIconManager->setExperimentalFeaturesEnabled(configManager->experimentalFeaturesEnabled());
    QObject::connect(configManager, &ConfigManager::voiceChatServiceChanged, trayIconManager, [trayIconManager, configManager]() {
        trayIconManager->setVoiceChatService(configManager->voiceChatService());
    });
    QObject::connect(configManager, &ConfigManager::experimentalFeaturesEnabledChanged, trayIconManager, [trayIconManager, configManager]() {
        trayIconManager->setExperimentalFeaturesEnabled(configManager->experimentalFeaturesEnabled());
    });

    // Create favicon cache instance
    FaviconCache *faviconCache = new FaviconCache(&app);

    // Create key event filter for double Ctrl detection
    KeyEventFilter *keyEventFilter = new KeyEventFilter(&app);
    app.installEventFilter(keyEventFilter);

    // Create notification presenter instance
    NotificationPresenter *notificationPresenter = new NotificationPresenter(&app);

    // Create file utils instance
    FileUtils *fileUtils = new FileUtils(&app);

    // Create print handler instance
    PrintHandler *printHandler = new PrintHandler(&app);

    // Create widevine manager instance
    WidevineManager *widevineManager = new WidevineManager(&app);

    // Set up a global notification presenter function that can be used by all profiles
    // Note: This is used by the default profile, but QML profiles use presentFromQml instead
    auto globalNotificationPresenter = [notificationPresenter](std::unique_ptr<QWebEngineNotification> notification) {
        notificationPresenter->present(std::move(notification));
    };

    // Configure the default profile BEFORE any QML is loaded.
    // Note: QML views should use the explicitly provided `WebEngineProfile` (Main.qml's `persistentProfile`).
    // This default profile config is still useful for popups or any view accidentally falling back to the default.
    auto *defaultProf = QWebEngineProfile::defaultProfile();

    // Configure persistence settings
    defaultProf->setHttpCacheType(QWebEngineProfile::DiskHttpCache);
    defaultProf->setPersistentCookiesPolicy(QWebEngineProfile::ForcePersistentCookies);
    defaultProf->setPersistentPermissionsPolicy(QWebEngineProfile::PersistentPermissionsPolicy::AskEveryTime);
    defaultProf->setSpellCheckEnabled(true);
    defaultProf->setSpellCheckLanguages({QLocale::system().name()});

    // Derive the Chrome UA from the real Chromium version embedded in this QtWebEngine build.
    // The UA HTTP header must match the actual Chromium version, otherwise TLS JA4 / HTTP2 /
    // sec-ch-ua Client Hints fingerprints (all version-bound) disagree with the UA string and
    // trigger Cloudflare Turnstile bot detection.
    // e.g. QtWebEngine 6.11 ships Chromium 140; Flatpak BaseApp 6.10 ships Chromium 134.
    QString chromeUserAgent = QStringLiteral("Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/140.0.0.0 Safari/537.36");
    const QString embeddedUa = defaultProf->httpUserAgent();
    const QRegularExpression chromeVersionRe(QStringLiteral("Chrome/(\\d+)"));
    const auto chromeMatch = chromeVersionRe.match(embeddedUa);
    if (chromeMatch.hasMatch()) {
        chromeUserAgent =
            QStringLiteral("Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/%1.0.0.0 Safari/537.36").arg(chromeMatch.captured(1));
    }
    qDebug() << "Embedded Chromium UA:" << embeddedUa << "=> Chrome UA:" << chromeUserAgent;

    // Set user agent for compatibility - Firefox 145 (works with Google OAuth, which blocks embedded Chrome)
    defaultProf->setHttpUserAgent(QStringLiteral("Mozilla/5.0 (X11; Linux x86_64; rv:145.0) Gecko/20100101 Firefox/145.0"));

    // Set Accept-Language header (Qt WebEngine doesn't send it by default, which triggers bot detection)
    defaultProf->setHttpAcceptLanguage(QStringLiteral("en-US,en;q=0.9"));

    // Inject anti-detection script at DocumentCreation (earliest possible moment)
    // This runs before any page script, including Cloudflare Turnstile
    {
        QWebEngineScript antiDetection;
        antiDetection.setName(QStringLiteral("antiDetection"));
        antiDetection.setSourceCode(
            QStringLiteral("(function(){"
                           "if(window.__antiDetectionApplied)return;"
                           "window.__antiDetectionApplied=true;"
                           "window.addEventListener('error',function(e){if(e.message&&e.filename)console.log('[Unify] JS "
                           "error:',e.message,'at',e.filename+':'+e.lineno);},true);"
                           "window.addEventListener('unhandledrejection',function(e){console.log('[Unify] Unhandled rejection:',e.reason);},true);"
                           "try{if(window.qt&&window.qt.webChannelTransport){window.__unifyQtTransport=window.qt.webChannelTransport;}if(window.qt)delete "
                           "window.qt;if(window.QtWebEngine)delete window.QtWebEngine;}catch(e){}"
                           "try{Object.defineProperty(navigator,'webdriver',{get:()=>undefined,configurable:true});}catch(e){}"
                           "window.__unifyCtrlPressed=false;"
                           "document.addEventListener('keydown',function(e){if(e.key==='Control'||e.ctrlKey)window.__unifyCtrlPressed=true;},true);"
                           "document.addEventListener('keyup',function(e){if(e.key==='Control')window.__unifyCtrlPressed=false;},true);"
                           "window.addEventListener('blur',function(){window.__unifyCtrlPressed=false;});"
                           "})()"));
        antiDetection.setInjectionPoint(QWebEngineScript::DocumentCreation);
        antiDetection.setWorldId(QWebEngineScript::MainWorld);
        antiDetection.setRunsOnSubFrames(true);
        defaultProf->scripts()->insert(antiDetection);
    }

    // Set up notification presenter
    defaultProf->setNotificationPresenter(globalNotificationPresenter);

    qDebug() << "Default WebEngineProfile configured:";
    qDebug() << "  Storage name:" << defaultProf->storageName();
    qDebug() << "  Off-the-record:" << defaultProf->isOffTheRecord();
    qDebug() << "  Persistent storage path:" << defaultProf->persistentStoragePath();
    qDebug() << "  Cache path:" << defaultProf->cachePath();

    // TLS proxy bridge: routes requests through a local impersonating sidecar for services
    // whose APIs sit behind Cloudflare TLS-fingerprint bot detection (e.g. Standard Notes).
    // Registered on a QML WebChannel (Main.qml) shared by all WebViews.
    TlsProxyBridge *tlsProxyBridge = new TlsProxyBridge(&app);
    tlsProxyBridge->setObjectName(QStringLiteral("tlsProxyBridge"));

    // ConfigManager is the source of truth for the always-proxied host list;
    // the bridge mirrors it and pushes live updates to the injected fetch shim
    tlsProxyBridge->setProxyHosts(configManager->tlsProxyHosts());
    QObject::connect(configManager, &ConfigManager::tlsProxyHostsChanged, tlsProxyBridge, [tlsProxyBridge, configManager]() {
        tlsProxyBridge->setProxyHosts(configManager->tlsProxyHosts());
    });

    // Concatenated shim script (qwebchannel.js + fetch shim), injected into each profile's userScripts
    QString tlsProxyShimSource;
    {
        QFile channelFile(QStringLiteral(":/io.github.denysmb.unify/js/qwebchannel.js"));
        QFile shimFile(QStringLiteral(":/io.github.denysmb.unify/js/tls-proxy-shim.js"));
        if (channelFile.open(QIODevice::ReadOnly) && shimFile.open(QIODevice::ReadOnly)) {
            tlsProxyShimSource = QString::fromUtf8(channelFile.readAll()) + QLatin1Char('\n') + QString::fromUtf8(shimFile.readAll());
        } else {
            qWarning() << "Failed to load TLS proxy shim scripts from resources";
        }
    }

    // Inject the shim into the default profile as well (fallback for views without an explicit profile)
    if (!tlsProxyShimSource.isEmpty()) {
        QWebEngineScript tlsProxyShim;
        tlsProxyShim.setName(QStringLiteral("tlsProxyShim"));
        tlsProxyShim.setSourceCode(tlsProxyShimSource);
        tlsProxyShim.setInjectionPoint(QWebEngineScript::DocumentCreation);
        tlsProxyShim.setWorldId(QWebEngineScript::MainWorld);
        // Subframes included: captcha providers (hCaptcha) run inside cross-origin
        // iframes and must route their own requests through the proxy
        tlsProxyShim.setRunsOnSubFrames(true);
        defaultProf->scripts()->insert(tlsProxyShim);
    }

    PermissionStore permissionStore(&app);
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("permissionStore"), &permissionStore);

    // Register the notification presenter, config manager, tray icon manager, favicon cache, key event filter, application shortcut manager and file utils with
    // QML context
    engine.rootContext()->setContextProperty(QStringLiteral("notificationPresenter"), notificationPresenter);
    engine.rootContext()->setContextProperty(QStringLiteral("configManager"), configManager);
    engine.rootContext()->setContextProperty(QStringLiteral("trayIconManager"), trayIconManager);
    engine.rootContext()->setContextProperty(QStringLiteral("faviconCache"), faviconCache);
    engine.rootContext()->setContextProperty(QStringLiteral("keyEventFilter"), keyEventFilter);
    engine.rootContext()->setContextProperty(QStringLiteral("fileUtils"), fileUtils);
    engine.rootContext()->setContextProperty(QStringLiteral("printHandler"), printHandler);
    engine.rootContext()->setContextProperty(QStringLiteral("widevineManager"), widevineManager);
    engine.rootContext()->setContextProperty(QStringLiteral("chromeUserAgentGlobal"), chromeUserAgent);
    engine.rootContext()->setContextProperty(QStringLiteral("tlsProxyBridge"), tlsProxyBridge);
    engine.rootContext()->setContextProperty(QStringLiteral("tlsProxyShimSource"), tlsProxyShimSource);

    engine.rootContext()->setContextObject(new KLocalizedContext(&engine));
    engine.loadFromModule("io.github.denysmb.unify", "Main");

    if (engine.rootObjects().isEmpty()) {
        return -1;
    }

    // Get the main window and set it in tray icon manager
    QObject *rootObject = engine.rootObjects().first();
    QWindow *mainWindow = nullptr;
    if (rootObject) {
        mainWindow = qobject_cast<QWindow *>(rootObject);
        if (mainWindow) {
            trayIconManager->setMainWindow(mainWindow);
        }
    }

    // Show the tray icon only if enabled in settings
    if (configManager->systemTrayEnabled()) {
        trayIconManager->show();
    }

    return app.exec();
}
