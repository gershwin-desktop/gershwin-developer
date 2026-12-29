#!/bin/sh

# Detect platform and define tools accordingly
detect_platform() {
    OS=$(uname -s)
    case "$OS" in
        FreeBSD)
            PLATFORM="freebsd"
            MAKE_CMD="gmake"
            NPROC_CMD="sysctl -n hw.ncpu"
            ;;
        GhostBSD)
            PLATFORM="ghostbsd"
            MAKE_CMD="gmake"
            NPROC_CMD="sysctl -n hw.ncpu"
            ;;
        OpenBSD)
            PLATFORM="openbsd"
            MAKE_CMD="gmake"
            NPROC_CMD="sysctl -n hw.ncpu"
            ;;
        NetBSD)
            PLATFORM="netbsd"
            MAKE_CMD="gmake"
            NPROC_CMD="sysctl -n hw.ncpu"
            # pkgsrc installs into /usr/pkg and the native X11 is in
            # /usr/X11R7; neither is on root's default PATH, and sysctl is
            # in /sbin.
            PATH="$PATH:/sbin:/usr/sbin:/usr/pkg/bin:/usr/pkg/sbin:/usr/X11R7/bin"
            export PATH
            ;;
        NextBSD)
            PLATFORM="nextbsd"
            MAKE_CMD="gmake"
            NPROC_CMD="sysctl -n hw.ncpu"
            ;;
        Linux)
            if [ -f /etc/arch-release ]; then
                PLATFORM="arch"
                MAKE_CMD="make"
                NPROC_CMD="nproc"
            elif  [ -d /etc/apt ]; then
                PLATFORM="debian"
                MAKE_CMD="make"
                NPROC_CMD="nproc"
            elif [ "$([ -f /etc/os-release ] && . /etc/os-release && echo "$ID")" = "void" ]; then
                # Void ships no marker file of its own, so key off os-release
                # like bootstrap.sh does. Sourcing in a subshell keeps the
                # quoting in ID="void" from leaking into the comparison.
                PLATFORM="void"
                MAKE_CMD="make"
                NPROC_CMD="nproc"
            else
                echo "Unsupported Linux distribution"
                exit 1
            fi
            ;;
        MINGW*|MSYS*)
            # Windows, built inside an MSYS2 UCRT64 shell with the
            # mingw-w64 clang toolchain (uname says MINGW64 there too).
            # make is MSYS2's GNU make (never
            # mingw32-make: gnustep-make needs POSIX path handling).
            PLATFORM="windows"
            MAKE_CMD="make"
            NPROC_CMD="nproc"
            ;;
        *)
            echo "Unsupported OS: $OS"
            exit 1
            ;;
    esac
}

# Determine CPU count for parallel builds
get_cpu_count() {
    CPU_COUNT=$($NPROC_CMD 2>/dev/null)
    if [ -z "$CPU_COUNT" ]; then
        CPU_COUNT=1
    fi
    echo "$CPU_COUNT"
}

# Export shared environment
export_vars() {
    export WORKDIR="$(pwd)"
    export REPOS_DIR="$WORKDIR/Library/Sources"
    export CPUS="$(get_cpu_count)"
    echo "Detected platform: $PLATFORM"
    echo "WORKDIR is set to: $WORKDIR"
    echo "REPOS_DIR is set to: $REPOS_DIR"
    echo "CPUS is set to: $CPUS"
}

# Prevent this script from being run directly
if [ "${0##*/}" = "functions.sh" ]; then
    echo "This script is a library and must be sourced, not executed directly."
    exit 1
fi
