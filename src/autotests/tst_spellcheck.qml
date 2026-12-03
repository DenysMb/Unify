import QtQuick
import QtTest
import QtWebEngine
import "../qml/utils/SpellCheck.js" as SpellCheck

TestCase {
    name: "SpellCheck"
    when: windowShown
    width: 400
    height: 300

    WebEngineProfile {
        id: profile
        offTheRecord: true
        spellCheckEnabled: true
        spellCheckLanguages: SpellCheck.languages()
    }

    function test_languagesFollowSystemLocale() {
        compare(SpellCheck.languages(), [Qt.locale().name])
    }

    function test_profileSpellCheckWiring() {
        verify(typeof profile.spellCheckEnabled === "boolean")
        compare(profile.spellCheckLanguages, [Qt.locale().name])
    }
}
