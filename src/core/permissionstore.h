#pragma once

#include <QObject>
#include <QSettings>
#include <QVariantList>

class PermissionStore : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList grants READ grants NOTIFY grantsChanged)

public:
    explicit PermissionStore(QObject *parent = nullptr);
    explicit PermissionStore(const QString &fileName, QObject *parent = nullptr);

    QVariantList grants() const;
    Q_INVOKABLE bool isGranted(const QString &profile, const QUrl &origin, int type) const;
    Q_INVOKABLE bool sameOrigin(const QUrl &first, const QUrl &second) const;
    Q_INVOKABLE void remember(const QString &profile, const QUrl &origin, int type);
    Q_INVOKABLE void revoke(const QString &profile, const QUrl &origin, int type);

Q_SIGNALS:
    void grantsChanged();

private:
    QSettings m_settings;
};
