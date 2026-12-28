#!/usr/bin/env bash
#
# Build the kernel for rosy (Redmi 5). Usage: ./build.sh [-c|--clean]
SECONDS=0
if [ "$#" -gt 1 ] || [[ ! "${1:-}" =~ ^(|-c|--clean)$ ]]; then
    echo "Usage: $0 [-c|--clean]" >&2
    exit 1
fi
cd "$(dirname "$(readlink -f "$0")")" || exit 1
export TZ=Asia/Jakarta
BUILD_DATE="$(date +"%Y%m%d-%H%M")"
ZIPNAME="Bonz-rosy-${BUILD_DATE}.zip"
LOG_FILE="log-${BUILD_DATE}.txt"
TC_DIR="$(pwd)/../tc/"
# AOSP Clang 12
CLANG_REV="${CLANG_REV:-clang-r416183b}"
CLANG_BRANCH="${CLANG_BRANCH:-android12-release}"
CLANG_URL="${CLANG_URL:-https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+archive/refs/heads/${CLANG_BRANCH}/${CLANG_REV}.tar.gz}"
CLANG_DIR="${TC_DIR}${CLANG_REV}"
GCC_64_DIR="${TC_DIR}aarch64-linux-android-4.9"
GCC_32_DIR="${TC_DIR}arm-linux-androideabi-4.9"
AK3_REPO="${AK3_REPO:-https://github.com/rayrzy/Anykernel3}"
AK3_BRANCH="${AK3_BRANCH:-master}"
DEFCONFIG="rosy-perf_defconfig"
IMAGE="out/arch/arm64/boot/Image.gz-dtb"

# ===== TELEGRAM (optional: export TG_BOT_TOKEN and TG_CHAT_ID) =====
BOT_TOKEN="${TG_BOT_TOKEN:-}"
CHAT_ID="${TG_CHAT_ID:-}"
API_URL="https://api.telegram.org/bot${BOT_TOKEN}"

tg_msg() {
    [ -n "$BOT_TOKEN" ] && [ -n "$CHAT_ID" ] || return 0
    curl -fsS -X POST "${API_URL}/sendMessage" \
        -d chat_id="${CHAT_ID}" -d parse_mode=HTML \
        --data-urlencode text="$1" > /dev/null
}

tg_file() {
    [ -n "$BOT_TOKEN" ] && [ -n "$CHAT_ID" ] || return 0
    curl -fsS -X POST "${API_URL}/sendDocument" \
        -F chat_id="${CHAT_ID}" -F document=@"$1" -F caption="$2" > /dev/null
}

die() {
    echo "$1" >&2
    tg_msg "❌ <b>$1</b>"
    exit 1
}

for cmd in curl git make tar zip; do
    command -v "$cmd" > /dev/null || die "Missing dependency: $cmd"
done

# ===== ENV =====
export PATH="$CLANG_DIR/bin:$GCC_64_DIR/bin:$GCC_32_DIR/bin:$PATH"
export KBUILD_BUILD_VERSION="1"
export KBUILD_BUILD_USER="rzy"
export KBUILD_BUILD_HOST="capyz"

grep -q CLANG_TRIPLE Makefile || die "Makefile has no CLANG_TRIPLE support"

tg_msg "🚀 <b>Kernel Build Started</b>
Device: <b>Redmi 5 (rosy)</b>
Time: <code>$(date)</code>"

# ===== TOOLCHAIN =====
if ! [ -x "${CLANG_DIR}/bin/clang" ]; then
    echo "Downloading ${CLANG_REV}..."
    rm -rf "${CLANG_DIR}"
    mkdir -p "${CLANG_DIR}"
    CLANG_TGZ="$(mktemp)"
    curl -fL --retry 3 -o "${CLANG_TGZ}" "${CLANG_URL}" \
        && tar -xzf "${CLANG_TGZ}" -C "${CLANG_DIR}" \
        && [ -x "${CLANG_DIR}/bin/clang" ] \
        || { rm -rf "${CLANG_DIR}" "${CLANG_TGZ}"; die "Failed to download Clang"; }
    rm -f "${CLANG_TGZ}"
fi

clone_gcc() {
    [ -x "$2/bin/$3" ] && return 0
    rm -rf "$2"
    git clone --depth=1 -b lineage-19.1 \
        "https://github.com/LineageOS/android_prebuilts_gcc_linux-x86_$1.git" "$2" \
        || { rm -rf "$2"; die "Failed to clone GCC $1"; }
}
clone_gcc aarch64_aarch64-linux-android-4.9 "$GCC_64_DIR" aarch64-linux-android-ld
clone_gcc arm_arm-linux-androideabi-4.9 "$GCC_32_DIR" arm-linux-androideabi-ld

# ===== BUILD =====
[[ "$1" == "-c" || "$1" == "--clean" ]] && rm -rf out
mkdir -p out

MAKE_ARGS=(
    O=out ARCH=arm64 CC=clang
    CROSS_COMPILE=aarch64-linux-android-
    CROSS_COMPILE_ARM32=arm-linux-androideabi-
    CLANG_TRIPLE=aarch64-linux-gnu-
)

make "${MAKE_ARGS[@]}" "$DEFCONFIG" 2>&1 | tee "$LOG_FILE"
if [ "${PIPESTATUS[0]}" -ne 0 ]; then
    tg_file "$LOG_FILE" "❌ Defconfig Failed - ${BUILD_DATE} WIB"
    die "Defconfig failed, check $LOG_FILE"
fi

rm -f "$IMAGE"
make -j"$(nproc --all)" "${MAKE_ARGS[@]}" Image.gz-dtb 2>&1 | tee -a "$LOG_FILE"
BUILD_RC=${PIPESTATUS[0]}

if [ "$BUILD_RC" -ne 0 ] || [ ! -f "$IMAGE" ]; then
    tg_file "$LOG_FILE" "❌ Build Failed - ${BUILD_DATE} WIB (exit ${BUILD_RC})"
    die "Build failed, check $LOG_FILE"
fi

# ===== ZIP =====
AK3_DIR="$(mktemp -d)"
trap 'rm -rf "$AK3_DIR"' EXIT
git clone -q --depth=1 -b "$AK3_BRANCH" "$AK3_REPO" "$AK3_DIR" || die "Failed to clone AnyKernel3"

cp "$IMAGE" "$AK3_DIR/"
OUT_ZIP="$(pwd)/$ZIPNAME"
(cd "$AK3_DIR" && zip -r9 "$OUT_ZIP" * -x '*.git*' README.md '*placeholder') || die "Zipping failed"

echo "Completed in $((SECONDS / 60))m $((SECONDS % 60))s: $ZIPNAME"
tg_file "$ZIPNAME" "📦 Kernel Build Finished ⏱ $((SECONDS / 60))m $((SECONDS % 60))s"
tg_file "$LOG_FILE" "✅ Build Success - ${BUILD_DATE} WIB"
tg_msg "🎉 <b>Done!</b>"
exit 0
