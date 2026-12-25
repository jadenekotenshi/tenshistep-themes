# The same code twice: grey as in 4.2, and brushed steel.
foreach(name org.tenshistep.decoration org.tenshistep.metal)
    kcoreaddons_add_plugin(${name} SOURCES decoration.cpp INSTALL_NAMESPACE org.kde.kdecoration3)
    target_include_directories(${name} PRIVATE ..)
    target_link_libraries(${name} PRIVATE Qt6::Gui KF6::CoreAddons KDecoration3::KDecoration)
    set_target_properties(${name} PROPERTIES PREFIX "")
endforeach()
target_compile_definitions(org.tenshistep.metal PRIVATE TENSHISTEP_METAL)
qt_add_resources(org.tenshistep.metal grain PREFIX /tenshistep BASE ../art FILES ../art/grain.png)
