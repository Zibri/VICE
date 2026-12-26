#!/usr/bin/env bash
set -euo pipefail

# ============================================================
# VICE Emulator - Windows MINGW64 GitHub Actions Build
# ============================================================

export MSYSTEM=MINGW64
export PATH="/mingw64/bin:/usr/bin:$PATH"

cd "${GITHUB_WORKSPACE:-$PWD}"

echo "========================================"
echo " VICE Emulator Build"
echo " MSYSTEM: $MSYSTEM"
echo " PATH: $PATH"
echo "========================================"

# ============================================================
# 1. Synchronize MSYS2 package databases
# ============================================================

echo "Synchronizing MSYS2 package databases..."

pacman -Sy --noconfirm

# ============================================================
# 2. Install essential build dependencies
# ============================================================

echo "Installing essential build tools..."

pacman -S --needed --noconfirm \
    git \
    base-devel \
    autoconf \
    automake \
    libtool \
    make \
    patch \
    flex \
    bison \
    dos2unix \
    wget \
    zip \
    p7zip \
    subversion \
    pkgconf \
    libiconv \
    mingw-w64-x86_64-gcc \
    mingw-w64-x86_64-binutils \
    mingw-w64-x86_64-pkgconf \
    mingw-w64-x86_64-libiconv \
    mingw-w64-x86_64-ntldd \
    mingw-w64-x86_64-glew \
    mingw-w64-x86_64-giflib \
    mingw-w64-x86_64-lame \
    mingw-w64-x86_64-libvorbis \
    mingw-w64-x86_64-flac \
    mingw-w64-x86_64-gtk3 \
    mingw-w64-x86_64-curl

# ============================================================
# 3. Install SDL2_image if available
# ============================================================

echo "Checking SDL2_image..."

if pacman -Si mingw-w64-x86_64-SDL2_image >/dev/null 2>&1; then

    pacman -S --needed --noconfirm \
        mingw-w64-x86_64-SDL2_image

else

    echo "WARNING: SDL2_image package not available."
    echo "Continuing without SDL2_image."

fi

# ============================================================
# 4. Verify build environment
# ============================================================

echo "========================================"
echo " Checking build environment"
echo "========================================"

for tool in gcc cc autoconf automake make patch; do

    if ! command -v "$tool" >/dev/null 2>&1; then
        echo "ERROR: Missing required tool: $tool"
        exit 1
    fi

    echo "$tool: $(command -v "$tool")"

done

gcc --version
autoconf --version
make --version

# ============================================================
# 5. Download legacy dependencies
# ============================================================

echo "Downloading legacy dependencies..."

BASE_URL="https://mirror.cs.jmu.edu/pub/msys2/mingw/mingw64"

PACKAGES=(
    "mingw-w64-x86_64-ffmpeg4.4-4.4.6-7-any.pkg.tar.zst"
    "mingw-w64-x86_64-celt-0.11.3-5-any.pkg.tar.zst"
    "mingw-w64-x86_64-libpcap-1.11.0-1-any.pkg.tar.zst"
    "mingw-w64-x86_64-xa65-2.3.14-1-any.pkg.tar.zst"
    "mingw-w64-x86_64-icoutils-0.32.3-3-any.pkg.tar.zst"
)

for package in "${PACKAGES[@]}"; do

    echo "Downloading $package"

    wget -q --show-progress \
        "$BASE_URL/$package" \
        -O "$package"

done

# ============================================================
# 6. Install legacy packages
# ============================================================

echo "Installing legacy dependencies..."

pacman -U --noconfirm --needed \
    ./mingw-w64-x86_64-libpcap-1.11.0-1-any.pkg.tar.zst \
    ./mingw-w64-x86_64-xa65-2.3.14-1-any.pkg.tar.zst \
    ./mingw-w64-x86_64-icoutils-0.32.3-3-any.pkg.tar.zst \
    ./mingw-w64-x86_64-celt-0.11.3-5-any.pkg.tar.zst \
    ./mingw-w64-x86_64-ffmpeg4.4-4.4.6-7-any.pkg.tar.zst

# ============================================================
# 7. Checkout VICE source
# ============================================================

echo "Checking out VICE source..."

if [[ -d vice/.svn ]]; then

    echo "VICE source already exists. Updating..."

    svn update vice

else

    svn checkout \
        svn://svn.code.sf.net/p/vice-emu/code/trunk/vice \
        vice

fi

export USE_SVN_REVISION=1

cd vice

# ============================================================
# 8. Configure VICE
# ============================================================

ARGS=(
    --disable-arch
    --disable-pdf-docs
    --with-png
    --with-gif
    --with-vorbis
    --with-flac
    --enable-ethernet
    --enable-midi
    --enable-cpuhistory
    --enable-platformdox
    --enable-html-docs
    --enable-rs232
    --enable-new8580filter
    --with-resid
    --enable-x64
    --enable-x64-image
    --enable-realdevice
    --enable-ffmpeg
    --enable-gtk3ui
)

# ============================================================
# 9. Set compiler and linker paths
# ============================================================

echo "Configuring compiler and linker paths..."

export CPPFLAGS="-I/mingw64/include"
export LDFLAGS="-L/mingw64/lib"
export PKG_CONFIG_PATH="/mingw64/lib/pkgconfig"

# ============================================================
# 10. Generate configure script
# ============================================================

echo "========================================"
echo " Running autogen.sh"
echo "========================================"

./autogen.sh

# ============================================================
# 11. Configure VICE
# ============================================================

echo "========================================"
echo " Configuring VICE"
echo "========================================"

./configure "${ARGS[@]}"

# ============================================================
# 12. Apply custom patch
# ============================================================

echo "Applying custom VICE patch..."

PATCH_FILE="../patches.zibri"

if [[ -f "$PATCH_FILE" ]]; then

    dos2unix "$PATCH_FILE"

    patch -p0 < "$PATCH_FILE"

else

    echo "ERROR: Patch file not found: $PATCH_FILE"
    exit 1

fi

# ============================================================
# 13. Build VICE
# ============================================================

echo "========================================"
echo " Building VICE"
echo "========================================"

make -j8

# ============================================================
# 14. Create 7z distribution
# ============================================================

echo "========================================"
echo " Creating VICE 7z distribution"
echo "========================================"

make bindist7zip

echo "========================================"
echo " VICE BUILD COMPLETED SUCCESSFULLY"
echo "========================================"
