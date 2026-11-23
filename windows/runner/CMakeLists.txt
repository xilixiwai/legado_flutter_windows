cmake_minimum_required(VERSION 3.14)
project(runner LANGUAGES CXX)

# Define the application target. To change its name, change BINARY_NAME in the
# top-level CMakeLists.txt, not the value here, or `flutter run` will no longer
# work.
#
# Any new source files that you add to the application should be added here.
add_executable(${BINARY_NAME} WIN32
  "book_drop.cpp"
  "close_diagnostics.cpp"
  "flutter_window.cpp"
  "native_window_theme.cpp"
  "main.cpp"
  "utils.cpp"
  "win32_window.cpp"
  "${FLUTTER_MANAGED_DIR}/generated_plugin_registrant.cc"
  "Runner.rc"
  "runner.exe.manifest"
)

# Apply the standard set of build settings. This can be removed for applications
# that need different build settings.
apply_standard_settings(${BINARY_NAME})

# Add preprocessor definitions for the build version.
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION=\"${FLUTTER_VERSION}\"")
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION_MAJOR=${FLUTTER_VERSION_MAJOR}")
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION_MINOR=${FLUTTER_VERSION_MINOR}")
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION_PATCH=${FLUTTER_VERSION_PATCH}")
target_compile_definitions(${BINARY_NAME} PRIVATE "FLUTTER_VERSION_BUILD=${FLUTTER_VERSION_BUILD}")

# Disable Windows macros that collide with C++ standard library functions.
target_compile_definitions(${BINARY_NAME} PRIVATE "NOMINMAX")

# Add dependency libraries and include directories. Add any application-specific
# dependencies here.
target_link_libraries(${BINARY_NAME} PRIVATE flutter flutter_wrapper_app)
target_link_libraries(${BINARY_NAME} PRIVATE "dwmapi.lib")
target_link_libraries(${BINARY_NAME} PRIVATE "shell32.lib" "comctl32.lib")
target_include_directories(${BINARY_NAME} PRIVATE "${CMAKE_SOURCE_DIR}")

# Run the Flutter tool portions of the build. This must not be removed.
add_dependencies(${BINARY_NAME} flutter_assemble)
# 复制 sqlite3.dll 到输出目录
file(COPY ${CMAKE_CURRENT_SOURCE_DIR}/sqlite3.dll DESTINATION ${CMAKE_BINARY_DIR}/runner/Debug)
# Native companion-process proof of concept. It has no runtime dependency on Flutter.
add_executable(legado_overlay_poc WIN32
  "${CMAKE_CURRENT_SOURCE_DIR}/../../native/overlay_poc/main.cpp"
  "${CMAKE_CURRENT_SOURCE_DIR}/../../native/overlay_poc/ipc_pipe.cpp"
)

apply_standard_settings(legado_overlay_poc)
target_compile_definitions(legado_overlay_poc PRIVATE "NOMINMAX")
target_link_libraries(legado_overlay_poc PRIVATE "user32.lib" "gdi32.lib" "advapi32.lib")
set_target_properties(legado_overlay_poc PROPERTIES FOLDER "tools")
