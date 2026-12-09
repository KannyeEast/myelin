cmake_minimum_required(VERSION 3.21)
project(myelin-bluez LANGUAGES CXX)

# QML module Myelin.Bluez: the BlueZ pairing agent the shell provides
# (shell/services/Bluez.qml is its only user).
find_package(Qt6 6.5 REQUIRED COMPONENTS Core DBus Qml)
qt_standard_project_setup(REQUIRES 6.5)
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
include(GNUInstallDirs)

# Where the module lands under the prefix; nix/package.nix puts this
# directory on QML_IMPORT_PATH.
set(INSTALL_QML_PREFIX "${CMAKE_INSTALL_LIBDIR}/qt-6/qml" CACHE STRING "QML import directory, relative to the prefix")

# The module's code lives in the plugin itself (PLUGIN_TARGET is the target):
# one shared object, no second library of ours to find through an RPATH.
# A static backing library would make Qt build a static plugin as well.
qt_add_qml_module(myelin_bluez
    URI Myelin.Bluez
    VERSION 1.0
    PLUGIN_TARGET myelin_bluez
    OUTPUT_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}/Myelin/Bluez"
    SOURCES pairingagent.h pairingagent.cpp
)
target_link_libraries(myelin_bluez PRIVATE Qt6::Core Qt6::DBus Qt6::Qml)

qt_query_qml_module(myelin_bluez
    PLUGIN_TARGET plugin_target
    TARGET_PATH target_path
    QMLDIR qmldir
    TYPEINFO typeinfo
)
set(module_dir "${INSTALL_QML_PREFIX}/${target_path}")
install(TARGETS ${plugin_target} LIBRARY DESTINATION "${module_dir}")
install(FILES "${qmldir}" "${typeinfo}" DESTINATION "${module_dir}")
