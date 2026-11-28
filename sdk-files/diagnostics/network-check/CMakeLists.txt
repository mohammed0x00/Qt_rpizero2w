cmake_minimum_required(VERSION 3.18)
project(QtNetworkCheck LANGUAGES CXX)
find_package(Qt6 6.8 REQUIRED COMPONENTS Core Network)
add_executable(qt-network-check main.cpp)
target_link_libraries(qt-network-check PRIVATE Qt6::Core Qt6::Network)
EOF
