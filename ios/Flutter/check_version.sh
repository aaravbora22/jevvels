#!/bin/sh
# Stops a build that mixes up Jevvels and Jevvels v2.
#
# Flutter remembers the version it built last. Archiving Jevvels in Xcode right
# after building Jevvels v2 would otherwise ship an App Store app that uses the
# prototype server.

case "$CONFIGURATION" in
  *-v2) wanted=v2; bundle=com.vasskep.jevvel.v2 ;;
  *) wanted=; bundle=com.vasskep.jevvel ;;
esac

remembered="$FLAVOR"
for define in $(echo "$DART_DEFINES" | tr ',' ' '); do
  text=$(echo "$define" | base64 --decode)
  case "$text" in
    FLUTTER_APP_FLAVOR=*) remembered="${text#FLUTTER_APP_FLAVOR=}" ;;
  esac
done

if [ "$remembered" != "$wanted" ]; then
  echo "error: This is a build of '${wanted:-Jevvels}', but Flutter last prepared '${remembered:-Jevvels}'. Run 'flutter build ios --config-only${wanted:+ --flavor $wanted}' and build again."
  exit 1
fi
if [ "$PRODUCT_BUNDLE_IDENTIFIER" != "$bundle" ]; then
  echo "error: '${wanted:-Jevvels}' must have the app ID $bundle, not $PRODUCT_BUNDLE_IDENTIFIER."
  exit 1
fi
