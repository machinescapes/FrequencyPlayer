#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
script="$PWD/Scripts/build-remuxer.sh"
version=7.1.6
archive="$PWD/.build/ffmpeg-$version.tar.xz"
mkdir -p .build
if [[ ! -f "$archive" ]]; then
  curl -fsSL --retry 3 "https://ffmpeg.org/releases/ffmpeg-$version.tar.xz" -o "$archive.part"
  mv "$archive.part" "$archive"
fi
echo "d1406dea139dba8b99409d78222272fe25fe30cc5dad7e11c70874f45e4ed17f  $archive" | shasum -a 256 -c -
products=()
for arch in ${ARCHS:-$(uname -m)}; do
  dir="$PWD/.build/remux-$version-$arch"
  if [[ ! -x "$dir/bin" || "$script" -nt "$dir/bin" ]]; then
    mkdir -p "$dir"
    (
      cd "$dir"
      tar xf "$archive" --strip-components=1
      unset CFLAGS CPPFLAGS LDFLAGS
      ./configure --arch="$arch" --cc="clang -arch $arch" --enable-cross-compile --target-os=darwin \
        --disable-autodetect --disable-network --disable-doc --disable-debug --disable-x86asm \
        --disable-everything --disable-ffplay --disable-ffprobe --enable-ffmpeg \
        --enable-demuxer=hls,mpegts --enable-muxer=mp4 --enable-protocol=file \
        --enable-parser=h264,hevc,aac,ac3 --enable-decoder=h264,hevc,aac,ac3,eac3 \
        --enable-bsf=aac_adtstoasc,extract_extradata > configure.log
      make -j4 ffmpeg > build.log
      cp ffmpeg bin
    )
  fi
  products+=("$dir/bin")
done
out="${TARGET_BUILD_DIR:-$PWD/.build}/${CONTENTS_FOLDER_PATH:-Remux}"
mkdir -p "$out/Helpers" "$out/Resources/FFmpeg"
lipo -create "${products[@]}" -output "$out/Helpers/ffmpeg"
codesign -f -s "${EXPANDED_CODE_SIGN_IDENTITY:--}" "$out/Helpers/ffmpeg"
cp "$archive" "$dir/COPYING.LGPLv2.1" "$script" "$out/Resources/FFmpeg/"
