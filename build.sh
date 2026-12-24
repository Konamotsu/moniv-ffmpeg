#!/usr/bin/env bash
set -euo pipefail
[[ ${MSYSTEM:-} == UCRT64 ]] || { echo 'Run inside MSYS2 UCRT64' >&2; exit 1; }
ROOT=$(cd -- "$(dirname -- "$0")" && pwd)
cd "$ROOT"
PREFIX="$ROOT/work/prefix"
JOBS=${JOBS:-8}
export LC_ALL=C
export SOURCE_DATE_EPOCH=1795132800
export PKG_CONFIG_LIBDIR="$PREFIX/lib/pkgconfig"
export PKG_CONFIG_PATH="$PKG_CONFIG_LIBDIR"
mkdir -p "$PREFIX" work/logs
exec > >(tee work/logs/build.log) 2>&1
pacman -Q > work/logs/toolchain-packages.txt
gcc --version > work/logs/compiler.txt

# This editor needs just one external codec library.
pushd work/src/x264
./configure --prefix="$PREFIX" --host=x86_64-w64-mingw32 \
  --enable-static --disable-cli --disable-opencl --bit-depth=8 --chroma-format=420
make -j "$JOBS"
make install-lib-static
popd

mkdir -p work/ffmpeg
pushd work/ffmpeg
../src/ffmpeg/configure --prefix=/moniv-ffmpeg --arch=x86_64 --target-os=mingw32 \
  --disable-everything --disable-autodetect --disable-network \
  --disable-shared --enable-static --disable-debug --disable-doc \
  --disable-ffplay --enable-ffmpeg --enable-ffprobe \
  --disable-avdevice --disable-swresample \
  --enable-gpl --enable-version3 --enable-libx264 \
  --enable-decoder=rawvideo,ffv1,h264 \
  --enable-encoder=libx264,ffv1,rawvideo \
  --enable-demuxer=rawvideo,matroska,mov \
  --enable-muxer=mp4,matroska,rawvideo \
  --enable-parser=h264,ffv1 \
  --enable-protocol=file,pipe \
  --enable-filter=scale,format,split,alphaextract,hstack \
  --pkg-config-flags=--static --extra-ldflags="-static -static-libgcc" \
  --extra-version=moniv-live2d-r1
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
