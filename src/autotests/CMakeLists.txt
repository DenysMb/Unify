# SPDX-FileCopyrightText: 2025 Denys Madureira
# SPDX-License-Identifier: GPL-3.0-or-later

add_executable(tlsproxybridgetest
    tlsproxybridgetest.cpp
    ../core/tlsproxybridge.cpp
    ../core/tlsproxybridge.h
)

target_include_directories(tlsproxybridgetest PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/..)

target_link_libraries(tlsproxybridgetest
    PRIVATE
    Qt6::Test
    Qt6::Network
    Qt6::Core
)

add_test(NAME tlsproxybridgetest COMMAND tlsproxybridgetest)

add_executable(permissionstoretest
    permissionstoretest.cpp
    ../core/permissionstore.cpp
    ../core/permissionstore.h
)

target_include_directories(permissionstoretest PRIVATE ${CMAKE_CURRENT_SOURCE_DIR}/..)
target_link_libraries(permissionstoretest PRIVATE Qt6::Test Qt6::WebEngineCore)
add_test(NAME permissionstoretest COMMAND permissionstoretest)

find_program(QML_TEST_RUNNER NAMES qmltestrunner qmltestrunner6 HINTS "${Qt6_DIR}/../../qt6/bin")
if(QML_TEST_RUNNER)
    add_test(NAME downloadhandlertest COMMAND ${QML_TEST_RUNNER} -input ${CMAKE_CURRENT_SOURCE_DIR}/tst_downloadhandler.qml)
    set_tests_properties(downloadhandlertest PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen;QT_QUICK_BACKEND=software")
    add_test(NAME permissiondialogtest COMMAND ${QML_TEST_RUNNER} -input ${CMAKE_CURRENT_SOURCE_DIR}/tst_permissiondialog.qml)
    set_tests_properties(permissiondialogtest PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen;QT_QUICK_BACKEND=software")
    add_test(NAME settingspermissionstest COMMAND ${QML_TEST_RUNNER} -input ${CMAKE_CURRENT_SOURCE_DIR}/tst_settingspermissions.qml)
    set_tests_properties(settingspermissionstest PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen;QT_QUICK_BACKEND=software")
    add_test(NAME spellchecktest COMMAND ${QML_TEST_RUNNER} -input ${CMAKE_CURRENT_SOURCE_DIR}/tst_spellcheck.qml)
    set_tests_properties(spellchecktest PROPERTIES ENVIRONMENT "QT_QPA_PLATFORM=offscreen;QT_QUICK_BACKEND=software")
    if(Python3_EXECUTABLE)
        add_test(NAME webenginepermissiontest COMMAND ${Python3_EXECUTABLE} ${CMAKE_CURRENT_SOURCE_DIR}/run_webengine_permission_test.py ${QML_TEST_RUNNER}
            ${CMAKE_CURRENT_SOURCE_DIR}/tst_webenginelegacy.qml
            ${CMAKE_CURRENT_SOURCE_DIR}/tst_webenginelegacycheck.qml
            ${CMAKE_CURRENT_SOURCE_DIR}/tst_webenginepermissions.qml)
    endif()
endif()
