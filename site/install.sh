#!/bin/sh
# rr-ilrpc installer (encryption.red)
#
#   curl -fsSL https://encryption.red/install.sh | sh
#   curl -fsSL https://encryption.red/install.sh | sh -s -- --prefix /opt/rr-ilrpc
#   curl -fsSL https://encryption.red/install.sh | sh -s -- --version 2.0.0
#   curl -fsSL https://encryption.red/install.sh | sh -s -- --from-source
#
# Prebuilt mode (default): downloads SHA256SUMS.txt and the release tarball from one release
# directory, by default https://encryption.red/releases/latest/ or, with --version VER,
# https://encryption.red/releases/vVER/. The tarball name is resolved from SHA256SUMS.txt
# (rr-ilrpc-VER-linux-x86_64.tar.gz for --version VER; the single listed rr-ilrpc tarball for
# latest), and its SHA-256 is verified (hard failure on mismatch).
#
# Source mode (--from-source): clones the repository (the tag vVER for --version VER, which must
# exist, or the default branch for latest) and builds natively with -march=native.
#
# In both modes the build is staged in a temporary directory and `rr-ilrpc selftest` runs once
# there. Only if the selftest passes are these files installed (nothing under the prefix is
# created or replaced before that point):
#
#   $PREFIX/bin/rr-ilrpc
#   $PREFIX/lib/librr_ilrpc.a
#   $PREFIX/lib/librr_ilrpc.so
#   $PREFIX/include/rr_ilrpc.h
#
# Environment overrides (mainly for mirrors and testing):
#   RR_ILRPC_RELEASES_URL  releases root containing latest/ and vVER/ (default https://encryption.red/releases)
#   RR_ILRPC_BASE_URL      one release directory, same meaning as --base-url
#   RR_ILRPC_REPO_URL      git repository for --from-source, same meaning as --repo

set -eu
umask 022

PROJECT="rr-ilrpc"
RELEASE_TAG="latest"
RELEASES_URL="${RR_ILRPC_RELEASES_URL:-https://encryption.red/releases}"
REPO_URL="${RR_ILRPC_REPO_URL:-https://github.com/chai1any/encryption.git}"
SUMS_FILE="SHA256SUMS.txt"

PREFIX="${HOME:?HOME is not set}/.local"
BASE_URL_OPT="${RR_ILRPC_BASE_URL:-}"
FROM_SOURCE=0

say()  { printf '%s\n' "$*" >&2; }
info() { printf '==> %s\n' "$*" >&2; }
warn() { printf 'warning: %s\n' "$*" >&2; }
die()  { printf 'error: %s\n' "$*" >&2; exit 1; }
have() { command -v "$1" >/dev/null 2>&1; }

usage() {
    cat <<EOF
rr-ilrpc installer (https://encryption.red)

Usage: install.sh [OPTIONS]

Options:
  --prefix DIR      Install prefix (default: \$HOME/.local)
  --version VER     Release to install: 'latest' (default) or a version such as 2.0.0 (v2.0.0 also
                    accepted). Prebuilt mode downloads from <releases>/vVER/; --from-source builds the
                    git tag vVER, which must exist.
  --base-url URL    Download from this release directory (it must contain SHA256SUMS.txt and the
                    tarball) instead of <releases>/latest or <releases>/vVER
  --from-source     Clone the repository and build natively (-march=native)
  --repo URL        Repository for --from-source (default: https://github.com/chai1any/encryption.git)
  -h, --help        Show this help and exit

The staged build must pass 'rr-ilrpc selftest' before anything is installed; on failure the
installer exits with status 1 and leaves the prefix untouched.

Examples:
  curl -fsSL https://encryption.red/install.sh | sh
  curl -fsSL https://encryption.red/install.sh | sh -s -- --prefix /usr/local
  curl -fsSL https://encryption.red/install.sh | sh -s -- --from-source --version 2.0.0
EOF
}

need_arg() {
    [ "$2" -ge 2 ] || die "option '$1' requires an argument (see --help)"
}

while [ $# -gt 0 ]; do
    case "$1" in
        --prefix)      need_arg "$1" $#; PREFIX="$2"; shift 2 ;;
        --prefix=*)    PREFIX="${1#*=}"; shift ;;
        --version)     need_arg "$1" $#; RELEASE_TAG="$2"; shift 2 ;;
        --version=*)   RELEASE_TAG="${1#*=}"; shift ;;
        --base-url)    need_arg "$1" $#; BASE_URL_OPT="$2"; shift 2 ;;
        --base-url=*)  BASE_URL_OPT="${1#*=}"; shift ;;
        --repo)        need_arg "$1" $#; REPO_URL="$2"; shift 2 ;;
        --repo=*)      REPO_URL="${1#*=}"; shift ;;
        --from-source) FROM_SOURCE=1; shift ;;
        -h|--help)     usage; exit 0 ;;
        --)            shift; break ;;
        *)             die "unknown option: $1 (see --help)" ;;
    esac
done

# Release selection: VERSION_WANT is empty for latest; otherwise the bare version (2.0.0), which
# names both the release directory / git tag (v2.0.0) and the tarball (rr-ilrpc-2.0.0-...).
case "$RELEASE_TAG" in
    ''|*[!A-Za-z0-9._-]*) die "invalid --version '$RELEASE_TAG' (expected 'latest' or a version such as 2.0.0)" ;;
esac
if [ "$RELEASE_TAG" = latest ]; then
    VERSION_WANT=""
    RELEASE_DIR="latest"
    GIT_TAG=""
else
    case "$RELEASE_TAG" in
        v[0-9]*) VERSION_WANT="${RELEASE_TAG#v}" ;;
        *)       VERSION_WANT="$RELEASE_TAG" ;;
    esac
    case "$VERSION_WANT" in
        [0-9]*) ;;
        *) die "invalid --version '$RELEASE_TAG' (expected 'latest' or a version such as 2.0.0)" ;;
    esac
    RELEASE_DIR="v$VERSION_WANT"
    GIT_TAG="v$VERSION_WANT"
fi

case "$PREFIX" in
    /*) ;;
    *)  PREFIX="$(pwd)/$PREFIX" ;;
esac
PREFIX="${PREFIX%/}"
[ -n "$PREFIX" ] || PREFIX="/"

uname_s="$(uname -s 2>/dev/null || echo unknown)"
uname_m="$(uname -m 2>/dev/null || echo unknown)"

case "$uname_s" in
    Linux) OS="linux" ;;
    *)     die "unsupported OS '$uname_s' (RR-ILRPC v2 requires Linux x86_64 with AVX-512 + VPCLMULQDQ)" ;;
esac

case "$uname_m" in
    x86_64|amd64) ARCH="x86_64" ;;
    *)            die "unsupported architecture '$uname_m' (requires x86_64 with AVX-512 + VPCLMULQDQ)" ;;
esac

if [ -r /proc/cpuinfo ]; then
    if ! grep -q "avx512f" /proc/cpuinfo || ! grep -q "vpclmulqdq" /proc/cpuinfo; then
        warn "CPU flags avx512f and/or vpclmulqdq were not detected in /proc/cpuinfo; binary requires AVX-512 + VPCLMULQDQ"
    fi
fi

TMPDIR_WORK="$(mktemp -d)"
trap 'rm -rf "$TMPDIR_WORK"' EXIT INT TERM
STAGE="$TMPDIR_WORK/stage"

fetch() {
    url="$1"
    dest="$2"
    if have curl; then
        curl -fsSL --retry 3 "$url" -o "$dest" || die "download failed: $url"
    elif have wget; then
        wget -qO "$dest" "$url" || die "download failed: $url"
    else
        die "neither curl nor wget is installed"
    fi
}

sha256_of() {
    if have sha256sum; then
        sha256sum "$1" | awk '{print $1}'
    elif have shasum; then
        shasum -a 256 "$1" | awk '{print $1}'
    else
        die "neither sha256sum nor shasum is installed"
    fi
}

stage_from_source() {
    have git  || die "--from-source requires git"
    have make || die "--from-source requires make"
    have cc   || die "--from-source requires a C compiler (gcc/clang)"
    src="$TMPDIR_WORK/src"
    if [ -n "$GIT_TAG" ]; then
        info "Checking that tag $GIT_TAG exists in $REPO_URL..."
        git ls-remote --exit-code --tags "$REPO_URL" "refs/tags/$GIT_TAG" >/dev/null 2>&1 ||
            die "tag '$GIT_TAG' not found in $REPO_URL (omit --version to build the default branch)"
        info "Cloning $REPO_URL at tag $GIT_TAG..."
        git clone --quiet --depth 1 --branch "$GIT_TAG" "$REPO_URL" "$src" >/dev/null 2>&1 ||
            die "git clone of tag '$GIT_TAG' from $REPO_URL failed"
    else
        info "Cloning $REPO_URL (default branch)..."
        git clone --quiet --depth 1 "$REPO_URL" "$src" >/dev/null 2>&1 || die "git clone of $REPO_URL failed"
    fi
    info "Building rr-ilrpc natively (-march=native)..."
    (cd "$src/rr-ilrpc" && make build/librr_ilrpc.a build/librr_ilrpc.so build/rr-ilrpc) >&2 ||
        die "build failed; nothing was installed"
    mkdir -p "$STAGE/bin" "$STAGE/lib" "$STAGE/include"
    cp "$src/rr-ilrpc/build/rr-ilrpc" "$STAGE/bin/rr-ilrpc"
    cp "$src/rr-ilrpc/build/librr_ilrpc.a" "$STAGE/lib/librr_ilrpc.a"
    cp "$src/rr-ilrpc/build/librr_ilrpc.so" "$STAGE/lib/librr_ilrpc.so"
    cp "$src/rr-ilrpc/include/rr_ilrpc.h" "$STAGE/include/rr_ilrpc.h"
}

stage_prebuilt() {
    base="${BASE_URL_OPT:-$RELEASES_URL/$RELEASE_DIR}"
    base="${base%/}"
    info "Fetching ${SUMS_FILE} from ${base}..."
    fetch "${base}/${SUMS_FILE}" "$TMPDIR_WORK/${SUMS_FILE}"
    # Tarball names listed in SHA256SUMS.txt (a leading '*' marks binary mode).
    listed="$(awk '{ f = $2; sub(/^\*/, "", f); print f }' "$TMPDIR_WORK/${SUMS_FILE}" |
        grep -E "^${PROJECT}-[0-9][A-Za-z0-9._-]*-${OS}-${ARCH}\.tar\.gz\$" || true)"
    if [ -n "$VERSION_WANT" ]; then
        TARBALL="${PROJECT}-${VERSION_WANT}-${OS}-${ARCH}.tar.gz"
        printf '%s\n' "$listed" | grep -qxF "$TARBALL" ||
            die "release $VERSION_WANT: ${TARBALL} is not listed in ${base}/${SUMS_FILE}"
    else
        [ -n "$listed" ] || die "no ${PROJECT} ${OS}-${ARCH} tarball listed in ${base}/${SUMS_FILE}"
        [ "$(printf '%s\n' "$listed" | wc -l)" -eq 1 ] ||
            die "several tarballs listed in ${base}/${SUMS_FILE}; pick one with --version"
        TARBALL="$listed"
    fi
    info "Downloading ${TARBALL}..."
    fetch "${base}/${TARBALL}" "$TMPDIR_WORK/${TARBALL}"
    expected="$(awk -v f="$TARBALL" '$2 == f || $2 == ("*" f) { print $1; exit }' "$TMPDIR_WORK/${SUMS_FILE}")"
    actual="$(sha256_of "$TMPDIR_WORK/${TARBALL}")"
    [ "$expected" = "$actual" ] || die "SHA-256 mismatch for ${TARBALL}: expected ${expected}, got ${actual}"
    info "Verified SHA-256: ${actual}"
    mkdir -p "$TMPDIR_WORK/extract"
    tar -xzf "$TMPDIR_WORK/${TARBALL}" -C "$TMPDIR_WORK/extract" || die "cannot extract ${TARBALL}"
    top="$TMPDIR_WORK/extract/${TARBALL%.tar.gz}"
    for f in bin/rr-ilrpc lib/librr_ilrpc.a lib/librr_ilrpc.so include/rr_ilrpc.h; do
        [ -f "$top/$f" ] || die "${TARBALL} does not contain ${TARBALL%.tar.gz}/$f"
    done
    mv "$top" "$STAGE"
}

if [ "$FROM_SOURCE" -eq 1 ]; then
    [ -z "$BASE_URL_OPT" ] || die "--base-url applies to prebuilt downloads and cannot be combined with --from-source"
    stage_from_source
else
    stage_prebuilt
fi

# One selftest, on the staged binary, before anything under the prefix is touched.
info "Running selftest on the staged build..."
if ! selftest_out="$("$STAGE/bin/rr-ilrpc" selftest 2>&1)"; then
    say "$selftest_out"
    if [ "$FROM_SOURCE" -eq 1 ]; then
        die "staged rr-ilrpc failed its selftest; nothing was installed to ${PREFIX}"
    fi
    die "staged rr-ilrpc failed its selftest (CPU without AVX-512 + VPCLMULQDQ, or OpenSSL ABI mismatch?); nothing was installed to ${PREFIX}. Re-run with --from-source to build against your local libcrypto"
fi

mkdir -p "$PREFIX/bin" "$PREFIX/lib" "$PREFIX/include"
install -m 0755 "$STAGE/bin/rr-ilrpc" "$PREFIX/bin/rr-ilrpc"
install -m 0644 "$STAGE/lib/librr_ilrpc.a" "$PREFIX/lib/librr_ilrpc.a"
install -m 0755 "$STAGE/lib/librr_ilrpc.so" "$PREFIX/lib/librr_ilrpc.so"
install -m 0644 "$STAGE/include/rr_ilrpc.h" "$PREFIX/include/rr_ilrpc.h"

info "Installed to ${PREFIX}:"
say "  ${PREFIX}/bin/rr-ilrpc"
say "  ${PREFIX}/lib/librr_ilrpc.a"
say "  ${PREFIX}/lib/librr_ilrpc.so"
say "  ${PREFIX}/include/rr_ilrpc.h"
info "$selftest_out"

case ":${PATH:-}:" in
    *":${PREFIX}/bin:"*) ;;
    *) say "Add ${PREFIX}/bin to your PATH:  export PATH=\"${PREFIX}/bin:\$PATH\"" ;;
esac
