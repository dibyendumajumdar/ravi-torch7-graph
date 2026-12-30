CMAKE_MINIMUM_REQUIRED(VERSION 3.12 FATAL_ERROR)
CMAKE_POLICY(VERSION 3.12)

INCLUDE(${CMAKE_INSTALL_PREFIX}/share/cmake/torch/TorchConfig.cmake)

SET(src)
FILE(GLOB luasrc *.lua)
SET(luasrc ${luasrc} test/test_graph.lua test/test_graphviz.lua)

ADD_TORCH_PACKAGE(graph "${src}" "${luasrc}" "General Graph Package")
