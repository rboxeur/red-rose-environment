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

	apt install -y mesa-opencl-icd cmake git -y
	apt install ocl-icd-libopencl1 ocl-icd-opencl-dev clinfo -y
	apt install libgraphene-1.0-dev libxcb-glx0-dev libjsoncpp-dev -y

#---------------------------
export PATH=/usr/local/bin/:\$PATH CFLAGS=-O2 CXXFLAGS=-O2 

wayland_version=1.26.0;
wayland_protocols_version=1.50;
libpcap_version=1.11.1;
libgpg_error_version=1.59;
libgcrypt_version=1.10.4;
libxkbcommon_version=1.13.3;
openssl_version=4.1.1;

mkdir -pv /opt/builds

cd /opt/builds

wget -O libxkbcommon.tar.gz https://github.com/xkbcommon/libxkbcommon/archive/refs/tags/xkbcommon-\${libxkbcommon_version}.tar.gz
wget -O wayland.tar.xz https://gitlab.freedesktop.org/wayland/wayland/-/releases/\${wayland_version}/downloads/wayland-\${wayland_version}.tar.xz
wget -O wayland-protocols.tar.xz https://gitlab.freedesktop.org/wayland/wayland-protocols/-/releases/\${wayland_protocols_version}/downloads/wayland-protocols-\${wayland_protocols_version}.tar.xz
wget -O libpcap.tar.gz https://www.tcpdump.org/release/libpcap-\${libpcap_version}.tar.gz
wget -O libgpg-error.tar.bz2 https://www.gnupg.org/ftp/gcrypt/libgpg-error/libgpg-error-\${libgpg_error_version}.tar.bz2
wget -O libgcrypt.tar.bz2 https://www.gnupg.org/ftp/gcrypt/libgcrypt/libgcrypt-\${libgcrypt_version}.tar.bz2
wget -O openssl.tar.gz https://github.com/openssl/openssl/releases/download/openssl-\${openssl_version}/openssl-\${openssl_version}.tar.gz

tar xf libxkbcommon.tar.gz
tar xf wayland-protocols.tar.xz
tar xf wayland.tar.xz
tar xf libpcap.tar.gz
tar xf libgpg-error.tar.bz2
tar xf libgcrypt.tar.bz2
tar xf openssl.tar.gz

cd /opt/builds
# All packages listes below are here already built -- respective links to build are provided
# We just need to decompress
# 1. SPIRV-Headers 1.4.350.0 : required by glsc -- https://www.fr.linuxfromscratch.org/view/blfs-systemd-svn/general/spirv-headers.html
# 2. SPIRV-Tools 1.4.350.0  : required by glsc -- https://www.fr.linuxfromscratch.org/view/blfs-systemd-svn/general/spirv-tools.html
# 3. Glslang 16.3.0 : required by glscl -- https://www.fr.linuxfromscratch.org/view/blfs-systemd-svn/x/glslang.html
# 4. glsc from shaderc 2026.2 : required by FFmpeg and OpenXR-SDK -- https://www.fr.linuxfromscratch.org/view/blfs-systemd-svn/general/glslc.html
wget http://techer.pascal.free.fr/download/glslang-glslc--ubuntu-18.04-amd64.tar.xz
tar xf glslang-glslc--ubuntu-18.04-amd64.tar.xz -C /

cd /opt/builds
cd wayland-\${wayland_version}
meson setup build --prefix=/usr/ --libdir=/usr/lib/x86_64-linux-gnu/  -Ddocumentation=false
meson compile -C build
meson install -C build

cd /opt/builds
cd wayland-protocols-\${wayland_protocols_version}
meson setup build --prefix=/usr/ --libdir=/usr/lib/x86_64-linux-gnu/
meson compile -C build
meson install -C build

cd /opt/builds
cd libxkbcommon-xkbcommon-\${libxkbcommon_version}
meson setup build -Denable-docs=false --prefix=/usr/ --libdir=/usr/lib/x86_64-linux-gnu/
meson compile -C build
meson install -C build

cd /opt/builds
cd libpcap-\${libpcap_version}/
./configure --prefix=/usr --libdir=/usr/lib/x86_64-linux-gnu/ && make -j\$(nproc) && make -j\$(nproc) install

cd /opt/builds
cd libgpg-error-\${libgpg_error_version}
./configure --prefix=/usr --libdir=/usr/lib/x86_64-linux-gnu/ && make -j\$(nproc) && make -j\$(nproc) install

cd /opt/builds
cd libgcrypt-\${libgcrypt_version}
PKG_CONFIG_PATH=/usr/lib/x86_64-linux-gnu:\${PKG_CONFIG_PATH} ./configure --prefix=/usr --libdir=/usr/lib/x86_64-linux-gnu/ && make -j\$(nproc) && make -j\$(nproc) install

# Already built packages to avoid waste of time due to compilation or annoying file to sort
cd /opt/builds
wget http://techer.pascal.free.fr/download/libvosk-ubuntu-18.04-amd64.tar.xz
tar xf libvosk-ubuntu-18.04-amd64.tar.xz -C /

wget http://techer.pascal.free.fr/download/libpiper--ubuntu-18.04-amd64.tar.xz
tar xf libpiper--ubuntu-18.04-amd64.tar.xz -C /

wget http://techer.pascal.free.fr/download/oss4v2--ubuntu-18.04-amd64.tar.xz
tar xf oss4v2--ubuntu-18.04-amd64.tar.xz -C /

wget -O /usr/include/linux/ntsync.h https://raw.githubusercontent.com/zen-kernel/zen-kernel/refs/heads/6.13/main/include/uapi/linux/ntsync.h
wget -O /usr/include/linux/userfaultfd.h https://raw.githubusercontent.com/zen-kernel/zen-kernel/refs/heads/6.13/main/include/uapi/linux/userfaultfd.h

cd /opt/builds
git clone --recursive https://github.com/videolan/dav1d.git
cd dav1d/
git checkout cb287e947ecb40e1fb6626212143fdb35743c5a7
meson setup build  -Denable_tools=false  -Denable_tests=false -Ddefault_library=static --prefix=/opt/extra_tools --libdir=/opt/extra_tools/lib
meson compile -C build/
meson install -C build/

cd /opt/builds
cd openssl-\${openssl_version}
./config --prefix=/opt/extra_tools --libdir=/opt/extra_tools/lib no-shared
make -j\$(nproc) && make install

# Optional -- fdk aac. If Yes then FFmpeg options := '--enable-libfdk-aac --enable-libfdk-aac-dlopen' 
cd /opt/builds/
git clone --recursive https://github.com/mstorsjo/fdk-aac.git
cd fdk-aac/
git checkout ec82feb39662ac77e24ee9b324d5962e91bc79c5
./autogen.sh 
./configure --prefix=/opt/extra_tools/ --libdir=/opt/extra_tools/lib/ --enable-static --disable-shared
make -j\$(nproc) && make install

# Optional -- openh264. If Yes then FFmepg options := '--enable-libopenh264 --enable-libopenh264-dlopen'
cd /opt/builds/
git clone --recursive -b openh264v2.7.0 https://github.com/cisco/openh264.git
cd openh264/
git checkout 1bca62311e447fd9c39fc93de2c4b96cd5ce971c
meson setup build -Dtests=disabled -Ddefault_library=static --prefix=/opt/extra_tools --libdir=/opt/extra_tools/lib
meson compile -C build/
meson install -C build/

cd /opt/builds
wget http://techer.pascal.free.fr/download/ffmpeg-8.1-git-custom.tar.xz
tar xf ffmpeg-8.1-git-custom.tar.xz
cd ffmpeg-8.1-git-custom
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

cd  /opt/builds
git clone --recursive https://github.com/KhronosGroup/OpenXR-SDK.git
cd OpenXR-SDK/
git checkout 24a1f2b92d212501a2b1b8d30ffd53abf55fcfa8
mkdir build && cd build
cmake .. -DCMAKE_INSTALL_PREFIX=/usr/ -DCMAKE_INSTALL_LIBDIR=/usr/lib/x86_64-linux-gnu/  -DHAVE_FILESYSTEM_WITHOUT_LIB=0
make -j\$(nproc) && make install

#rm -rf /opt/builds

# Latest packages to install for Wine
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
