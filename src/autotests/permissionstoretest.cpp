#include "core/permissionstore.h"

#include <QSignalSpy>
#include <QTemporaryDir>
#include <QTest>
#include <QUrl>
#include <QWebEnginePermission>

class PermissionStoreTest : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void grantsAreScopedAndPersisted();
    void invalidGrantsAreRejected();
    void revokeRemovesOnlySelectedGrant();
};

void PermissionStoreTest::grantsAreScopedAndPersisted()
{
    QTemporaryDir directory;
    QVERIFY(directory.isValid());
    const QString file = directory.filePath(QStringLiteral("permissions.ini"));
    const int camera = int(QWebEnginePermission::PermissionType::MediaVideoCapture);
    {
        PermissionStore store(file);
        QSignalSpy changed(&store, &PermissionStore::grantsChanged);
        store.remember(QStringLiteral("profile-a"), QUrl(QStringLiteral("https://EXAMPLE.com:443/path")), camera);
        store.remember(QStringLiteral("profile-a"), QUrl(QStringLiteral("https://example.com")), camera);
        QCOMPARE(changed.count(), 1);
        QCOMPARE(store.grants().size(), 1);
    }
    PermissionStore restored(file);
    QVERIFY(restored.isGranted(QStringLiteral("profile-a"), QUrl(QStringLiteral("https://example.com")), camera));
    QVERIFY(!restored.isGranted(QStringLiteral("profile-b"), QUrl(QStringLiteral("https://example.com")), camera));
    QVERIFY(!restored.isGranted(QStringLiteral("profile-a"), QUrl(QStringLiteral("https://example.com:444")), camera));
    QVERIFY(!restored.isGranted(QStringLiteral("profile-a"), QUrl(QStringLiteral("https://ad.example.com")), camera));
    QVERIFY(!restored.isGranted(QStringLiteral("profile-a"), QUrl(QStringLiteral("https://example.com")), camera + 1));
    QVERIFY(restored.sameOrigin(QUrl(QStringLiteral("https://EXAMPLE.com:443/a")), QUrl(QStringLiteral("https://example.com/b"))));
    QVERIFY(!restored.sameOrigin(QUrl(QStringLiteral("https://example.com")), QUrl(QStringLiteral("http://example.com"))));
    QVERIFY(!restored.sameOrigin(QUrl(QStringLiteral("file:///a")), QUrl(QStringLiteral("file:///a"))));
}

void PermissionStoreTest::invalidGrantsAreRejected()
{
    QTemporaryDir directory;
    PermissionStore store(directory.filePath(QStringLiteral("permissions.ini")));
    const int camera = int(QWebEnginePermission::PermissionType::MediaVideoCapture);
    store.remember(QString(), QUrl(QStringLiteral("https://example.com")), camera);
    store.remember(QStringLiteral("profile"), QUrl(QStringLiteral("file:///tmp/test")), camera);
    store.remember(QStringLiteral("profile"), QUrl(QStringLiteral("https://user@example.com")), camera);
    store.remember(QStringLiteral("profile"), QUrl(QStringLiteral("https://example.com")), -1);
    QVERIFY(store.grants().isEmpty());
}

void PermissionStoreTest::revokeRemovesOnlySelectedGrant()
{
    QTemporaryDir directory;
    PermissionStore store(directory.filePath(QStringLiteral("permissions.ini")));
    const auto origin = QUrl(QStringLiteral("https://example.com"));
    const int camera = int(QWebEnginePermission::PermissionType::MediaVideoCapture);
    const int microphone = int(QWebEnginePermission::PermissionType::MediaAudioCapture);
    store.remember(QStringLiteral("profile"), origin, camera);
    store.remember(QStringLiteral("profile"), origin, microphone);
    store.revoke(QStringLiteral("profile"), origin, camera);
    QVERIFY(!store.isGranted(QStringLiteral("profile"), origin, camera));
    QVERIFY(store.isGranted(QStringLiteral("profile"), origin, microphone));
    PermissionStore restored(directory.filePath(QStringLiteral("permissions.ini")));
    QVERIFY(!restored.isGranted(QStringLiteral("profile"), origin, camera));
    QVERIFY(restored.isGranted(QStringLiteral("profile"), origin, microphone));
}

QTEST_MAIN(PermissionStoreTest)
#include "permissionstoretest.moc"
