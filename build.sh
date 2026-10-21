#!/usr/bin/env bash
set -euo pipefail
[[ ${MSYSTEM:-} == UCRT64 ]] || { echo 'Run inside MSYS2 UCRT64' >&2; exit 1; }
ROOT=$(cd -- "$(dirname -- "$0")" && pwd)
cd "$ROOT"
PREFIX="$ROOT/work/prefix"
JOBS=${JOBS:-8}
export LC_ALL=C
export SOURCE_DATE_EPOCH=1787323120
export PKG_CONFIG_LIBDIR="$PREFIX/lib/pkgconfig"
export PKG_CONFIG_PATH="$PKG_CONFIG_LIBDIR"
mkdir -p "$PREFIX" work/logs
exec > >(tee work/logs/build.log) 2>&1
pacman -Q > work/logs/toolchain-packages.txt
gcc --version > work/logs/compiler.txt

# Build dependencies from the exact source archives recorded in sources.lock.json.
cmake -S work/src/zlib -B work/zlib -G Ninja \
  -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$PREFIX" \
  -DZLIB_BUILD_SHARED=OFF -DZLIB_BUILD_STATIC=ON -DZLIB_BUILD_TESTING=OFF
cmake --build work/zlib --target zlibstatic --parallel "$JOBS"
mkdir -p "$PREFIX/include" "$PREFIX/lib"
cp work/zlib/libzs.a "$PREFIX/lib/libz.a"
cp work/src/zlib/zlib.h work/zlib/zconf.h "$PREFIX/include/"

pushd work/src/x264
./configure --prefix="$PREFIX" --host=x86_64-w64-mingw32 \
  --enable-static --disable-cli --disable-opencl --bit-depth=8 --chroma-format=420
make -j "$JOBS"
make install-lib-static
popd

pushd work/src/libvpx
./configure --prefix="$PREFIX" --target=x86_64-win64-gcc \
  --enable-static --disable-shared --disable-examples --disable-tools \
  --disable-docs --disable-unit-tests --disable-vp8 --disable-vp9-encoder \
  --enable-vp9-decoder --disable-libyuv
make -j "$JOBS"
make install
popd

mkdir -p work/ffmpeg
pushd work/ffmpeg
../src/ffmpeg/configure --prefix="$PREFIX" --arch=x86_64 --target-os=mingw32 \
  --disable-everything --disable-autodetect --disable-network \
  --disable-shared --enable-static --disable-debug --disable-doc \
  --disable-ffplay --enable-ffmpeg --enable-ffprobe \
  --disable-avdevice --disable-swresample \
  --enable-gpl --enable-version3 --enable-libx264 --enable-libvpx --enable-zlib \
  --enable-decoder=libvpx_vp9,vp9,h264 \
  --enable-encoder=libx264,png,wrapped_avframe,rawvideo \
  --enable-demuxer=matroska,mov \
  --enable-muxer=mp4,image2,null,rawvideo \
  --enable-parser=h264,vp9 \
  --enable-protocol=file,pipe \
  --enable-filter=scale,crop,format,split,alphaextract,alphamerge,hstack,bbox,metadata,fps \
  --pkg-config-flags=--static --extra-cflags="-I$PREFIX/include" \
  --extra-ldflags="-L$PREFIX/lib -static -static-libgcc" \
  --extra-version=moniv-r1
make -j "$JOBS"
cp config.h config_components.h config.asm ffbuild/config.log "$ROOT/work/logs/"
popd
mkdir -p work/bin
cp work/ffmpeg/ffmpeg.exe work/ffmpeg/ffprobe.exe work/bin/
strip work/bin/*.exe
for tool in ffmpeg ffprobe; do
  objdump -p "work/bin/$tool.exe" | sed -n 's/.*DLL Name: //p' > "work/logs/$tool-imports.txt"
  "work/bin/$tool.exe" -hide_banner -version > "work/logs/$tool-version.txt"
done
for capability in decoders encoders demuxers muxers protocols filters; do
  work/bin/ffmpeg.exe -hide_banner -"$capability" > "work/logs/$capability.txt"
done
echo 'Build complete. Run verify-build.ps1, then package.ps1.'
