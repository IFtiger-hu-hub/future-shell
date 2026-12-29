#!/usr/bin/env bash
set -euo pipefail

VERSION="1.0.0"
RELEASE="56"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --version)
            VERSION="${2:?Missing value for --version}"
            shift 2
            ;;
        --release)
            RELEASE="${2:?Missing value for --release}"
            shift 2
            ;;
        -h|--help)
            echo "Usage: $0 [--version <ver>] [--release <rel>]"
            exit 0
            ;;
        *)
            echo "Unknown argument: $1" >&2
            exit 1
            ;;
    esac
done

if ! command -v rpmbuild >/dev/null 2>&1; then
    echo "rpmbuild not found. Please install rpm-build." >&2
    exit 1
fi

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="$ROOT/dist"
BUILD_ROOT="$DIST_DIR/rpmbuild"

rm -rf "$BUILD_ROOT"
mkdir -p "$BUILD_ROOT"/{BUILD,BUILDROOT,RPMS,SOURCES,SPECS,SRPMS}

TARBALL="$BUILD_ROOT/SOURCES/future-shell-${VERSION}.tar.gz"
tar -C "$ROOT" -czf "$TARBALL" \
    --exclude='./.git' \
    --exclude='./.openidea' \
    --exclude='./dist' \
    --exclude='__pycache__' \
    --exclude='shared/shaders/build_meniscus_qsb.cpp' \
    --exclude='scripts/build_meniscus_qsb.cpp' \
    --exclude='*.qmlc' \
    --exclude='*.pyc' \
    --exclude='.qmlls.ini' \
    --exclude='./.qt' \
    --exclude='*.rpm' \
    --transform "s,^\.,future-shell-${VERSION}," \
    .

cp "$ROOT/packaging/future-shell.spec" "$BUILD_ROOT/SPECS/future-shell.spec"

rpmbuild \
    --define "_topdir $BUILD_ROOT" \
    --define "pkg_version $VERSION" \
    --define "pkg_release $RELEASE" \
    -ba "$BUILD_ROOT/SPECS/future-shell.spec"

shopt -s nullglob
RPMS=("$BUILD_ROOT"/RPMS/noarch/*.rpm)
SRPMS=("$BUILD_ROOT"/SRPMS/*.rpm)
shopt -u nullglob

for pkg in "${RPMS[@]}" "${SRPMS[@]}"; do
    cp -f "$pkg" "$DIST_DIR/"
    echo "Built: $DIST_DIR/$(basename "$pkg")"
done
