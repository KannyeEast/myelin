cmake_minimum_required(VERSION 3.21)
project(myelin-plugin LANGUAGES CXX)

# The shell's native QML modules, for what QML and Quickshell can't do:
# - Myelin.Bluez: the BlueZ pairing agent (the network module's
#   shell/modules/network/Bluez.qml is its only user)
# - Myelin.Logind: the logind session's lock and unlock requests, sleep and
#   LockedHint (shell/services/Lock.qml is its only user)
# - Myelin.Keyboard: Caps Lock from the seat's keyboard (wayland-client and
#   xkbcommon; shell/services/Lock.qml is its only user)
find_package(Qt6 6.5 REQUIRED COMPONENTS Core DBus Gui Qml)
find_package(PkgConfig REQUIRED)
pkg_check_modules(WAYLAND_CLIENT REQUIRED IMPORTED_TARGET wayland-client)
pkg_check_modules(XKBCOMMON REQUIRED IMPORTED_TARGET xkbcommon)
qt_standard_project_setup(REQUIRES 6.5)
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# Where the modules land under the prefix: by default Qt's own QML folder
# (relative to Qt's prefix, so the system's when both prefixes are the same,
# e.g. lib/qt6/qml, lib/<triplet>/qt6/qml, lib64/qt6/qml). The launcher
# (packaging/myelin.in) puts it on QML_IMPORT_PATH.
set(INSTALL_QML_PREFIX "${QT6_INSTALL_QML}" CACHE STRING "QML import directory, relative to the prefix")

# Each module's code lives in its plugin itself (PLUGIN_TARGET is the
# target): one shared object, no second library of ours to find through an
# RPATH. A static backing library would make Qt build a static plugin as well.
function(myelin_module target uri dir)
    qt_add_qml_module(${target}
        URI ${uri}
        VERSION 1.0
        PLUGIN_TARGET ${target}
        OUTPUT_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/${dir}"
        SOURCES ${ARGN}
    )
    target_link_libraries(${target} PRIVATE Qt6::Core Qt6::DBus Qt6::Qml)

    qt_query_qml_module(${target}
        PLUGIN_TARGET plugin_target
        TARGET_PATH target_path
        QMLDIR qmldir
        TYPEINFO typeinfo
    )
    set(module_dir "${INSTALL_QML_PREFIX}/${target_path}")
    install(TARGETS ${plugin_target} LIBRARY DESTINATION "${module_dir}")
    install(FILES "${qmldir}" "${typeinfo}" DESTINATION "${module_dir}")
endfunction()

myelin_module(myelin_bluez Myelin.Bluez Myelin/Bluez pairingagent.h pairingagent.cpp)
myelin_module(myelin_logind Myelin.Logind Myelin/Logind logind.h logind.cpp)
myelin_module(myelin_keyboard Myelin.Keyboard Myelin/Keyboard keyboard.h keyboard.cpp)
# Qt's Wayland native interface (QT_CONFIG(wayland) in the code: without it the
# type builds and stays unavailable)
target_link_libraries(myelin_keyboard PRIVATE Qt6::Gui PkgConfig::WAYLAND_CLIENT PkgConfig::XKBCOMMON)
