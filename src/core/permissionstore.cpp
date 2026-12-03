#include "permissionstore.h"

#include <QUrl>
#include <QVariantMap>
#include <QWebEnginePermission>

namespace
{
QString canonicalOrigin(const QUrl &origin)
{
    const QString scheme = origin.scheme().toLower();
    if ((scheme != QLatin1String("https") && scheme != QLatin1String("http")) || origin.host().isEmpty() || !origin.userInfo().isEmpty()) {
        return {};
    }
    QUrl result;
    result.setScheme(scheme);
    result.setHost(origin.host().toLower());
    if (origin.port() != -1 && !((scheme == QLatin1String("https") && origin.port() == 443) || (scheme == QLatin1String("http") && origin.port() == 80))) {
        result.setPort(origin.port());
    }
    return result.toString(QUrl::FullyEncoded);
}

QVariantMap grantKey(const QString &profile, const QUrl &origin, int type)
{
    const QString url = canonicalOrigin(origin);
    const int first = int(QWebEnginePermission::PermissionType::MediaAudioCapture);
    const int last = int(QWebEnginePermission::PermissionType::LocalFontsAccess);
    if (profile.isEmpty() || url.isEmpty() || type < first || type > last) {
        return {};
    }
    return {{QStringLiteral("profile"), profile}, {QStringLiteral("origin"), url}, {QStringLiteral("type"), type}};
}
}

PermissionStore::PermissionStore(QObject *parent)
    : QObject(parent)
    , m_settings(QSettings::IniFormat, QSettings::UserScope, QStringLiteral("io.github.denysmb"), QStringLiteral("UnifyPermissions"))
{
}

PermissionStore::PermissionStore(const QString &fileName, QObject *parent)
    : QObject(parent)
    , m_settings(fileName, QSettings::IniFormat)
{
}

QVariantList PermissionStore::grants() const
{
    return m_settings.value(QStringLiteral("grants")).toList();
}

bool PermissionStore::isGranted(const QString &profile, const QUrl &origin, int type) const
{
    const auto key = grantKey(profile, origin, type);
    return !key.isEmpty() && grants().contains(key);
}

bool PermissionStore::sameOrigin(const QUrl &first, const QUrl &second) const
{
    const QString canonical = canonicalOrigin(first);
    return !canonical.isEmpty() && canonical == canonicalOrigin(second);
}

void PermissionStore::remember(const QString &profile, const QUrl &origin, int type)
{
    const auto key = grantKey(profile, origin, type);
    if (key.isEmpty() || isGranted(profile, origin, type)) {
        return;
    }
    auto entries = grants();
    entries.append(key);
    m_settings.setValue(QStringLiteral("grants"), entries);
    m_settings.sync();
    Q_EMIT grantsChanged();
}

void PermissionStore::revoke(const QString &profile, const QUrl &origin, int type)
{
    const auto key = grantKey(profile, origin, type);
    if (key.isEmpty()) {
        return;
    }
    auto entries = grants();
    if (!entries.removeOne(key)) {
        return;
    }
    m_settings.setValue(QStringLiteral("grants"), entries);
    m_settings.sync();
    Q_EMIT grantsChanged();
}
