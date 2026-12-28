#!/bin/sh
set -eu
# Xcode embeds flat placeholder frameworks for these static XCFrameworks.
# The Mac bundle validator rejects them. Keep any genuine dynamic libraries.
for name in Libavcodec Libavdevice Libavfilter Libavformat Libavutil Libswresample Libswscale \
    gmp gnutls hogweed lcms2 libass libbluray libdav1d libfontconfig libfreetype \
    libfribidi libharfbuzz libplacebo libshaderc_combined libsmbclient libsrt libzvbi nettle
do
    embedded="$TARGET_BUILD_DIR/$FRAMEWORKS_FOLDER_PATH/$name.framework"
    if [ -f "$embedded/Info.plist" ] && file "$BUILT_PRODUCTS_DIR/$name.framework/$name" | grep -q 'current ar archive'; then
        destination=$(mktemp -d "$TARGET_TEMP_DIR/static.XXXXXX")
        mv "$embedded" "$destination/"
    fi
done
