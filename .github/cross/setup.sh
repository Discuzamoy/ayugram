#!/bin/bash
# Prepares a Linux machine to build the macOS app. Runs after macos-cross-action, which brings
# the SDK, Swift and rcodesign, and after the libraries of the macOS build are unpacked.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$here/../.." && pwd)"
work="$RUNNER_TEMP/cross"
libraries="$GITHUB_WORKSPACE/Libraries"
qt="$(sed -n "s/.*\['QT'\] = '\(.*\)'/\1/p" "$repo/Telegram/build/qt_version.py")"
rust="$(sed -n "s/^rustToolchain = '\(.*\)'/\1/p" "$repo/Telegram/build/prepare/prepare.py")"
llvm="$(dirname "$(command -v swiftc)")"
mkdir -p "$work"

case "$(uname -m)" in
x86_64)
	qt_arch="linux desktop $qt linux_gcc_64"
	ccache=ccache-4.14.4-linux-x86_64-glibc
	sum=dbc51b98cf6813a9c46b410d1859a010043a20e161f762e483079f87af6f34ba
	;;
aarch64)
	qt_arch="linux_arm64 desktop $qt linux_gcc_arm64"
	ccache=ccache-4.14.4-linux-aarch64-glibc
	sum=c39dee23d2c9f65d1cfff62d44d93511d7f618978b4b436da806b137fe9799b4
	;;
esac

# Linux Qt links to OpenGL, and its shader compiler loads EGL. Swift's own LLD refuses to link for macOS.
sudo apt-get update -qq
sudo apt-get install -y -qq --no-install-recommends libegl1 libgl-dev libopengl-dev llvm lld-20 > "$work/apt.log" 2>&1 ||
	{ tail -30 "$work/apt.log"; exit 1; }

curl -sSfL --retry 5 -o "$work/ccache.tar.xz" \
	"https://github.com/ccache/ccache/releases/download/v4.14.4/$ccache.tar.xz"
echo "$sum  $work/ccache.tar.xz" | sha256sum -c -
tar -xf "$work/ccache.tar.xz" -C "$work"

# Qt's own programs in the libraries are for macOS, so those of the same version for Linux stand in.
python3 -m venv "$work/aqt"
"$work/aqt/bin/pip" -q install aqtinstall==3.3.0
# shellcheck disable=SC2086
"$work/aqt/bin/aqt" install-qt $qt_arch -O "$work/qt" -m qtshadertools \
	--archives qtbase icu qtsvg qtshadertools > "$work/aqt.log" 2>&1 || { tail -30 "$work/aqt.log"; exit 1; }
native="$(dirname "$(dirname "$(find "$work/qt" -name moc -type f)")")"
for folder in bin libexec; do
	for program in "$libraries/local/Qt-$qt/$folder"/*; do
		name="${program##*/}"
		[ -f "$native/$folder/$name" ] && [ -x "$native/$folder/$name" ] || continue
		option=
		# The app's Qt is built without zstd.
		[ "$name" != rcc ] || option=--no-zstd
		rm "$program"
		printf '#!/bin/sh\nexec "%s" %s "$@"\n' "$native/$folder/$name" "$option" > "$program"
		chmod +x "$program"
	done
done

cmake -S "$here/host" -B "$work/host" -GNinja -DCMAKE_BUILD_TYPE=Release -DCMAKE_PREFIX_PATH="$native" > "$work/host.log"
cmake --build "$work/host" >> "$work/host.log" 2>&1 || { tail -50 "$work/host.log"; exit 1; }

rustup toolchain install "$rust" --profile minimal --target aarch64-apple-darwin

# cached_cargo.py takes Rust from the libraries, where it is the one for macOS.
rm -rf "$GITHUB_WORKSPACE/ThirdParty/rust"
mkdir -p "$GITHUB_WORKSPACE/ThirdParty/rust"
ln -s "$HOME/.cargo" "$GITHUB_WORKSPACE/ThirdParty/rust/cargo"
ln -s "$HOME/.rustup" "$GITHUB_WORKSPACE/ThirdParty/rust/rustup"

# Clang looks for its macOS runtime among its own files.
runtime="$("$llvm/clang" -print-resource-dir)/lib/darwin"
mkdir -p "$runtime"
cp "$APPLE_CLANG_RT_OSX" "$runtime/libclang_rt.osx.a"

# Swift finds Apple's compatibility libraries, its own Clang headers and the module shims in one folder.
# With this SDK it looks for each shim module only in a folder of the same name.
swift="$work/swift"
mkdir -p "$swift"
ln -s "$APPLE_SWIFT_MACOSX_LIB" "$swift/macosx"
ln -s "$("$llvm/clang" -print-resource-dir)" "$swift/clang"
for name in shims $(sed -nE 's/^module ([A-Za-z_]+).*/\1/p' "$SDKROOT/usr/lib/swift/shims/module.modulemap"); do
	ln -s "$SDKROOT/usr/lib/swift/shims" "$swift/$name"
done

shims="$work/shims"
cp -R "$here/shims" "$shims"
ln -s "$llvm/llvm-objcopy" "$shims/strip"
ln -s "$llvm/llvm-objcopy" "$shims/install_name_tool"
ln -s "$(ls /usr/lib/llvm-*/bin/llvm-libtool-darwin | tail -1)" "$shims/libtool"

# The libraries remember where the macOS machine had them.
sudo mkdir -p /Users
[ -e /Users/runner ] || sudo ln -s "$HOME" /Users/runner

{
	echo "CROSS_SDK=$SDKROOT"
	echo "CROSS_LLVM=$llvm"
	echo "CROSS_LLVM_LIPO=$(ls /usr/lib/llvm-*/bin/llvm-lipo | tail -1)"
	echo "CROSS_SHIMS=$shims"
	echo "CROSS_SWIFT=$swift"
	echo "CROSS_LIBRARIES=$libraries"
	echo "CROSS_HOST_TOOLS=$work/host"
	echo "RUSTUP_TOOLCHAIN=$rust"
	echo "CC_aarch64_apple_darwin=$llvm/clang"
	echo "CXX_aarch64_apple_darwin=$llvm/clang++"
	echo "AR_aarch64_apple_darwin=$llvm/llvm-ar"
	echo "LANG=C.UTF-8"
} >> "$GITHUB_ENV"
{
	echo "$work/$ccache"
	echo "$shims"
} >> "$GITHUB_PATH"
"$llvm/clang" --version
