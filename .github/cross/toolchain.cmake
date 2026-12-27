# Compiles for macOS on Linux with the Clang and Swift of swift.org and Ubuntu's LLD. setup.sh sets the CROSS_ variables.
set(CMAKE_SYSTEM_NAME Darwin)
set(CMAKE_SYSTEM_VERSION 21.0.0)
set(CMAKE_SYSTEM_PROCESSOR arm64)

set(cross_llvm $ENV{CROSS_LLVM})
set(cross_shims $ENV{CROSS_SHIMS})
set(cross_target arm64-apple-macosx12.0)

set(CMAKE_OSX_SYSROOT $ENV{CROSS_SDK} CACHE PATH "" FORCE)
set(CMAKE_OSX_ARCHITECTURES arm64 CACHE STRING "" FORCE)
set(CMAKE_OSX_DEPLOYMENT_TARGET 12.0 CACHE STRING "" FORCE)

set(CMAKE_C_COMPILER ${cross_llvm}/clang)
set(CMAKE_CXX_COMPILER ${cross_llvm}/clang++)
set(CMAKE_OBJC_COMPILER ${cross_llvm}/clang)
set(CMAKE_OBJCXX_COMPILER ${cross_llvm}/clang++)
set(CMAKE_Swift_COMPILER ${cross_shims}/swiftc)
foreach (language C CXX OBJC OBJCXX Swift)
    set(CMAKE_${language}_COMPILER_TARGET ${cross_target})
endforeach()

# The test program would be linked with Swift's own LLD. setup.sh tests the compiler without linking.
set(CMAKE_Swift_COMPILER_WORKS TRUE)

set(CMAKE_AR ${cross_llvm}/llvm-ar CACHE FILEPATH "")
set(CMAKE_RANLIB ${cross_llvm}/llvm-ranlib CACHE FILEPATH "")
set(CMAKE_NM ${cross_llvm}/llvm-nm CACHE FILEPATH "")
set(CMAKE_STRIP ${cross_shims}/strip CACHE FILEPATH "")
set(CMAKE_INSTALL_NAME_TOOL ${cross_shims}/install_name_tool CACHE FILEPATH "")

# A precompiled header with its time inside would never hit the compiler cache.
set(CMAKE_CXX_FLAGS_INIT "-Xclang -fno-pch-timestamp")
set(CMAKE_OBJCXX_FLAGS_INIT "-Xclang -fno-pch-timestamp")
set(CMAKE_EXE_LINKER_FLAGS_INIT "-B/usr/lib/llvm-20/bin -fuse-ld=lld -L$ENV{APPLE_SWIFT_MACOSX_LIB} -L$ENV{CROSS_SDK}/usr/lib/swift")

set(CMAKE_CROSSCOMPILING_EMULATOR ${CMAKE_CURRENT_LIST_DIR}/emulator.sh)

set(CMAKE_FIND_ROOT_PATH $ENV{CROSS_SDK} $ENV{CROSS_LIBRARIES})
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)
