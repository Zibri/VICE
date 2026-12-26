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
# 1. Synchronize package databases
# ============================================================

echo "Synchronizing MSYS2 package databases..."

# Avoid a core system upgrade inside the running build.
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
    iconv \
    mingw-w64-x86_64-gcc \
    mingw-w64-x86_64-binutils \
    mingw-w64-x86_64-pkgconf \
    mingw-w64-x86_64-libiconv \
    mingw-w64-x86_64-iconv \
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

if pacman -Si mingw-w64-x86_64-SDL2_image \
    >/dev/null 2>&1; then

    pacman -S --needed --noconfirm \
        mingw-w64-x86_64-SDL2_image

else
    echo "WARNING: SDL2_image unavailable."
    echo "Continuing without SDL2_image."
fi

# ============================================================
# 4. Verify build environment
# ============================================================

echo "========================================"
echo " Checking build environment"
echo "========================================"

REQUIRED_TOOLS=(
    gcc
    cc
    autoconf
    automake
    make
    patch
    iconv
    svn
    wget
    dos2unix
)

for tool in "${REQUIRED_TOOLS[@]}"; do

    if ! command -v "$tool" >/dev/null 2>&1; then

        echo "ERROR: Missing required tool: $tool"
        exit 1

    fi

    echo "$tool: $(command -v "$tool")"

done

echo "========================================"
echo " Compiler versions"
echo "========================================"

gcc --version
autoconf --version
make --version
iconv --version

# ============================================================
# 5. Verify iconv installation
# ============================================================

echo "========================================"
echo " Checking iconv installation"
echo "========================================"

if [[ ! -f /mingw64/bin/iconv.exe ]]; then

    echo "ERROR: /mingw64/bin/iconv.exe missing!"
    exit 1

fi

echo "MinGW64 iconv executable found."

export PATH="/mingw64/bin:/usr/bin:$PATH"

export CPPFLAGS="-I/mingw64/include"
export LDFLAGS="-L/mingw64/lib"
export PKG_CONFIG_PATH="/mingw64/lib/pkgconfig"

# ============================================================
# 6. Download legacy dependencies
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
# 7. Install legacy packages except FFmpeg
# ============================================================

echo "Installing legacy dependencies..."

pacman -U --noconfirm --needed \
    ./mingw-w64-x86_64-libpcap-1.11.0-1-any.pkg.tar.zst \
    ./mingw-w64-x86_64-xa65-2.3.14-1-any.pkg.tar.zst \
    ./mingw-w64-x86_64-icoutils-0.32.3-3-any.pkg.tar.zst \
    ./mingw-w64-x86_64-celt-0.11.3-5-any.pkg.tar.zst

# ============================================================
# 8. Install FFmpeg 4.4 dependency
# ============================================================

echo "========================================"
echo " Checking FFmpeg 4.4 dependencies"
echo "========================================"

# Install libmfx from the repository if available.

if pacman -Si mingw-w64-x86_64-libmfx \
    >/dev/null 2>&1; then

    echo "Installing libmfx..."

    pacman -S --needed --noconfirm \
        mingw-w64-x86_64-libmfx

else

    echo "libmfx unavailable in current repository."
    echo "Attempting archived package installation..."

    LIBMFX_PACKAGE="mingw-w64-x86_64-libmfx-1.35.1-2-any.pkg.tar.zst"

    wget -q --show-progress \
        "$BASE_URL/$LIBMFX_PACKAGE" \
        -O "$LIBMFX_PACKAGE"

    pacman -U --needed --noconfirm \
        "./$LIBMFX_PACKAGE"

fi

# ============================================================
# 9. Install FFmpeg 4.4
# ============================================================

echo "Installing FFmpeg 4.4..."

pacman -U --needed --noconfirm \
    ./mingw-w64-x86_64-ffmpeg4.4-4.4.6-7-any.pkg.tar.zst

# ============================================================
# 10. Verify FFmpeg
# ============================================================

echo "Checking FFmpeg installation..."

if pacman -Q mingw-w64-x86_64-ffmpeg4.4 \
    >/dev/null 2>&1; then

    echo "FFmpeg 4.4 installed successfully."

else

    echo "ERROR: FFmpeg 4.4 installation failed."
    exit 1

fi

# ============================================================
# 11. Checkout VICE source
# ============================================================

echo "========================================"
echo " Checking out VICE source"
echo "========================================"

if [[ -d vice/.svn ]]; then

    echo "VICE source already exists."
    echo "Updating SVN checkout..."

    svn update vice

else

    svn checkout \
        svn://svn.code.sf.net/p/vice-emu/code/trunk/vice \
        vice

fi

export USE_SVN_REVISION=1

cd vice

# ============================================================
# 12. Configure VICE build options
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
# 13. Generate configure script
# ============================================================

echo "========================================"
echo " Running autogen.sh"
echo "========================================"

./autogen.sh

# ============================================================
# 14. Configure VICE
# ============================================================

echo "========================================"
echo " Configuring VICE"
echo "========================================"

echo "Using iconv:"
command -v iconv

echo "Compiler:"
command -v gcc

echo "Compiler flags:"
echo "CPPFLAGS=$CPPFLAGS"
echo "LDFLAGS=$LDFLAGS"

./configure "${ARGS[@]}"

# ============================================================
# 15. Apply custom patch
# ============================================================

echo "========================================"
echo " Applying custom patch"
echo "========================================"

PATCH_FILE="../patches.zibri"

if [[ -f "$PATCH_FILE" ]]; then

    dos2unix "$PATCH_FILE"

    patch -p0 < "$PATCH_FILE"

else

    echo "ERROR: Patch file not found!"
    exit 1

fi

# ============================================================
# 16. Build VICE
# ============================================================

echo "========================================"
echo " Building VICE"
echo "========================================"

make -j8

# ============================================================
# 17. Create 7z distribution
# ============================================================

echo "========================================"
echo " Creating VICE 7z distribution"
echo "========================================"

make bindist7zip

# ============================================================
# 18. Verify distribution
# ============================================================

echo "========================================"
echo " Checking distribution files"
echo "========================================"

shopt -s nullglob

archives=( ./*.7z )

if (( ${#archives[@]} == 0 )); then

    echo "ERROR: No 7z distribution generated!"
    exit 1

fi

for archive in "${archives[@]}"; do
    echo "Generated: $archive"
done

echo "========================================"
echo " VICE BUILD COMPLETED SUCCESSFULLY"
echo "========================================"
