import QtQuick
import QtWebEngine

QtObject {
    id: root

    property var files
    property bool confirmDownloads: true

    signal completed(string fileName)
    signal failed(string fileName, string reason)

    function handle(download) {
        var directory = download.downloadDirectory;
        var fileName = files.getUniqueFileName(directory, download.suggestedFileName);
        if (confirmDownloads) {
            const path = files.chooseDownloadPath(directory, fileName);
            if (!path) {
                download.cancel();
                return;
            }
            const separator = path.lastIndexOf("/");
            directory = path.substring(0, separator) || "/";
            fileName = path.substring(separator + 1);
        }
        download.downloadDirectory = directory;
        download.downloadFileName = fileName;
        download.isFinishedChanged.connect(function () {
            if (!download.isFinished)
                return;
            if (download.state === WebEngineDownloadRequest.DownloadCompleted)
                root.completed(fileName);
            else if (download.state === WebEngineDownloadRequest.DownloadInterrupted)
                root.failed(fileName, download.interruptReasonString);
        });
        download.accept();
    }
}
