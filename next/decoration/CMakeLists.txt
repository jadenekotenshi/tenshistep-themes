kcoreaddons_add_plugin(org.tenshistep.decoration SOURCES decoration.cpp INSTALL_NAMESPACE org.kde.kdecoration3)
target_include_directories(org.tenshistep.decoration PRIVATE ..)
target_link_libraries(org.tenshistep.decoration PRIVATE Qt6::Gui KF6::CoreAddons KDecoration3::KDecoration)
set_target_properties(org.tenshistep.decoration PROPERTIES PREFIX "")
