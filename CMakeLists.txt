cmake_minimum_required(VERSION 3.21)
# The release version: the one VERSION file every package reads
file(STRINGS "${CMAKE_CURRENT_SOURCE_DIR}/VERSION" myelin_version LIMIT_COUNT 1)
project(myelin VERSION ${myelin_version} LANGUAGES NONE)
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS VERSION)

# myelin's install, for every distro and Nix (nix/package.nix builds through
# it too):
#   bin/myelin                    the launcher (packaging/myelin.in)
#   share/myelin/                 the shell (QS_CONFIG_PATH), with its
#                                 generated files and fonts.conf
#   share/myelin/fonts/           the bundled fonts, when
#                                 MYELIN_FONTS_DIR names them (and
#                                 MYELIN_FONTS_COPY is on)
#   <Qt's QML folder>/Myelin/...  the native QML modules (plugin/)
#   lib/systemd/user/myelin.service
#   share/licenses/myelin/        LICENSE, the icons' LUCIDE-LICENSE and,
#                                 with the fonts copied, their OFL.txt
# Every path written into an installed file is absolute and fixed here, at
# configure time: set CMAKE_INSTALL_PREFIX when configuring.

option(MYELIN_PLUGIN "Build and install the native QML modules (plugin/)" ON)
if(MYELIN_PLUGIN)
    enable_language(CXX)
endif()
include(GNUInstallDirs)
find_package(Python3 REQUIRED COMPONENTS Interpreter)

set(QUICKSHELL "quickshell" CACHE STRING "The quickshell the launcher runs (a name looked up on PATH, or a path)")
set(MYELIN_QML_DIR "" CACHE PATH "Where the launcher finds the Myelin.* QML modules (default: where MYELIN_PLUGIN installs them)")
set(MYELIN_PATH "" CACHE STRING "Folders (colon-separated) the launcher puts in front of PATH; empty: the shell's tools come from the system's PATH")
set(MYELIN_QT_PLUGIN_PATH "" CACHE STRING "Folders (colon-separated) the launcher puts in front of QT_PLUGIN_PATH; empty: the system's Qt plugins")
set(MYELIN_FONTS_DIR "" CACHE STRING "Folders (a CMake list) with the bundled fonts (Adwaita Sans and Mono); empty: none bundled, the system's fonts")
option(MYELIN_FONTS_COPY "Copy the font files of MYELIN_FONTS_DIR into share/myelin/fonts (off: fonts.conf names the folders as they are)" ON)
set(MYELIN_SYSTEMD_USER_UNIT_DIR "lib/systemd/user" CACHE STRING "Where myelin.service goes (relative: to the prefix)")

# The keyboard layouts' rules (xkeyboard-config) the layouts' short names
# come from
find_package(PkgConfig QUIET)
if(PKG_CONFIG_FOUND)
    pkg_get_variable(xkb_base xkeyboard-config xkb_base)
endif()
if(xkb_base)
    set(xkb_rules_default "${xkb_base}/rules")
else()
    set(xkb_rules_default "/usr/share/X11/xkb/rules")
endif()
set(XKB_RULES_DIR "${xkb_rules_default}" CACHE PATH "xkeyboard-config's rules folder (evdev.xml)")
if(NOT EXISTS "${XKB_RULES_DIR}/evdev.xml")
    message(FATAL_ERROR "No ${XKB_RULES_DIR}/evdev.xml: install xkeyboard-config or set XKB_RULES_DIR")
endif()
set(xkb_rules "${XKB_RULES_DIR}/evdev.xml")
if(EXISTS "${XKB_RULES_DIR}/evdev.extras.xml")
    list(APPEND xkb_rules "${XKB_RULES_DIR}/evdev.extras.xml")
endif()

if(MYELIN_PLUGIN)
    add_subdirectory(plugin)
    if(NOT MYELIN_QML_DIR)
        cmake_path(ABSOLUTE_PATH INSTALL_QML_PREFIX BASE_DIRECTORY "${CMAKE_INSTALL_PREFIX}"
            OUTPUT_VARIABLE MYELIN_QML_DIR)
    endif()
elseif(NOT MYELIN_QML_DIR)
    message(FATAL_ERROR "MYELIN_PLUGIN is off: set MYELIN_QML_DIR to the QML folder that has Myelin/Bluez, Myelin/Logind and Myelin/Keyboard")
endif()

# The paths the launcher, fonts.conf and the unit hold, absolute
set(MYELIN_SHELL_DIR "${CMAKE_INSTALL_FULL_DATADIR}/myelin")
set(MYELIN_LAUNCHER "${CMAKE_INSTALL_FULL_BINDIR}/myelin")

# The shell, staged in the build folder with its generated files written
# afresh (a stale commit can't ship): the module list, the module panels'
# views, the modules' bar parts and Main.qml (nix/modules/gen.py, which also refuses a
# module that breaks its rules), the commands the shell checks at start (packaging/deps.py) and the
# keyboard layouts' short names ("English (US)" -> "en") for services/Xkb.qml
# (nix/xkb-layouts.py). Python runs only here, at build time.
set(stage "${CMAKE_CURRENT_BINARY_DIR}/shell")
set(deps_json "${CMAKE_CURRENT_SOURCE_DIR}/packaging/deps.json")
file(GLOB_RECURSE shell_files CONFIGURE_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/shell/*")
# The file list itself, rewritten only when it changes (a file added, removed
# or renamed: CONFIGURE_DEPENDS re-runs the configure), so such a change
# restages too, not only a newer file. The stage starts from an empty folder.
list(JOIN shell_files "\n" shell_list)
file(CONFIGURE OUTPUT "${stage}-files.txt" CONTENT "${shell_list}\n" @ONLY)
add_custom_command(
    OUTPUT "${stage}.stamp"
    COMMAND "${CMAKE_COMMAND}" -E rm -rf "${stage}"
    COMMAND "${CMAKE_COMMAND}" -E copy_directory "${CMAKE_CURRENT_SOURCE_DIR}/shell" "${stage}"
    COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/nix/modules/gen.py" --deps "${deps_json}" "${stage}"
    COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/packaging/deps.py" --deps "${deps_json}"
        --qml "${stage}/generated/Deps.qml"
    COMMAND "${Python3_EXECUTABLE}" "${CMAKE_CURRENT_SOURCE_DIR}/nix/xkb-layouts.py"
        "${stage}/services/xkb-layouts.json" ${xkb_rules}
    COMMAND "${CMAKE_COMMAND}" -E touch "${stage}.stamp"
    DEPENDS ${shell_files} "${stage}-files.txt" "${deps_json}" ${xkb_rules}
        "${CMAKE_CURRENT_SOURCE_DIR}/nix/modules/gen.py" "${CMAKE_CURRENT_SOURCE_DIR}/nix/modules/coupled.txt"
        "${CMAKE_CURRENT_SOURCE_DIR}/packaging/deps.py" "${CMAKE_CURRENT_SOURCE_DIR}/nix/xkb-layouts.py"
    COMMENT "Staging the shell with its generated files"
    VERBATIM
)
add_custom_target(myelin-shell ALL DEPENDS "${stage}.stamp")
install(DIRECTORY "${stage}/" DESTINATION "${CMAKE_INSTALL_DATADIR}/myelin" USE_SOURCE_PERMISSIONS)

# The island's default fonts (Adwaita Sans and Mono), for the shell only: the
# launcher points FONTCONFIG_FILE at share/myelin/fonts.conf, which includes
# the system's /etc/fonts/fonts.conf (the user's fonts and settings) and adds
# the bundled fonts' folders. Not a QML FontLoader: that registers only the
# first face of a font file, and Adwaita Sans is a variable font whose bold
# and semibold are named instances in the same file.
set(font_dirs "")
if(MYELIN_FONTS_DIR)
    if(MYELIN_FONTS_COPY)
        set(font_files "")
        foreach(dir IN LISTS MYELIN_FONTS_DIR)
            file(GLOB_RECURSE found "${dir}/*.ttf" "${dir}/*.otf" "${dir}/*.ttc")
            list(APPEND font_files ${found})
        endforeach()
        if(NOT font_files)
            message(FATAL_ERROR "MYELIN_FONTS_DIR (${MYELIN_FONTS_DIR}) has no .ttf, .otf or .ttc files")
        endif()
        install(FILES ${font_files} DESTINATION "${CMAKE_INSTALL_DATADIR}/myelin/fonts")
        install(FILES packaging/fonts/OFL.txt DESTINATION "${CMAKE_INSTALL_DATADIR}/licenses/myelin")
        set(font_dirs "${MYELIN_SHELL_DIR}/fonts")
    else()
        set(font_dirs "${MYELIN_FONTS_DIR}")
    endif()
endif()
set(MYELIN_FONT_DIR_LINES "")
foreach(dir IN LISTS font_dirs)
    string(APPEND MYELIN_FONT_DIR_LINES "  <dir>${dir}</dir>\n")
endforeach()
configure_file(packaging/fonts.conf.in fonts.conf @ONLY)
install(FILES "${CMAKE_CURRENT_BINARY_DIR}/fonts.conf" DESTINATION "${CMAKE_INSTALL_DATADIR}/myelin")

# The launcher and the systemd user unit
configure_file(packaging/myelin.in myelin @ONLY)
install(PROGRAMS "${CMAKE_CURRENT_BINARY_DIR}/myelin" DESTINATION "${CMAKE_INSTALL_BINDIR}")
configure_file(packaging/myelin.service.in myelin.service @ONLY)
install(FILES "${CMAKE_CURRENT_BINARY_DIR}/myelin.service" DESTINATION "${MYELIN_SYSTEMD_USER_UNIT_DIR}")

install(FILES LICENSE shell/theme/LUCIDE-LICENSE DESTINATION "${CMAKE_INSTALL_DATADIR}/licenses/myelin")
