#!/usr/bin/env bash

## A script for creating Ubuntu bootstraps for Wine compilation.
##
## debootstrap and perl are required
## root rights are required
##
## About 5.5 GB of free space is required
## And additional 2.5 GB is required for Wine compilation

if [ "$EUID" != 0 ]; then
	echo "This script requires root rights!"
	exit 1
fi

if ! command -v debootstrap 1>/dev/null || ! command -v perl 1>/dev/null; then
	echo "Please install debootstrap and perl and run the script again"
	exit 1
fi

# Keep in mind that although you can choose any version of Ubuntu/Debian
# here, but this script has only been tested with Ubuntu 18.04 Bionic
export CHROOT_DISTRO="bionic"
# France: choose the one below
export CHROOT_MIRROR="https://bouyguestelecom.ubuntu.lafibre.info/ubuntu/"
#export CHROOT_MIRROR="https://archive.ubuntu.com/ubuntu/"

# Set your preferred path for storing chroots
# Also don't forget to change the path to the chroots in the build_wine.sh
# script, if you are going to use it
export MAINDIR=/opt/chroots
export CHROOT_X64="${MAINDIR}"/${CHROOT_DISTRO}64_ge-proton

prepare_chroot () {
	CHROOT_PATH="${CHROOT_X64}"

	echo "Unmount chroot directories. Just in case."
	umount -Rl "${CHROOT_PATH}"

	echo "Mount directories for chroot"
	mount --bind "${CHROOT_PATH}" "${CHROOT_PATH}"
	mount -t proc /proc "${CHROOT_PATH}"/proc
	mount --bind /sys "${CHROOT_PATH}"/sys
	mount --make-rslave "${CHROOT_PATH}"/sys
	mount --bind /dev "${CHROOT_PATH}"/dev
	mount --bind /dev/pts "${CHROOT_PATH}"/dev/pts
	mount --bind /dev/shm "${CHROOT_PATH}"/dev/shm
	mount --make-rslave "${CHROOT_PATH}"/dev

	rm -f "${CHROOT_PATH}"/etc/resolv.conf
	cp /etc/resolv.conf "${CHROOT_PATH}"/etc/resolv.conf

	echo "Chrooting into ${CHROOT_PATH}"
	chroot "${CHROOT_PATH}" /usr/bin/env LANG=en_US.UTF-8 TERM=xterm PATH="/bin:/sbin:/usr/bin:/usr/sbin:/usr/local/bin:/usr/RosBE/bin" /opt/prepare_chroot.sh

	echo "Unmount chroot directories"
	umount -l "${CHROOT_PATH}"
	umount "${CHROOT_PATH}"/proc
	umount "${CHROOT_PATH}"/sys
	umount "${CHROOT_PATH}"/dev/pts
	umount "${CHROOT_PATH}"/dev/shm
	umount "${CHROOT_PATH}"/dev
}

create_build_scripts () {
	cat <<EOF > "${MAINDIR}"/prepare_chroot.sh
#!/bin/bash
#
# We choose PPAs from Savour1's repositories because it provides
# - package for pipewirer is recent
# - its FFmeg version (4.4.X) is recent
#
apt-get update
apt-get -y install nano
apt-get -y install locales
echo ru_RU.UTF_8 UTF-8 >> /etc/locale.gen
echo en_US.UTF_8 UTF-8 >> /etc/locale.gen
locale-gen
echo deb '${CHROOT_MIRROR}' ${CHROOT_DISTRO} main universe > /etc/apt/sources.list
echo deb '${CHROOT_MIRROR}' ${CHROOT_DISTRO}-updates main universe >> /etc/apt/sources.list
echo deb '${CHROOT_MIRROR}' ${CHROOT_DISTRO}-security main universe >> /etc/apt/sources.list
echo deb-src '${CHROOT_MIRROR}' ${CHROOT_DISTRO} main universe >> /etc/apt/sources.list
echo deb-src '${CHROOT_MIRROR}' ${CHROOT_DISTRO}-updates main universe >> /etc/apt/sources.list
echo deb-src '${CHROOT_MIRROR}' ${CHROOT_DISTRO}-security main universe >> /etc/apt/sources.list

sort -u /etc/apt/sources.list > /tmp/sources.list && mv /tmp/sources.list /etc/apt/sources.list

function install_buildenv() {
	export DEBIAN_FRONTEND=noninteractive
	apt-get update
	apt-get -y upgrade
	apt-get -y dist-upgrade
	apt-get -y install software-properties-common
	add-apt-repository -y multiverse
	add-apt-repository -y ppa:ubuntu-toolchain-r/test
	add-apt-repository -y ppa:cybermax-dexter/mingw-w64-backport
  	add-apt-repository -y ppa:savoury1/graphics
	add-apt-repository -y ppa:savoury1/display
  	add-apt-repository -y ppa:savoury1/multimedia
  	add-apt-repository -y ppa:savoury1/ffmpeg4
	add-apt-repository -y ppa:savoury1/backports
	add-apt-repository -y ppa:savoury1/python
	add-apt-repository -y ppa:savoury1/build-tools
  	apt-get update
  	apt-get upgrade -y && apt-get dist-upgrade -y

	# Let's perform a default install with default packages even if we will re-build some of them
	apt build-dep ffmpeg -y
	apt install -y libpipewire-0.3-dev libvulkan-dev libpcap-dev libxcomposite-dev libwayland-dev gcc-11 g++-11 flex bison
	apt-get install libgstreamer1.0-dev libgstreamer-plugins-base1.0-dev libgstreamer-plugins-good1.0-dev -y
	apt-get install libcapi20-dev libpcsclite-dev libusb-1.0-0-dev samba-dev -y
	apt install libcups2-dev libcupsfilters-dev -y
	apt install libgcrypt20-dev libgcrypt11-dev libcrypto++-dev libgpg-error-dev  -y
	apt install libgphoto2-dev -y
	apt install  vim m4 texinfo bison flex make zlib1g-dev autoconf libzstd-dev automake libtool time -y
	apt install wget libncurses5-dev build-essential zlib1g-dev libgdbm-compat-dev libgdbm-dev libnss3-dev libssl-dev libreadline-dev libffi-dev libsqlite3-dev libbz2-dev pkg-config -y
	apt install -y meson nasm yasm
	apt install -y libxcb-xkb-dev libsane-dev libv4l-dev
	
	# Choosing to point to version Gcc-11 serie by default. That should do it even if the compiler is a little bit outdated
        vers=11; update-alternatives \
        --install /usr/bin/gcc gcc /usr/bin/gcc-"\${vers}" "\${vers}"0 \
        --slave /usr/bin/x86_64-linux-gnu-gcc x86_64-linux-gnu-gcc /usr/bin/x86_64-linux-gnu-gcc-"\${vers}" \
        --slave /usr/bin/g++ g++ /usr/bin/g++-"\${vers}" \
        --slave /usr/bin/x86_64-linux-gnu-g++ x86_64-linux-gnu-g++ /usr/bin/x86_64-linux-gnu-g++-"\${vers}" \
        --slave /usr/bin/x86_64-linux-gnu-cpp x86_64-linux-gnu-cpp /usr/bin/x86_64-linux-gnu-cpp-"\${vers}" \
        --slave /usr/bin/gcc-ar gcc-ar /usr/bin/gcc-ar-"\${vers}" \
        --slave /usr/bin/x86_64-linux-gnu-gcc-ar x86_64-linux-gnu-gcc-ar /usr/bin/x86_64-linux-gnu-gcc-ar-"\${vers}" \
        --slave /usr/bin/gcc-nm gcc-nm /usr/bin/gcc-nm-"\${vers}" \
        --slave /usr/bin/x86_64-linux-gnu-gcc-nm x86_64-linux-gnu-gcc-nm /usr/bin/x86_64-linux-gnu-gcc-nm-"\${vers}" \
        --slave /usr/bin/gcc-ranlib gcc-ranlib /usr/bin/gcc-ranlib-"\${vers}" \
        --slave /usr/bin/x86_64-linux-gnu-gcc-ranlib x86_64-linux-gnu-gcc-ranlib /usr/bin/x86_64-linux-gnu-gcc-ranlib-"\${vers}" \
        --slave /usr/bin/gcov gcov /usr/bin/gcov-"\${vers}" \
        --slave /usr/bin/x86_64-linux-gnu-gcov x86_64-linux-gnu-gcov /usr/bin/x86_64-linux-gnu-gcov-"\${vers}" \
        --slave /usr/bin/gcov-dump gcov-dump /usr/bin/gcov-dump-"\${vers}" \
        --slave /usr/bin/x86_64-linux-gnu-gcov-dump x86_64-linux-gnu-gcov-dump /usr/bin/x86_64-linux-gnu-gcov-dump-"\${vers}" \
        --slave /usr/bin/gcov-tool gcov-tool /usr/bin/gcov-tool-"\${vers}" \
        --slave /usr/bin/x86_64-linux-gnu-gcov-tool x86_64-linux-gnu-gcov-tool /usr/bin/x86_64-linux-gnu-gcov-tool-"\${vers}" \
        --slave /usr/bin/lto-dump lto-dump /usr/bin/lto-dump-"\${vers}" \
        --slave /usr/bin/x86_64-linux-gnu-lto-dump x86_64-linux-gnu-lto-dump /usr/bin/x86_64-linux-gnu-lto-dump-"\${vers}"

	apt install mesa-opencl-icd cmake git -y
	apt install ocl-icd-libopencl1 ocl-icd-opencl-dev clinfo -y
	apt install libgraphene-1.0-dev libxcb-glx0-dev libjsoncpp-dev -y

#---------------------------
export PATH=/usr/local/bin/:\$PATH CFLAGS=-O2 CXXFLAGS=-O2 

wayland_version=1.26.0;
wayland_protocols_version=1.49;
libpcap_version=1.11.1;
libgpg_error_version=1.59;
libgcrypt_version=1.10.4;
libxkbcommon_version=d1442aaa6b635551182e83c3b55037f4c118c962;
openssl_version=4.1.1;
nasm_version=3.02;

mkdir -pv /opt/builds

cd /opt/builds

wget -O libxkbcommon.tar.gz https://github.com/xkbcommon/libxkbcommon/archive/\${libxkbcommon_version}/libxkbcommon-\${libxkbcommon_version}.tar.gz
wget -O wayland.tar.xz https://gitlab.freedesktop.org/wayland/wayland/-/releases/\${wayland_version}/downloads/wayland-\${wayland_version}.tar.xz
wget -O wayland-protocols.tar.xz https://gitlab.freedesktop.org/wayland/wayland-protocols/-/releases/\${wayland_protocols_version}/downloads/wayland-protocols-\${wayland_protocols_version}.tar.xz
wget -O libpcap.tar.gz https://www.tcpdump.org/release/libpcap-\${libpcap_version}.tar.gz
wget -O libgpg-error.tar.bz2 https://www.gnupg.org/ftp/gcrypt/libgpg-error/libgpg-error-\${libgpg_error_version}.tar.bz2
wget -O libgcrypt.tar.bz2 https://www.gnupg.org/ftp/gcrypt/libgcrypt/libgcrypt-\${libgcrypt_version}.tar.bz2
wget -O openssl.tar.gz https://github.com/openssl/openssl/releases/download/openssl-\${openssl_version}/openssl-\${openssl_version}.tar.gz
wget -O nasm.tar.gz https://www.nasm.us/pub/nasm/releasebuilds/\${nasm_version}/nasm-\${nasm_version}.tar.gz

tar xf nasm.tar.gz
tar xf libxkbcommon.tar.gz
tar xf wayland-protocols.tar.xz
tar xf wayland.tar.xz
tar xf libpcap.tar.gz
tar xf libgpg-error.tar.bz2
tar xf libgcrypt.tar.bz2
tar xf openssl.tar.gz

# Nasm ---------------------------------------------------------------------------------------------------------------------------------
cd /opt/builds
cd nasm-\${nasm_version}
./autogen.sh
mkdir build && cd build
../configure --prefix=/usr/ --libdir=/usr/lib/x86_64-linux-gnu --enable-lto
make -j\$(nproc) && make install

# Yasm ---------------------------------------------------------------------------------------------------------------------------------
cd /opt/builds
git clone --recursive https://github.com/yasm/yasm.git
cd yasm/
./autogen.sh
./configure --prefix=/usr/ --libdir=/usr/lib/x86_64-linux-gnu
make -j\$(nproc) && make install

# Wayland -- required by Wine. Package provided by default is outdated ------------------------------------------------------------------
cd /opt/builds
cd wayland-\${wayland_version}
meson setup build --prefix=/usr/ --libdir=/usr/lib/x86_64-linux-gnu/  -Ddocumentation=false
meson compile -C build
meson install -C build

# Wayland protocols -- required by Wine. Package provided by default is outdated --------------------------------------------------------
cd /opt/builds
cd wayland-protocols-\${wayland_protocols_version}
meson setup build --prefix=/usr/ --libdir=/usr/lib/x86_64-linux-gnu/
meson compile -C build
meson install -C build

# Vulkan-SDK 1.4.363.0 -----------------------------------------------------------------------------------------------------------------
# Source https://glfs-book.github.io/glfs/core/vulkan-sdk.html
cd /opt/builds
#wget http://techer.pascal.free.fr/download/vulkan-sdk-1.4.363.0--ubuntu-18.04-amd64.tar.xz
#tar xf vulkan-sdk-1.4.363.0--ubuntu-18.04-amd64.tar.xz -C /

cat > vulkan-sdk-1.4.363.0-list << __EOF__
Vulkan-Headers/archive/vulkan-sdk-1.4.363.0/Vulkan-Headers-vulkan-sdk-1.4.363.0.tar.gz
Vulkan-Loader/archive/vulkan-sdk-1.4.363.0/Vulkan-Loader-vulkan-sdk-1.4.363.0.tar.gz
Vulkan-Utility-Libraries/archive/vulkan-sdk-1.4.363.0/Vulkan-Utility-Libraries-vulkan-sdk-1.4.363.0.tar.gz
Vulkan-Tools/archive/vulkan-sdk-1.4.363.0/Vulkan-Tools-vulkan-sdk-1.4.363.0.tar.gz
SPIRV-Headers/archive/vulkan-sdk-1.4.363.0/SPIRV-Headers-vulkan-sdk-1.4.363.0.tar.gz
SPIRV-Tools/archive/vulkan-sdk-1.4.363.0/SPIRV-Tools-vulkan-sdk-1.4.363.0.tar.gz
glslang/archive/vulkan-sdk-1.4.363.0/glslang-vulkan-sdk-1.4.363.0.tar.gz
__EOF__

mkdir vulkan-sdk-1.4.363.0 && cd vulkan-sdk-1.4.363.0 
grep -v '^#' ../vulkan-sdk-1.4.363.0-list | wget -i- -c -B https://github.com/KhronosGroup/

for package in {Vulkan-{Headers,Loader,Utility-Libraries,Tools},SPIRV-{Headers,Tools},glslang}
do
  longpackage=\$package-vulkan-sdk-1.4.363.0.tar.?z*
  packagedir=\${longpackage%.tar.?z*}
  tar -xf \$longpackage
  pushd \$packagedir
    mkdir build
    cd    build
    case \$package in
      SPIRV-Tools )
        cmake -D CMAKE_INSTALL_PREFIX=/usr     \
              -D CMAKE_BUILD_TYPE=Release      \
              -D SPIRV_WERROR=OFF              \
              -D BUILD_SHARED_LIBS=ON          \
              -D SPIRV_TOOLS_BUILD_STATIC=OFF  \
              -D SPIRV-Headers_SOURCE_DIR=/usr \
              -G Ninja ..
      ;;
      glslang )
        cmake -D CMAKE_INSTALL_PREFIX=/usr     \
              -D CMAKE_BUILD_TYPE=Release      \
              -D ALLOW_EXTERNAL_SPIRV_TOOLS=ON \
              -D BUILD_SHARED_LIBS=ON          \
              -D GLSLANG_TESTS=OFF             \
              -G Ninja ..
      ;;
      * )
        cmake -D CMAKE_INSTALL_PREFIX=/usr     \
              -D CMAKE_BUILD_TYPE=Release      \
              -D CMAKE_SKIP_INSTALL_RPATH=ON   \
              -G Ninja ..
      ;;
    esac
    ninja
    ninja install
  popd
  rm -rf \$packagedir
done

# glslc is required by a couple of packages: OpenXR, FFmpeg...
wget https://github.com/google/shaderc/archive/v2026.4/shaderc-2026.4.tar.gz
tar xf shaderc-2026.4.tar.gz && cd shaderc-2026.4/
sed '/build-version/d'   -i glslc/CMakeLists.txt            &&
sed '/third_party/d'     -i CMakeLists.txt                  &&
sed 's|SPIRV|glslang/&|' -i libshaderc_util/src/compiler.cc &&
echo '"2026.4"' > glslc/src/build-version.inc
mkdir build &&
cd    build &&
cmake -D CMAKE_INSTALL_PREFIX=/usr \
      -D CMAKE_BUILD_TYPE=Release  \
      -D SHADERC_SKIP_TESTS=ON     \
      -G Ninja .. && ninja && ninja install


# OpenCL-SDK-2026.05.29 -----------------------------------------------------------------------------------------------------
# Source: https://glfs-book.github.io/glfs/core/opencl-sdk.html
cd /opt/builds

cat > opencl-sdk-list-2026.05.29 << __EOF__
OpenCL-Headers/archive/v2026.05.29/OpenCL-Headers-2026.05.29.tar.gz
OpenCL-CLHPP/archive/v2026.05.29/OpenCL-CLHPP-2026.05.29.tar.gz
OpenCL-ICD-Loader/archive/v2026.05.29/OpenCL-ICD-Loader-2026.05.29.tar.gz
__EOF__

mkdir opencl-sdk-2026.05.29 &&
cd    opencl-sdk-2026.05.29 &&
grep -v '^#' ../opencl-sdk-list-2026.05.29 | wget -i- -c -B https://github.com/KhronosGroup/

for package in OpenCL-{Headers,CLHPP,ICD-Loader}
do
  longpackage=\$package-2026.05.29.tar.?z*
  packagedir=\${longpackage%.tar.?z*}
  tar -xf \$longpackage
  pushd \$packagedir
    mkdir build
    cd    build
    cmake -D CMAKE_INSTALL_PREFIX=/usr \
          -D CMAKE_BUILD_TYPE=Release  \
          -D BUILD_TESTING=OFF         \
          -D BUILD_EXAMPLES=OFF        \
          -G Ninja ..
    ninja
    ninja install
  popd
  rm -rf \$packagedir
done

# libxkbcommon -- required by Wine. Package provided by default is outdated -------------------------------------------------------------
cd /opt/builds
cd libxkbcommon-\${libxkbcommon_version}
wget -qO- https://www.linuxfromscratch.org/glfs/view/dev/download/libxkbcommon/libxkbcommon-d1442a-upstream_fix-1.patch | patch -tNp1
meson setup build -Denable-docs=false --prefix=/usr/ --libdir=/usr/lib/x86_64-linux-gnu/ --buildtype=release
meson compile -C build
meson install -C build

# libpcap -- required by Wine. Package provided by default is outdated ------------------------------------------------------------------
cd /opt/builds
cd libpcap-\${libpcap_version}/
./configure --prefix=/usr --libdir=/usr/lib/x86_64-linux-gnu/ && make -j\$(nproc) && make -j\$(nproc) install

# libgpg-error -- required by Wine. Package provided by default is outdated -------------------------------------------------------------
cd /opt/builds 
cd libgpg-error-\${libgpg_error_version}
./configure --prefix=/usr --libdir=/usr/lib/x86_64-linux-gnu/ && make -j\$(nproc) && make -j\$(nproc) install

# libgcrypt -- required by Wine. Package provided by default is outdated ----------------------------------------------------------------
cd /opt/builds 
cd libgcrypt-\${libgcrypt_version}
./configure --prefix=/usr --libdir=/usr/lib/x86_64-linux-gnu/ && make -j\$(nproc) && make -j\$(nproc) install

# Additional packages: vosk, piper and ossv4 -- required by Wine. Package provided by default is outdated ------------------------------
# ------------------------------------------
# Here I will not shared commands to build. Already provided in another script
# Already built packages to avoid waste of time due to compilation or annoying file to sort
cd /opt/builds
wget http://techer.pascal.free.fr/download/libvosk-ubuntu-18.04-amd64.tar.xz
tar xf libvosk-ubuntu-18.04-amd64.tar.xz -C /

wget http://techer.pascal.free.fr/download/libpiper--ubuntu-18.04-amd64.tar.xz
tar xf libpiper--ubuntu-18.04-amd64.tar.xz -C /

wget http://techer.pascal.free.fr/download/oss4v2--ubuntu-18.04-amd64.tar.xz
tar xf oss4v2--ubuntu-18.04-amd64.tar.xz -C /

# Header files required by Wine for Ntsync support
wget -O /usr/include/linux/ntsync.h https://raw.githubusercontent.com/zen-kernel/zen-kernel/refs/heads/6.13/main/include/uapi/linux/ntsync.h
wget -O /usr/include/linux/userfaultfd.h https://raw.githubusercontent.com/zen-kernel/zen-kernel/refs/heads/6.13/main/include/uapi/linux/userfaultfd.h

# SDL -- System provides the good versoion but we need to rebuild it to have gamepads support ------------------------------------------
cd /opt/builds
git clone --recursive -b release-2.32.x https://github.com/libsdl-org/SDL.git 
cd SDL
./autogen.sh
mkdir build && cd build
../configure --prefix=/usr/ --libdir=/usr/lib/x86_64-linux-gnu
make -j\$(nproc) && rm -vf /usr/lib/x86_64-linux-gnu/*SDL* && make install

# dav1d -- required for ffmpeg to build Winedso(Wine) ----------------------------------------------------------------------------------
cd /opt/builds
git clone --recursive https://github.com/videolan/dav1d.git
cd dav1d/
git checkout cb287e947ecb40e1fb6626212143fdb35743c5a7
meson setup build  -Denable_tools=false  -Denable_asm=true -Denable_tests=false -Ddefault_library=static --prefix=/opt/extra_tools --libdir=/opt/extra_tools/lib --buildtype=release
meson compile -C build/
meson install -C build/

# OpenSSL - required by FFmpeg to build Winedso(Wine) ----------------------------------------------------------------------------------
cd /opt/builds
cd openssl-\${openssl_version}
./config --prefix=/opt/extra_tools --libdir=/opt/extra_tools/lib no-shared
make -j\$(nproc) && make install

# Fdk aac -- optional for FFmpeg . If Yes then FFmpeg options := '--enable-libfdk-aac --enable-libfdk-aac-dlopen' ----------------------
cd /opt/builds/
git clone --recursive https://github.com/mstorsjo/fdk-aac.git
cd fdk-aac/
git checkout ec82feb39662ac77e24ee9b324d5962e91bc79c5
./autogen.sh 
./configure --prefix=/opt/extra_tools/ --libdir=/opt/extra_tools/lib/ --enable-static --disable-shared
make -j\$(nproc) && make install

# openh264 -- optional for FFmpeg . If Yes then FFmepg options := '--enable-libopenh264 --enable-libopenh264-dlopen' -------------------
cd /opt/builds/
git clone --recursive -b openh264v2.7.0 https://github.com/cisco/openh264.git
cd openh264/
git checkout 1bca62311e447fd9c39fc93de2c4b96cd5ce971c
meson setup build -Dtests=disabled -Ddefault_library=static --prefix=/opt/extra_tools --libdir=/opt/extra_tools/lib
meson compile -C build/
meson install -C build/

# FFmpeg -- required by Winedso (Wine). We build it statically so it will not be worth to provide it to our Wine builds ----------------
cd /opt/builds
wget http://techer.pascal.free.fr/download/ffmpeg-8.1-git-custom.tar.xz
tar xf ffmpeg-8.1-git-custom.tar.xz
cd ffmpeg-8.1-git-custom
# Reverting a patch from master to get back to vulkan < 1.4.370 (my fault)
wget -qO- http://techer.pascal.free.fr/download/0001-avutil-hwcontext_vulkan-fix-build-with-Vulkan-Header.patch | patch -RtNp1
	
PKG_CONFIG_PATH=/opt/extra_tools/lib/pkgconfig/ PKG_CONFIG_LIBDIR=/opt/extra_tools/lib/pkgconfig/ \
	./configure --prefix=/usr --libdir=/usr/lib/x86_64-linux-gnu --pkgconfigdir=/usr/share/pkgconfig \
	--enable-optimizations --enable-autodetect --enable-gpl --enable-nonfree --enable-version3 --enable-vulkan \
	--enable-lzma --enable-bzlib --enable-libdav1d --enable-bsfs --enable-demuxers --enable-decoders --enable-encoders \
	--enable-network --enable-pixelutils --cc=gcc-11 --enable-openssl \
	--enable-libfdk-aac --enable-libfdk-aac-dlopen --enable-encoder=libfdk_aac --disable-encoder=aac --enable-libopenh264 --enable-libopenh264-dlopen \
	--enable-vulkan-static --extra-cflags="-static" --pkg-config-flags="--static" --extra-libs="-lstdc++ -lm -lpthread" \
	--disable-programs --disable-doc --disable-inline-asm \
	--enable-protocol=https --enable-protocol=crypto --enable-protocol=rtmp --enable-protocol=rtmps \
	--enable-hwaccels --enable-parsers --enable-filters --enable-muxers --disable-decoder=vvc \
	&& make -j\$(nproc) && make install

# OpenXR --required and I don't really use it but will provide it ----------------------------------------------------------------------
cd  /opt/builds
git clone --recursive https://github.com/KhronosGroup/OpenXR-SDK.git
cd OpenXR-SDK/
git checkout 24a1f2b92d212501a2b1b8d30ffd53abf55fcfa8
mkdir build && cd build
cmake .. -DCMAKE_INSTALL_PREFIX=/usr/ -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_LIBDIR=/usr/lib/x86_64-linux-gnu/  -DHAVE_FILESYSTEM_WITHOUT_LIB=0
make -j\$(nproc) && make install

#rm -rf /opt/builds

# Latest packages to install for Wine --------------------------------------------------------------------------------------------------
apt install valgrind gettext libgettextpo-dev libbluetooth-dev -y


}

install_buildenv

EOF

	chmod +x "${MAINDIR}"/prepare_chroot.sh
	mv "${MAINDIR}"/prepare_chroot.sh "${CHROOT_X64}"/opt
}

mkdir -p "${MAINDIR}"

debootstrap --arch amd64 $CHROOT_DISTRO "${CHROOT_X64}" $CHROOT_MIRROR

create_build_scripts

prepare_chroot 

rm "${CHROOT_X64}"/opt/prepare_chroot.sh

echo "Done"
