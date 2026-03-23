# Read version from central config if $2 is not set
if [ -z "$2" ]; then
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    VERSION_FILE="${SCRIPT_DIR}/../cef-version.json"
    if [ -f "$VERSION_FILE" ]; then
        CEF_BUILD_VERSION=$(grep -o '"cef_build_version": *"[^"]*"' "$VERSION_FILE" | sed 's/"cef_build_version": *"//;s/"//')
    else
        echo "ERROR: cef-version.json not found at $VERSION_FILE"
        exit 1
    fi
else
    CEF_BUILD_VERSION="$2"
fi

# Extract version number (part before first +)
CEF_VERSION="${CEF_BUILD_VERSION%%+*}"

BASE="redist"
if [ ! -d "$BASE" ]; then
    mkdir "$BASE"
fi

TMP="$BASE/tmp-$1"
OUTPUT="../package-$1"

if [ "$1" == "osx-x64" ]; then
    ARCH="macosx64";
else
    ARCH="macosarm64";
fi

if [ ! -d "$TMP" ]; then
    mkdir "$TMP"
fi

cd "$TMP"

rm -rf "$OUTPUT"
mkdir "$OUTPUT"
mkdir "$OUTPUT/CEF"
mkdir "$OUTPUT/CEF/Resources"
mkdir "$OUTPUT/CEF/Resources/en.lproj"
mkdir "$OUTPUT/CEF/Resources/de.lproj"

CEFZIP="cef-${CEF_VERSION}.tar.bz2"
CEFBINARIES="cef_binaries-${CEF_VERSION}"

if [ ! -f "$CEFZIP" ]; then
    echo "downloading cef binaries"
    curl -o "$CEFZIP" "https://cef-builds.spotifycdn.com/cef_binary_${CEF_BUILD_VERSION//+/%2B}_${ARCH}_minimal.tar.bz2"
fi

if [ ! -d "$CEFBINARIES" ]; then
    echo "unzipping cef binaries"
    mkdir "$CEFBINARIES"
    tar -jxvf "$CEFZIP" -C "./$CEFBINARIES"
fi

CEFFRAMEWORK_DIR="$(find $CEFBINARIES -name "Release")/Chromium Embedded Framework.framework"

cp "$CEFFRAMEWORK_DIR/Chromium Embedded Framework" "$OUTPUT/CEF/libcef.dylib"
cp "$CEFFRAMEWORK_DIR/Libraries/"* "$OUTPUT/CEF/"
cp "$CEFFRAMEWORK_DIR/Resources/"* "$OUTPUT/CEF/Resources/"
cp "$CEFFRAMEWORK_DIR/Resources/en.lproj/"* "$OUTPUT/CEF/Resources/en.lproj/"
cp "$CEFFRAMEWORK_DIR/Resources/de.lproj/"* "$OUTPUT/CEF/Resources/de.lproj/"
