cmake_minimum_required(VERSION 3.21)

project(omapress VERSION 0.1.0 LANGUAGES CXX)

include(GNUInstallDirs)

find_package(Fcitx5Core 5.1 REQUIRED)

add_library(omapress MODULE
  src/character_map.cpp
  src/omapress.cpp
  src/selection_keys.cpp
)

target_compile_features(omapress PRIVATE cxx_std_20)
target_compile_options(omapress PRIVATE -Wall -Wextra)
target_link_libraries(omapress PRIVATE Fcitx5::Core)
set_target_properties(omapress PROPERTIES
  PREFIX "lib"
  OUTPUT_NAME "omapress"
)

configure_file(data/omapress.conf.in omapress.conf @ONLY)

install(TARGETS omapress
  LIBRARY DESTINATION "${FCITX_INSTALL_ADDONDIR}"
)
install(FILES "${CMAKE_CURRENT_BINARY_DIR}/omapress.conf"
  DESTINATION "${FCITX_INSTALL_PKGDATADIR}/addon"
)
install(PROGRAMS bin/omapress-settings
  DESTINATION "${CMAKE_INSTALL_BINDIR}"
)
install(FILES data/omapress-settings.desktop
  DESTINATION "${CMAKE_INSTALL_DATADIR}/applications"
)

include(CTest)
if(BUILD_TESTING)
  add_executable(character_map_test
    tests/character_map_test.cpp
    src/character_map.cpp
    src/selection_keys.cpp
  )
  target_compile_features(character_map_test PRIVATE cxx_std_20)
  target_include_directories(character_map_test PRIVATE src)
  target_link_libraries(character_map_test PRIVATE Fcitx5::Core)
  add_test(NAME character_map COMMAND character_map_test)
endif()
