#include "fileutils.h"
#include <QDir>
#include <QFile>
#include <QFileDialog>
#include <QFileInfo>

FileUtils::FileUtils(QObject *parent)
    : QObject(parent)
{
}

bool FileUtils::fileExists(const QString &filePath)
{
    return QFile::exists(filePath);
}

QString FileUtils::chooseDownloadPath(const QString &directory, const QString &fileName)
{
    return QFileDialog::getSaveFileName(nullptr, tr("Save File"), QDir(directory).filePath(fileName));
}

QString FileUtils::getUniqueFileName(const QString &directory, const QString &fileName)
{
    QString baseName = fileName;
    QString extension;

    // Split filename and extension
    int lastDot = fileName.lastIndexOf(QLatin1Char('.'));
    if (lastDot > 0) {
        baseName = fileName.left(lastDot);
        extension = fileName.mid(lastDot);
    }

    // Check if file exists and find available name
    QString uniqueName = fileName;
    int counter = 1;

    QString fullPath = QStringLiteral("%1/%2").arg(directory, uniqueName);
    while (QFile::exists(fullPath)) {
        uniqueName = QStringLiteral("%1 (%2)%3").arg(baseName).arg(counter).arg(extension);
        fullPath = QStringLiteral("%1/%2").arg(directory, uniqueName);
        counter++;
    }

    return uniqueName;
}

bool FileUtils::saveBinaryFile(const QString &filePath, const QByteArray &data)
{
    QFile file(filePath);
    if (!file.open(QIODevice::WriteOnly)) {
        return false;
    }

    qint64 bytesWritten = file.write(data);
    file.close();

    return bytesWritten == data.size();
}
