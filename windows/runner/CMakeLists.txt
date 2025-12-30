cmake_minimum_required(VERSION 3.14)
project(runner LANGUAGES CXX)

# تعريف الملفات (تأكد أن compatibility.cpp موجود في نفس المجلد)
add_executable(${BINARY_NAME}
        "compatibility.cpp"
        "flutter_window.cpp"
        "main.cpp"
        "utils.cpp"
        "win32_window.cpp"
        "${FLUTTER_MANAGED_DIR}/generated_plugin_registrant.cc"
        "runner.exe.manifest"
)

# ==========================================================
#  تصحيح الاسم: استدعاء الدالة بنفس الاسم المعرف في الملف الرئيسي
# ==========================================================
APPLY_STANDARD_SETTINGS(${BINARY_NAME})
# ==========================================================

# إصلاح مسارات التضمين لملفات Flutter
target_include_directories(${BINARY_NAME} PRIVATE "${FLUTTER_MANAGED_DIR}")
target_include_directories(${BINARY_NAME} PRIVATE "${FLUTTER_MANAGED_DIR}/ephemeral")
target_include_directories(${BINARY_NAME} PRIVATE "${FLUTTER_MANAGED_DIR}/ephemeral/cpp_client_wrapper/include")

# ربط المكتبات
target_link_libraries(${BINARY_NAME} PRIVATE flutter flutter_wrapper_app)
target_link_libraries(${BINARY_NAME} PRIVATE windowsapp)

if(PLUGIN_BUNDLED_LIBRARIES)
    target_link_libraries(${BINARY_NAME} PRIVATE ${PLUGIN_BUNDLED_LIBRARIES})
endif()