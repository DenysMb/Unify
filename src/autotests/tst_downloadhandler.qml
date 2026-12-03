import QtQuick
import QtTest
import QtWebEngine
import "../qml/components" as Components

TestCase {
    id: testCase
    name: "DownloadHandler"

    property string selectedPath: ""
    property var nestedRequest: null

    QtObject {
        id: fakeFiles
        function getUniqueFileName(directory, name) { return name; }
        function chooseDownloadPath(directory, name) {
            if (testCase.nestedRequest) {
                var request = testCase.nestedRequest;
                testCase.nestedRequest = null;
                handler.handle(request);
                return "/first/first.txt";
            }
            return testCase.selectedPath;
        }
    }

    Components.DownloadHandler {
        id: handler
        files: fakeFiles
    }

    SignalSpy { id: completed; target: handler; signalName: "completed" }
    SignalSpy { id: failed; target: handler; signalName: "failed" }

    Component {
        id: requestComponent
        QtObject {
            property string downloadDirectory: "/downloads"
            property string downloadFileName: ""
            property string suggestedFileName: "example.txt"
            property string interruptReasonString: "No space"
            property bool isFinished: false
            property int state: WebEngineDownloadRequest.DownloadRequested
            property int accepted: 0
            property int cancelled: 0
            function accept() { accepted++; }
            function cancel() { cancelled++; }
        }
    }

    function init() {
        completed.clear();
        failed.clear();
        handler.confirmDownloads = true;
        selectedPath = "";
        nestedRequest = null;
    }

    function test_chosenPath() {
        var request = createTemporaryObject(requestComponent, testCase);
        selectedPath = "/folder with spaces/100% ready.txt";
        handler.handle(request);
        compare(request.accepted, 1);
        compare(request.downloadDirectory, "/folder with spaces");
        compare(request.downloadFileName, "100% ready.txt");
        request.state = WebEngineDownloadRequest.DownloadCompleted;
        request.isFinished = true;
        compare(completed.count, 1);
        compare(failed.count, 0);
    }

    function test_cancel() {
        var request = createTemporaryObject(requestComponent, testCase);
        handler.handle(request);
        compare(request.cancelled, 1);
        compare(request.accepted, 0);
    }

    function test_automaticFailure() {
        var request = createTemporaryObject(requestComponent, testCase);
        handler.confirmDownloads = false;
        handler.handle(request);
        compare(request.accepted, 1);
        request.state = WebEngineDownloadRequest.DownloadInterrupted;
        request.isFinished = true;
        compare(completed.count, 0);
        compare(failed.count, 1);
        compare(failed.signalArguments[0][1], "No space");
    }

    function test_nestedRequests() {
        var first = createTemporaryObject(requestComponent, testCase);
        var second = createTemporaryObject(requestComponent, testCase);
        selectedPath = "/second/second.txt";
        nestedRequest = second;
        handler.handle(first);
        compare(first.downloadFileName, "first.txt");
        compare(first.downloadDirectory, "/first");
        compare(second.downloadFileName, "second.txt");
        compare(second.downloadDirectory, "/second");
        compare(first.accepted, 1);
        compare(second.accepted, 1);
    }
}
