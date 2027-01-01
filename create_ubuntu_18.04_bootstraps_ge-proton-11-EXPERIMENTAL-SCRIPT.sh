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
	apt install valgrind gettext libgettextpo-dev libbluetooth-dev libunbound-dev -y

#---------------------------
export PATH=/usr/local/bin/:\$PATH 
#export CFLAGS=-O2 CXXFLAGS=-O2 

cat << __EOF__ > /root/myflags.cfg
#
# Flags for Dell Gaming Laptop G5 SE 5505
# CPU = Ryzen 4600H
export CFLAGS=" -O3 -march=znver2 -mmmx -mpopcnt -msse -msse2 -msse3 -mssse3 -msse4.1 -msse4.2 -mavx -mavx2 -msse4a -mfma -mbmi -mbmi2 -maes -mpclmul -madx -mabm -mclflushopt -mclwb -mclzero -mcx16 -mf16c -mfsgsbase -mfxsr -msahf -mlzcnt -mmovbe -mmwaitx -mprfchw -mrdpid -mrdrnd -mrdseed -msha -mwbnoinvd -mxsave -mxsavec -mxsaveopt -mxsaves --param l1-cache-size=32 --param l1-cache-line-size=64 --param l2-cache-size=512 -mtune=znver2 -fasynchronous-unwind-tables -Wformat -Wformat-security -dumpbase - -pipe  -ftree-vectorize -mfpmath=sse -fwrapv -fno-strict-aliasing -fno-stack-protector -mcmodel=small -Wno-int-conversion -Wno-pointer-to-int-cast -Wno-unused-const-variable -fPIC -fno-lto "

export CXXFLAGS=" -O3 -march=znver2 -mmmx -mpopcnt -msse -msse2 -msse3 -mssse3 -msse4.1 -msse4.2 -mavx -mavx2 -msse4a -mfma -mbmi -mbmi2 -maes -mpclmul -madx -mabm -mclflushopt -mclwb -mclzero -mcx16 -mf16c -mfsgsbase -mfxsr -msahf -mlzcnt -mmovbe -mmwaitx -mprfchw -mrdpid -mrdrnd -mrdseed -msha -mwbnoinvd -mxsave -mxsavec -mxsaveopt -mxsaves --param l1-cache-size=32 --param l1-cache-line-size=64 --param l2-cache-size=512 -mtune=znver2 -fasynchronous-unwind-tables -Wformat -Wformat-security -dumpbase - -pipe  -ftree-vectorize -mfpmath=sse -fwrapv -fno-strict-aliasing -fno-stack-protector -mcmodel=small -Wno-unused-const-variable -fPIC -fno-lto "

export CPPFLAGS=" -O3 -march=znver2 -mmmx -mpopcnt -msse -msse2 -msse3 -mssse3 -msse4.1 -msse4.2 -mavx -mavx2 -msse4a -mfma -mbmi -mbmi2 -maes -mpclmul -madx -mabm -mclflushopt -mclwb -mclzero -mcx16 -mf16c -mfsgsbase -mfxsr -msahf -mlzcnt -mmovbe -mmwaitx -mprfchw -mrdpid -mrdrnd -mrdseed -msha -mwbnoinvd -mxsave -mxsavec -mxsaveopt -mxsaves --param l1-cache-size=32 --param l1-cache-line-size=64 --param l2-cache-size=512 -mtune=znver2 -fasynchronous-unwind-tables -Wformat -Wformat-security -dumpbase - -pipe  -ftree-vectorize -mfpmath=sse -fwrapv -fno-strict-aliasing -fno-stack-protector -mcmodel=small -Wno-unused-const-variable -fPIC -fno-lto "

export LDFLAGS=" -lpthread -Wl,-O1,--sort-common,--as-needed -Wl,--export-dynamic -fasynchronous-unwind-tables "
__EOF__

source /root/myflags.cfg

# Regarding MinGW-w64:
#  This is MinGW-w64 from December 22, 2026 built against gcc-11.5.0
# version = 14.0.0.r840.g6163d8d39
# commit = 6163d8d39cb3b36e6fd4e2dd95cd80745140f0af
# BUT I keep name '12.0.0.r458.g03d8a40f5' for legacy reasons

gnutls_version=3.8.14;
libpcap_version=1.11.1;
libglvnd_version=1.7.0;
libgpg_error_version=1.62;
libgcrypt_version=1.12.5;
libtasn1_version=4.21.0;
libunistring_version=1.4.2;
libxkbcommon_version=d1442aaa6b635551182e83c3b55037f4c118c962;
mingw64_version=12.0.0.r458.g03d8a40f5; 
nasm_version=3.02;
nettle_version=4.0
nspr_version=4.41;
nss_version=3.134;
opencl_sdk_version=2026.05.29;
openssl_version=4.1.1;
p11_kit_version=0.26.6;
vulkan_sdk_version=1.4.370.0;
wayland_version=1.26.0;
wayland_protocols_version=1.49;

mkdir -pv /opt/builds

cd /opt/builds

wget -O libxkbcommon.tar.gz https://github.com/xkbcommon/libxkbcommon/archive/\${libxkbcommon_version}/libxkbcommon-\${libxkbcommon_version}.tar.gz
wget -O wayland.tar.xz https://gitlab.freedesktop.org/wayland/wayland/-/releases/\${wayland_version}/downloads/wayland-\${wayland_version}.tar.xz
wget -O wayland-protocols.tar.xz https://gitlab.freedesktop.org/wayland/wayland-protocols/-/releases/\${wayland_protocols_version}/downloads/wayland-protocols-\${wayland_protocols_version}.tar.xz
wget -O libpcap.tar.gz https://www.tcpdump.org/release/libpcap-\${libpcap_version}.tar.gz
wget -O libglvnd.tar.gz https://gitlab.freedesktop.org/glvnd/libglvnd/-/archive/v\${libglvnd_version}/libglvnd-v\${libglvnd_version}.tar.gz
wget -O libgpg-error.tar.bz2 https://www.gnupg.org/ftp/gcrypt/libgpg-error/libgpg-error-\${libgpg_error_version}.tar.bz2
wget -O libgcrypt.tar.bz2 https://www.gnupg.org/ftp/gcrypt/libgcrypt/libgcrypt-\${libgcrypt_version}.tar.bz2
wget -O openssl.tar.gz https://github.com/openssl/openssl/releases/download/openssl-\${openssl_version}/openssl-\${openssl_version}.tar.gz
wget -O nasm.tar.gz https://www.nasm.us/pub/nasm/releasebuilds/\${nasm_version}/nasm-\${nasm_version}.tar.gz
wget -O mingw.tar.xz http://techer.pascal.free.fr/Red-Rose_MinGW-w64-Toolchain/Red-Rose-MinGW-w64-Posix-Urct-v\${mingw64_version}-Gcc-11.5.0.tar.xz
wget -O nettle.tar.gz https://ftpmirror.gnu.org/gnu/nettle/nettle-\${nettle_version}.tar.gz
wget -O libunistring.tar.xz https://ftpmirror.gnu.org/gnu/libunistring/libunistring-\${libunistring_version}.tar.xz
wget -O libtasn1.tar.gz https://ftpmirror.gnu.org/gnu/libtasn1/libtasn1-\${libtasn1_version}.tar.gz
wget -O nspr.tar.gz https://archive.mozilla.org/pub/nspr/releases/v\${nspr_version}/src/nspr-\${nspr_version}.tar.gz
wget -O nss.tar.gz https://archive.mozilla.org/pub/security/nss/releases/NSS_3_134_RTM/src/nss-\${nss_version}.tar.gz
wget -O p11kit.tar.xz https://github.com/p11-glue/p11-kit/releases/download/\${p11_kit_version}/p11-kit-\${p11_kit_version}.tar.xz
wget -O gnutls.tar.xz https://www.gnupg.org/ftp/gcrypt/gnutls/v3.8/gnutls-\${gnutls_version}.tar.xz

tar xf mingw.tar.xz -C /
tar xf nasm.tar.gz
tar xf libxkbcommon.tar.gz
tar xf wayland-protocols.tar.xz
tar xf wayland.tar.xz
tar xf libpcap.tar.gz
tar xf libgpg-error.tar.bz2
tar xf libgcrypt.tar.bz2
tar xf openssl.tar.gz
tar xf nettle.tar.gz
tar xf libunistring.tar.xz
tar xf libtasn1.tar.gz
tar xf nspr.tar.gz
tar xf nss.tar.gz
tar xf p11kit.tar.xz
tar xf gnutls.tar.xz
tar xf libglvnd.tar.gz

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


######################################### Nettle + Libunistring + Libtasn1 + Nspr + Nss + P11-kit + GnuTLS #############################

# Nettle 
cd /opt/builds
cd nettle-\${nettle_version} || { exit 1 ; }
./configure --prefix=/usr --libdir=/usr/lib/x86_64-linux-gnu/ && make -j\$(nproc) && make -j\$(nproc) install || { exit 1 ; }

# Libunistring
cd /opt/builds
cd libunistring-\${libunistring_version} || { exit 1 ; }
./configure --prefix=/usr --libdir=/usr/lib/x86_64-linux-gnu/ && make -j\$(nproc) && make -j\$(nproc) install || { exit 1 ; }

# Libtasn1
cd /opt/builds
cd libtasn1-\${libtasn1_version} || { exit 1 ; }
./configure --prefix=/usr --libdir=/usr/lib/x86_64-linux-gnu/ && make -j\$(nproc) && make -j\$(nproc) install || { exit 1 ; }

# Nspr
cd /opt/builds
cd nspr-\${nspr_version}  || { exit 1 ; }
cd nspr &&
sed -i '/^RELEASE/s|^|#|' pr/src/misc/Makefile.in &&
sed -i 's|\$(LIBRARY) ||'  config/rules.mk         &&
./configure --prefix=/usr --libdir=/usr/lib/x86_64-linux-gnu/  --with-mozilla --with-pthreads --enable-64bit \
 && make -j\$(nproc) && make -j\$(nproc) install || { exit 1 ; }

# Nss
cd /opt/builds
cd nss-\${nss_version} || { exit 1 ; }
wget -qO- https://www.linuxfromscratch.org/glfs/view/dev/download/nss/nss-standalone-1.patch | patch -tNp1
cd nss &&
make -j\$(nproc) BUILD_OPT=1 NSPR_INCLUDE_DIR=/usr/include/nspr USE_SYSTEM_ZLIB=1 ZLIB_LIBS=-lz NSS_ENABLE_WERROR=0 USE_64=1 NSS_USE_SYSTEM_SQLITE=1 || { exit 1 ; } 
cd ../dist &&
install -vDm755 Linux*/lib/*.so  -t /usr/lib/x86_64-linux-gnu/       &&
install -vDm644 Linux*/lib/*.chk -t /usr/lib/x86_64-linux-gnu/        &&
install -vdm755                     /usr/include/nss &&
cp -v -RL {public,private}/nss/*    /usr/include/nss &&
install -vDm755 \
  Linux*/bin/{certutil,nss-config,pk12util} \
                                 -t /usr/bin/        &&
install -vDm644 Linux*/lib/pkgconfig/nss.pc -t /usr/lib/x86_64-linux-gnu/pkgconfig/
sed -i "s:lib/:lib/x86_64-linux-gnu/:g" /usr/lib/x86_64-linux-gnu/pkgconfig/nss.pc

# Pk11-kit
cd /opt/builds
cd p11-kit-\${p11_kit_version} || { exit 1 ; } 
sed '20,\$ d' -i trust/trust-extract-compat &&

cat >> trust/trust-extract-compat << __EOF__
# Copy existing anchor modifications to /etc/ssl/local
/usr/libexec/make-ca/copy-trust-modifications

# Update trust stores
/usr/sbin/make-ca -r
__EOF__

mkdir p11-build &&
cd    p11-build &&
meson setup --prefix=/usr                   \
            --buildtype=release             \
            -D test=false                   \
            -D trust_paths=/etc/pki/anchors \
            .. &&
ninja || { exit 1 ; }
ninja install || { exit 1 ; }

# GnuTLS
cd /opt/builds
cd gnutls-\${gnutls_version} || { exit 1 ; }
./configure --prefix=/usr --libdir=/usr/lib/x86_64-linux-gnu/ --with-default-trust-store-pkcs11="pkcs11:" && make -j\$(nproc) && make -j\$(nproc) install || { exit 1 ; }

########################################################################################################################################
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

# Vulkan-SDK \${vulkan_sdk_version} -----------------------------------------------------------------------------------------------------------------
# Source https://glfs-book.github.io/glfs/core/vulkan-sdk.html
cd /opt/builds
#wget http://techer.pascal.free.fr/download/vulkan-sdk-\${vulkan_sdk_version}--ubuntu-18.04-amd64.tar.xz
#tar xf vulkan-sdk-\${vulkan_sdk_version}--ubuntu-18.04-amd64.tar.xz -C /

rm -vf /usr/lib/x86_64-linux-gnu/libvulkan*

cat > vulkan-sdk-\${vulkan_sdk_version}-list << __EOF__
Vulkan-Headers/archive/vulkan-sdk-\${vulkan_sdk_version}/Vulkan-Headers-vulkan-sdk-\${vulkan_sdk_version}.tar.gz
Vulkan-Loader/archive/vulkan-sdk-\${vulkan_sdk_version}/Vulkan-Loader-vulkan-sdk-\${vulkan_sdk_version}.tar.gz
Vulkan-Utility-Libraries/archive/vulkan-sdk-\${vulkan_sdk_version}/Vulkan-Utility-Libraries-vulkan-sdk-\${vulkan_sdk_version}.tar.gz
Vulkan-Tools/archive/vulkan-sdk-\${vulkan_sdk_version}/Vulkan-Tools-vulkan-sdk-\${vulkan_sdk_version}.tar.gz
SPIRV-Headers/archive/vulkan-sdk-\${vulkan_sdk_version}/SPIRV-Headers-vulkan-sdk-\${vulkan_sdk_version}.tar.gz
SPIRV-Tools/archive/vulkan-sdk-\${vulkan_sdk_version}/SPIRV-Tools-vulkan-sdk-\${vulkan_sdk_version}.tar.gz
glslang/archive/vulkan-sdk-\${vulkan_sdk_version}/glslang-vulkan-sdk-\${vulkan_sdk_version}.tar.gz
__EOF__

mkdir vulkan-sdk-\${vulkan_sdk_version} && cd vulkan-sdk-\${vulkan_sdk_version} 
grep -v '^#' ../vulkan-sdk-\${vulkan_sdk_version}-list | wget -i- -c -B https://github.com/KhronosGroup/

for package in {Vulkan-{Headers,Loader,Utility-Libraries,Tools},SPIRV-{Headers,Tools},glslang}
do
  longpackage=\$package-vulkan-sdk-\${vulkan_sdk_version}.tar.?z*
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
              -D BUILD_SHARED_LIBS=OFF         \
              -D SPIRV_TOOLS_BUILD_STATIC=ON   \
              -D SPIRV-Headers_SOURCE_DIR=/usr \
              -G Ninja ..
      ;;
      glslang )
        cmake -D CMAKE_INSTALL_PREFIX=/usr     \
              -D CMAKE_BUILD_TYPE=Release      \
              -D ALLOW_EXTERNAL_SPIRV_TOOLS=ON \
              -D BUILD_SHARED_LIBS=OFF         \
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
wget https://github.com/google/shaderc/archive/v2026.5/shaderc-2026.5.tar.gz
tar xf shaderc-2026.5.tar.gz && cd shaderc-2026.5/
sed '/build-version/d'   -i glslc/CMakeLists.txt            &&
sed '/third_party/d'     -i CMakeLists.txt                  &&
sed 's|SPIRV|glslang/&|' -i libshaderc_util/src/compiler.cc &&
echo '"2026.5"' > glslc/src/build-version.inc
mkdir build &&
cd    build &&
cmake -D CMAKE_INSTALL_PREFIX=/usr \
      -D CMAKE_BUILD_TYPE=Release  \
      -D SHADERC_SKIP_TESTS=ON     \
     -D BUILD_SHARED_LIBS=OFF      \
      -G Ninja .. && ninja && ninja install


# OpenCL-SDK-\${opencl_sdk_version} -----------------------------------------------------------------------------------------------------
# Source: https://glfs-book.github.io/glfs/core/opencl-sdk.html
cd /opt/builds

rm -vf /usr/lib/x86_64-linux-gnu/libOpenCL*

cat > opencl-sdk-list-\${opencl_sdk_version} << __EOF__
OpenCL-Headers/archive/v\${opencl_sdk_version}/OpenCL-Headers-\${opencl_sdk_version}.tar.gz
OpenCL-CLHPP/archive/v\${opencl_sdk_version}/OpenCL-CLHPP-\${opencl_sdk_version}.tar.gz
OpenCL-ICD-Loader/archive/v\${opencl_sdk_version}/OpenCL-ICD-Loader-\${opencl_sdk_version}.tar.gz
__EOF__

mkdir opencl-sdk-\${opencl_sdk_version} &&
cd    opencl-sdk-\${opencl_sdk_version} &&
grep -v '^#' ../opencl-sdk-list-\${opencl_sdk_version} | wget -i- -c -B https://github.com/KhronosGroup/

for package in OpenCL-{Headers,CLHPP,ICD-Loader}
do
  longpackage=\$package-\${opencl_sdk_version}.tar.?z*
  packagedir=\${longpackage%.tar.?z*}
  tar -xf \$longpackage
  pushd \$packagedir
    mkdir build
    cd    build
    cmake -D CMAKE_INSTALL_PREFIX=/usr \
          -D CMAKE_BUILD_TYPE=Release  \
          -D BUILD_TESTING=OFF         \
          -D BUILD_SHARED_LIBS=ON      \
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

# Libglvnd -- provided by default but not sure if patched. So we rebuild it ------------------------------------------------------------
cd /opt/builds
cd libglvnd-v\${libglvnd_version}
wget -qO- https://www.linuxfromscratch.org/glfs/view/dev/download/libglvnd/libglvnd-v1.7.0-ext_device-1.patch | patch -tNp1
mkdir build &&
cd    build &&
meson setup --prefix=/usr       \
            --buildtype=release \
            -D hgl=false   
ninja && ninja install

# Glu
cd /opt/builds
wget https://archive.mesa3d.org/glu/glu-9.0.3.tar.xz
tar xf glu-9.0.3.tar.xz
cd glu-9.0.3
mkdir build &&
cd    build &&
meson setup --prefix=/usr                       \
            --buildtype=release                         \
            --default-library=shared                    \
            \$(pkgconf opengl || echo -D gl_provider=gl) \
            ..
ninja && ninja install

# Delete some stuff before going ahead -------------------------------------------------------------------------------------------------
# Those librairies will be provided in our Wine builds
rm -vf /usr/lib/x86_64-linux-gnu/lib{pcap,gcrypt,gpg-error}*

# libgpg-error -- required by libgcrypt so then Wine. Package provided by default is outdated -------------------------------------------
#  * libgpg-error is built statically
#  * libgcrypt is then linked to libgpg-error
#  => Since only libgcrypt is required for Wine runtime, this way we go from 2 required shared librairies to only 1!
cd /opt/builds 
cd libgpg-error-\${libgpg_error_version}
/autogen.sh
./configure --prefix=/opt/extra_tools/ --libdir=/opt/extra_tools/lib/ --enable-static --disable-shared --enable-install-gpg-error-config --disable-nls \
	--disable-doc --disable-tests --with-pic --enable-ld-version-script --disable-rpath && make -j\$(nproc) && make -j\$(nproc) install

# libgcrypt -- required by Wine. Package provided by default is outdated ----------------------------------------------------------------
cd /opt/builds 
cd libgcrypt-\${libgcrypt_version}
./autogen.sh

GPG_ERROR_CFLAGS="\$(/opt/extra_tools/bin/gpg-error-config --cflags)";
GPG_ERROR_LIBS="\$(/opt/extra_tools/bin/gpg-error-config --libs)" ;
GPG_ERROR_MT_CFLAGS="\$(/opt/extra_tools/bin/gpg-error-config --mt --cflags)" 
GPG_ERROR_MT_LIBS="\$(/opt/extra_tools/bin/gpg-error-config --mt --libs)" 

GPGRT_CONFIG=/opt/extra_tools/bin/gpgrt-config \
	./configure --prefix=/usr --libdir=/usr/lib/x86_64-linux-gnu/ --enable-asm --disable-doc --enable-optimization \
		--disable-jent-support --without-capabilities  --with-pic --with-libgpg-error-prefix=/opt/extra_tools/ && \
	make -j\$(nproc) GPG_ERROR_CFLAGS="\$(/opt/extra_tools/bin/gpg-error-config --cflags)" \
		GPG_ERROR_LIBS="\$(/opt/extra_tools/bin/gpg-error-config --libs)" \
		GPG_ERROR_MT_CFLAGS="\$(/opt/extra_tools/bin/gpg-error-config --mt --cflags)" \
		GPG_ERROR_MT_LIBS="\$(/opt/extra_tools/bin/gpg-error-config --mt --libs)" \
	&& make -j\$(nproc) install

# libpcap -- required by Wine. Package provided by default is outdated ------------------------------------------------------------------
cd /opt/builds
cd libpcap-\${libpcap_version}/
./configure --prefix=/usr --libdir=/usr/lib/x86_64-linux-gnu/ --enable-usb --enable-netmap --enable-bluetooth --enable-dbus --enable-rdma \
	&& make -j\$(nproc) && make -j\$(nproc) install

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

# Header files required by Wine for Ntsync support -------------------------------------------------------------------------------------
wget -O /usr/include/linux/ntsync.h https://raw.githubusercontent.com/zen-kernel/zen-kernel/refs/heads/6.13/main/include/uapi/linux/ntsync.h
wget -O /usr/include/linux/userfaultfd.h https://raw.githubusercontent.com/zen-kernel/zen-kernel/refs/heads/6.13/main/include/uapi/linux/userfaultfd.h

# SDL -- System provides the good version but we need to rebuild it to have gamepads support ------------------------------------------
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

# libaom
cd /opt/builds/
wget https://storage.googleapis.com/aom-releases/libaom-3.15.3.tar.gz
tar xf libaom-3.15.3.tar.gz
cd libaom-3.15.3
mkdir build &&
cd    build &&
cmake -D CMAKE_INSTALL_PREFIX=/opt/extra_tools/ \
      -D CMAKE_BUILD_TYPE=Release  \
      -D BUILD_SHARED_LIBS=OFF     \
      -D ENABLE_EXAMPLES=OFF       \
      -D ENABLE_TESTS=OFF          \
      -D ENABLE_DOCS=OFF           \
      -G Ninja .. &&
ninja && ninja install

# SVTA1
cd /opt/builds
git clone --recurse-submodules https://github.com/AOMediaCodec/SVT-AV1.git
cd SVT-AV1
git checkout 2b58f5bf1c63c14972979094cb7eed2f99f6a1ad
mkdir build &&
cd    build &&
cmake -D CMAKE_INSTALL_PREFIX=/opt/extra_tools/   \
      -D CMAKE_BUILD_TYPE=Release    \
      -D CMAKE_SKIP_INSTALL_RPATH=ON \
      -D BUILD_SHARED_LIBS=OFF       \
      -G Ninja .. &&
ninja && ninja install

# Libvpx
cd /opt/builds
wget https://github.com/webmproject/libvpx/archive/v1.17.0/libvpx-1.17.0.tar.gz
tar xf libvpx-1.17.0.tar.gz
cd libvpx-1.17.0
find -type f | xargs touch
sed -i 's/cp -p/cp/' build/make/Makefile &&
mkdir libvpx-build            &&
cd    libvpx-build            &&
../configure --prefix=/opt/extra_tools --disable-shared --enable-static  --disable-examples --disable-unit-tests --disable-tools \
	--enable-vp9-highbitdepth --enable-better-hw-compatibility --enable-vp8 --enable-vp9 --enable-postproc --enable-vp9-postproc \
	--enable-webm-io --enable-libyuv --enable-runtime-cpu-detect --as=yasm && \
	make -j\$(nproc) && make install

# Libogg
cd /opt/builds/
wget --no-check-certificate https://downloads.xiph.org/releases/ogg/libogg-1.3.6.tar.xz
tar xf libogg-1.3.6.tar.xz 
cd libogg-1.3.6
mkdir build && cd build
../configure --prefix=/opt/extra_tools --libdir=/opt/extra_tools/lib/ --disable-shared --enable-static 
make -j\$(nproc) && make install

# Libvorbis
cd /opt/builds/
wget --no-check-certificate https://downloads.xiph.org/releases/vorbis/libvorbis-1.3.7.tar.xz
tar xf libvorbis-1.3.7.tar.xz 
cd libvorbis-1.3.7
mkdir build && cd build
PKG_CONFIG_PATH=/opt/extra_tools/lib/pkgconfig/ ../configure --prefix=/opt/extra_tools --libdir=/opt/extra_tools/lib/ --disable-shared --enable-static  --with-ogg=/opt/extra_tools/
make -j\$(nproc) && make install

# mpg123
cd /opt/builds/
wget https://downloads.sourceforge.net/mpg123/mpg123-1.33.7.tar.bz2
tar xf mpg123-1.33.7.tar.bz2 
cd mpg123-1.33.7
mkdir build64 && cd build64
../configure --prefix=/opt/extra_tools --libdir=/opt/extra_tools/lib/ --disable-shared --enable-static --with-audio="alsa oss pulse"
make -j\$(nproc) && make install

# lame
cd /opt/builds/
wget https://downloads.sourceforge.net/lame/lame-4.0.tar.gz
tar xf lame-4.0.tar.gz 
cd lame-4.0
wget -qO- https://www.linuxfromscratch.org/glfs/view/dev/download/lame/lame-4.0-upstream_fixes-1.patch | patch -tNp1
sed -i -e 's/^\(\s*hardcode_libdir_flag_spec\s*=\).*/\1/' configure
mkdir build && cd build
PKG_CONFIG_PATH=/opt/extra_tools/lib/pkgconfig/ ../configure --prefix=/opt/extra_tools --libdir=/opt/extra_tools/lib/ --disable-shared --enable-static  --enable-mp3rtp --enable-nasm 
make -j\$(nproc) && make install

# Opus
cd /opt/builds/
wget --no-check-certificate https://downloads.xiph.org/releases/opus/opus-1.6.1.tar.gz
tar xf opus-1.6.1.tar.gz 
cd opus-1.6.1
mkdir build && cd build
../configure --prefix=/opt/extra_tools --libdir=/opt/extra_tools/lib/ --disable-shared --enable-static --enable-check-asm
make -j\$(nproc) && make install

# Numactl -- required by x265. Shared library is required while buidling winedmo (while building wine)
# It is installed by default on any Linux distro too
cd /opt/builds/
git clone https://github.com/numactl/numactl.git
cd numactl/
git checkout 542d051afd602dff57da7547485c8dbf4376e1b1
./autogen.sh 
./configure --prefix=/usr/ --libdir=/usr/lib/x86_64-linux-gnu/ --enable-shared --enable-static 
make -\j$(nproc) && rm -vf /usr/lib/x86_64-linux-gnu/pkgconfig/*numa* &&  make install

# x265
cd /opt/builds/
wget https://github.com/Multicorewareinc/x265/releases/download/4.4/x265_4.4.tar.gz
tar xf x265_4.4.tar.gz 
cd x265_4.4
sed -i 's/FORMAT_ELF/UNIX64 \&\& FORMAT_ELF/' source/common/x86/cpu-a.asm
cd build
mkdir -p 8bit 10bit 12bit

# 1. Build 12-bit (dans build/12bit)
cd 12bit
cmake -G "Unix Makefiles" \
  -DHIGH_BIT_DEPTH=ON \
  -DEXPORT_C_API=OFF \
  -DENABLE_SHARED=OFF \
  -DENABLE_CLI=OFF \
  -DMAIN12=ON \
  ../../source
make -j\$(nproc)

# 2. Build 10-bit (dans build/10bit)
cd ../10bit
cmake -G "Unix Makefiles" \
  -DHIGH_BIT_DEPTH=ON \
  -DEXPORT_C_API=OFF \
  -DENABLE_SHARED=OFF \
  -DENABLE_CLI=OFF \
  ../../source
make -j\$(nproc)

# 3. Build 8-bit principal (dans build/8bit)
cd ../8bit
ln -sf ../10bit/libx265.a libx265_main10.a
ln -sf ../12bit/libx265.a libx265_main12.a

cmake -G "Unix Makefiles" \
  -DCMAKE_INSTALL_PREFIX="/opt/extra_tools" \
  -DEXTRA_LIB="x265_main10.a;x265_main12.a" \
  -DEXTRA_LINK_FLAGS="-L. -ldl" \
  -DLINKED_10BIT=ON \
  -DLINKED_12BIT=ON \
  -DEXPORT_C_API=ON \
  -DENABLE_SHARED=OFF \
  ../../source
make -j\$(nproc)

# 4. Fusion des trois archives statiques dans build/8bit
mv libx265.a libx265_main.a

ar -M <<__EOF__
CREATE libx265.a
ADDLIB libx265_main.a
ADDLIB libx265_main10.a
ADDLIB libx265_main12.a
SAVE
END
__EOF__

ranlib libx265.a

# 5. Installation finale dans /opt/extra_tools
make install

# AMF -- for AMD hwaccel
cd /opt/builds/
wget https://github.com/GPUOpen-LibrariesAndSDKs/AMF/releases/download/v1.5.3/AMF-headers-v1.5.3.tar.gz
tar xf AMF-headers-v1.5.3.tar.gz 
cp -r amf-headers-v1.5.3/AMF/ /usr/local/include/

# Libmpeghec
cd /opt/builds
cd build-mpeghec/
git clone https://github.com/Fraunhofer-IIS/mpeghdec.git
mkdir build
cmake -S mpeghdec -B build -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/opt/extra_tools/ -DBUILD_SHARED_LIBS=OFF \
	-Dmpeghdec_BUILD_BINARIES=OFF -Dmpeghdec_BUILD_DOC=OFF -Dmpeghdec_SYMBOL_PREFIX=ON
cmake --build build --config Release
cmake --install build --config Release
mv /opt/extra_tools/share/pkgconfig/mpeghdec.pc /opt/extra_tools/lib/pkgconfig/

# libxml2
cd /opt/builds
git clone --recurse-submodules -b 2.13 https://gitlab.gnome.org/GNOME/libxml2.git
cd libxml2 && mkdir build && cd build
cmake -DCMAKE_INSTALL_PREFIX=/opt/extra_tools -DCMAKE_INSTALL_LIBDIR=lib \
  -DBUILD_SHARED_LIBS=OFF -DLIBXML2_WITH_PYTHON=OFF -DLIBXML2_WITH_TESTS=OFF -G Ninja ..
ninja && ninja install

# FFmpeg -- required by Winedso (Wine). We build it statically so it will not be worth to provide it to our Wine builds ----------------
#  Source: https://www.fr.linuxfromscratch.org/view/blfs-svn/multimedia/ffmpeg.html
#  As of December 26th, 2026 Vulkan <  1.4.370 is now supported -- pushed/committed in FFmpeg (branch =release/8.1)
cd /opt/builds
wget http://techer.pascal.free.fr/download/ffmpeg-8.1-git-custom.tar.xz
tar xf ffmpeg-8.1-git-custom.tar.xz
cd ffmpeg-8.1-git-custom

PKG_CONFIG_PATH=/opt/extra_tools/lib/pkgconfig/ PKG_CONFIG_LIBDIR=/opt/extra_tools/lib/pkgconfig/  \
	./configure --prefix=/usr --libdir=/usr/lib/x86_64-linux-gnu --pkgconfigdir=/usr/share/pkgconfig \
	--enable-optimizations --enable-autodetect --enable-gpl --enable-nonfree --enable-version3 --enable-vulkan \
	--enable-lzma --enable-bzlib --enable-libdav1d --enable-bsfs --enable-demuxers --enable-decoders --enable-encoders \
	--enable-network --enable-pixelutils --cc=gcc-11 --enable-openssl --enable-libfdk-aac --enable-libfdk-aac-dlopen \
	--enable-libopenh264 --enable-libopenh264-dlopen --enable-libmp3lame --enable-libopus --enable-libvorbis --enable-libx265 \
	--enable-vulkan-static --enable-libaom --enable-libsvtav1 --enable-libvpx --extra-cflags="-static" --pkg-config-flags="--static" \
	--extra-libs="-lstdc++ -lm -lpthread"  --disable-programs --disable-doc --enable-inline-asm --enable-amf \
	--enable-protocol=https --enable-protocol=crypto --enable-protocol=rtmp --enable-protocol=file --enable-protocol=rtmps \
	--enable-hwaccels --enable-parsers --enable-filters --enable-muxers --enable-libmpeghdec --enable-libxml2 && \
	make -j\$(nproc) && make install

# OpenXR --required and I don't really use it but will provide it ----------------------------------------------------------------------
cd  /opt/builds
git clone --recursive https://github.com/KhronosGroup/OpenXR-SDK.git
cd OpenXR-SDK/
git checkout 24a1f2b92d212501a2b1b8d30ffd53abf55fcfa8
mkdir build && cd build
cmake .. -DCMAKE_INSTALL_PREFIX=/usr/ -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_LIBDIR=/usr/lib/x86_64-linux-gnu/  -DHAVE_FILESYSTEM_WITHOUT_LIB=0
make -j\$(nproc) && make install

#rm -rf /opt/builds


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

#rm "${CHROOT_X64}"/opt/prepare_chroot.sh

echo "Done"
