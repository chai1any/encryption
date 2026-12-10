#!/bin/sh
# rr-ilrpc installer (encryption.red)
#
#   curl -fsSL https://encryption.red/install.sh | sh
#   curl -fsSL https://encryption.red/install.sh | sh -s -- --prefix /opt/rr-ilrpc
#   curl -fsSL https://encryption.red/install.sh | sh -s -- --from-source
#
# Downloads a prebuilt rr-ilrpc release tarball plus SHA256SUMS.txt from
# https://encryption.red/releases/<version>/, verifies the SHA-256 checksum
# (hard failure on mismatch), and installs:
#
#   $PREFIX/bin/rr-ilrpc
#   $PREFIX/lib/librr_ilrpc.a
#   $PREFIX/lib/librr_ilrpc.so
#   $PREFIX/include/rr_ilrpc.h

set -eu
umask 022

PROJECT="rr-ilrpc"
VERSION="2.0.0"
RELEASE_TAG="latest"
BASE_URL_DEFAULT="https://encryption.red/releases"
REPO_URL="https://github.com/chai1any/encryption.git"
SUMS_FILE="SHA256SUMS.txt"

PREFIX="${HOME:?HOME is not set}/.local"
BASE_URL_OPT=""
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
  --version VER     Release tag to install (default: latest)
  --base-url URL    Override download base URL
  --from-source     Clone https://github.com/chai1any/encryption and build natively (-march=native)
  -h, --help        Show this help and exit

Examples:
  curl -fsSL https://encryption.red/install.sh | sh
  curl -fsSL https://encryption.red/install.sh | sh -s -- --prefix /usr/local
  curl -fsSL https://encryption.red/install.sh | sh -s -- --from-source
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
        --from-source) FROM_SOURCE=1; shift ;;
        -h|--help)     usage; exit 0 ;;
        --)            shift; break ;;
        *)             die "unknown option: $1 (see --help)" ;;
    esac
done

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

fetch() {
    url="$1"
    dest="$2"
    if have curl; then
        curl -fsSL --retry 3 "$url" -o "$dest"
    elif have wget; then
        wget -qO "$dest" "$url"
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

install_from_source() {
    have git  || die "--from-source requires git"
    have make || die "--from-source requires make"
    have cc   || die "--from-source requires a C compiler (gcc/clang)"
    info "Cloning $REPO_URL..."
    git clone --depth 1 "$REPO_URL" "$TMPDIR_WORK/src" >/dev/null 2>&1
    info "Building rr-ilrpc natively (-march=native)..."
    (cd "$TMPDIR_WORK/src/rr-ilrpc" && make build/librr_ilrpc.a build/librr_ilrpc.so build/rr-ilrpc)
    mkdir -p "$PREFIX/bin" "$PREFIX/lib" "$PREFIX/include"
    install -m 0755 "$TMPDIR_WORK/src/rr-ilrpc/build/rr-ilrpc" "$PREFIX/bin/rr-ilrpc"
    install -m 0644 "$TMPDIR_WORK/src/rr-ilrpc/build/librr_ilrpc.a" "$PREFIX/lib/librr_ilrpc.a"
    install -m 0755 "$TMPDIR_WORK/src/rr-ilrpc/build/librr_ilrpc.so" "$PREFIX/lib/librr_ilrpc.so"
    install -m 0644 "$TMPDIR_WORK/src/rr-ilrpc/include/rr_ilrpc.h" "$PREFIX/include/rr_ilrpc.h"
}

if [ "$FROM_SOURCE" -eq 1 ]; then
    install_from_source
else
    BASE_URL="${BASE_URL_OPT:-${RR_ILRPC_BASE_URL:-$BASE_URL_DEFAULT/$RELEASE_TAG}}"
    BASE_URL="${BASE_URL%/}"
    TARBALL="${PROJECT}-${VERSION}-${OS}-${ARCH}.tar.gz"
    info "Downloading ${TARBALL} from ${BASE_URL}..."
    fetch "${BASE_URL}/${SUMS_FILE}" "$TMPDIR_WORK/${SUMS_FILE}"
    fetch "${BASE_URL}/${TARBALL}" "$TMPDIR_WORK/${TARBALL}"

    expected="$(awk -v f="$TARBALL" '$2 == f || $2 == ("*" f) { print $1; exit }' "$TMPDIR_WORK/${SUMS_FILE}")"
    [ -n "$expected" ] || die "tarball '$TARBALL' not found in ${SUMS_FILE}"
    actual="$(sha256_of "$TMPDIR_WORK/${TARBALL}")"
    if [ "$expected" != "$actual" ]; then
        die "SHA-256 mismatch for ${TARBALL}: expected ${expected}, got ${actual}"
    fi
    info "Verified SHA-256: ${actual}"

    tar -xzf "$TMPDIR_WORK/${TARBALL}" -C "$TMPDIR_WORK"
    STAGE="$TMPDIR_WORK/${PROJECT}-${VERSION}-${OS}-${ARCH}"
    mkdir -p "$PREFIX/bin" "$PREFIX/lib" "$PREFIX/include"
    install -m 0755 "$STAGE/bin/rr-ilrpc" "$PREFIX/bin/rr-ilrpc"
    install -m 0644 "$STAGE/lib/librr_ilrpc.a" "$PREFIX/lib/librr_ilrpc.a"
    install -m 0755 "$STAGE/lib/librr_ilrpc.so" "$PREFIX/lib/librr_ilrpc.so"
    install -m 0644 "$STAGE/include/rr_ilrpc.h" "$PREFIX/include/rr_ilrpc.h"
fi

info "Installed to ${PREFIX}:"
say "  ${PREFIX}/bin/rr-ilrpc"
say "  ${PREFIX}/lib/librr_ilrpc.a"
say "  ${PREFIX}/lib/librr_ilrpc.so"
say "  ${PREFIX}/include/rr_ilrpc.h"

if "$PREFIX/bin/rr-ilrpc" selftest >/dev/null 2>&1; then
    info "$("$PREFIX/bin/rr-ilrpc" selftest)"
else
    warn "prebuilt binary failed selftest (OpenSSL ABI mismatch?); re-run with --from-source to build against your local libcrypto"
fi

case ":${PATH:-}:" in
    *":${PREFIX}/bin:"*) ;;
    *) say "Add ${PREFIX}/bin to your PATH:  export PATH=\"${PREFIX}/bin:\$PATH\"" ;;
esac
