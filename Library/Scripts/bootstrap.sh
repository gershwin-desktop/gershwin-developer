#!/bin/sh

# Check if the script is run as root. On Windows (MSYS2) the build is a
# per-user affair - pacman and the /System tree live inside the MSYS2 root, so
# there is no root user to require.
case "$(uname -s)" in
  MINGW*|MSYS*) ;;
  *)
    if [ "$(id -u)" -ne 0 ]; then
        echo "This script must be run as root."
        exit 1
    fi
    ;;
esac

# Detect OS. MSYS2 has no /etc/os-release, so the Windows check comes first.
case "$(uname -s)" in
  MINGW*|MSYS*) OS_ID="windows" ;;
  *) OS_ID="" ;;
esac
if [ -n "$OS_ID" ]; then
    :
elif [ -f /etc/os-release ]; then
    . /etc/os-release
    OS_ID="$ID"
    OS_LIKE="$ID_LIKE"
elif [ "$(uname -s)" = "NextBSD" ]; then
    OS_ID="nextbsd"
elif [ "$(uname -s)" = "FreeBSD" ]; then
    OS_ID="freebsd"
elif [ "$(uname -s)" = "OpenBSD" ]; then
    OS_ID="openbsd"
elif [ "$(uname -s)" = "NetBSD" ]; then
    OS_ID="netbsd"
else
    echo "Unsupported or unknown OS."
    exit 1
fi

echo "Detected OS: $OS_ID"

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
BASE_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
REQUIREMENTS_FILE="$BASE_DIR/Library/OSSupport/${OS_ID}.txt"

if [ ! -f "$REQUIREMENTS_FILE" ]; then
    echo "No requirements file found for OS: $OS_ID"
    echo "Expected: $REQUIREMENTS_FILE"
    exit 1
fi

echo "Checking packages in: $REQUIREMENTS_FILE"

missing=""

case "$OS_ID" in
  arch|artix|manjaro)
    while IFS= read -r pkg || [ -n "$pkg" ]; do
      [ -z "$pkg" ] && continue
      if ! pacman -Qi "$pkg" >/dev/null 2>&1; then
        missing="$missing $pkg"
      fi
    done < "$REQUIREMENTS_FILE"

    if [ -n "$missing" ]; then
      echo "Installing:$missing"
      pacman -S --noconfirm $missing
    else
      echo "All required packages are already installed."
    fi
    ;;

  debian|devuan|ubuntu|zorin)
    while IFS= read -r pkg || [ -n "$pkg" ]; do
      pkg="${pkg%%#*}"           # strip comments after #
      pkg="$(echo "$pkg" | xargs)" # trim whitespace
      [ -z "$pkg" ] && continue
      if ! dpkg-query -W -f='${Status}' "$pkg" 2>/dev/null | grep -q "install ok installed"; then
        missing="$missing $pkg"
      fi
    done < "$REQUIREMENTS_FILE"

    if [ -n "$missing" ]; then
      echo "Missing packages:$missing"
      echo "Updating apt cache..."
      apt-get update -y
      echo "Installing:$missing"
      DEBIAN_FRONTEND=noninteractive apt-get install -y $missing
    else
      echo "All required packages are already installed."
    fi
    ;;

  freebsd)
    while IFS= read -r pkg || [ -n "$pkg" ]; do
      [ -z "$pkg" ] && continue
      if ! pkg info "$pkg" >/dev/null 2>&1; then
        missing="$missing $pkg"
      fi
    done < "$REQUIREMENTS_FILE"

    if [ -n "$missing" ]; then
      echo "Installing:$missing"
      pkg install -y $missing
    else
      echo "All required packages are already installed."
    fi
    ;;

  ghostbsd)
    while IFS= read -r pkg || [ -n "$pkg" ]; do
      [ -z "$pkg" ] && continue
      if ! pkg info "$pkg" >/dev/null 2>&1; then
        missing="$missing $pkg"
      fi
    done < "$REQUIREMENTS_FILE"

    if [ -n "$missing" ]; then
      echo "Installing:$missing"
      pkg install -y $missing
    else
      echo "All required packages are already installed."
    fi
    ;;

  openbsd)
    while IFS= read -r pkg || [ -n "$pkg" ]; do
      [ -z "$pkg" ] && continue
      # Strip any port-revision suffix (e.g. autoconf-2.72p0 -> autoconf-2.72)
      # and check if a package with that stem is already installed.
      stem="${pkg%p[0-9]*}"
      # "name--" asks for the package without flavor (sane-backends comes in
      # several); pkg_info lists it under the plain name
      stem="${stem%--}"
      if ! pkg_info | grep -q "^${stem}[- ]"; then
        missing="$missing $pkg"
      fi
    done < "$REQUIREMENTS_FILE"

    if [ -n "$missing" ]; then
      echo "Installing:$missing"
      # Install packages one by one so a single missing package doesn't abort
      # installation of the rest.
      for pkg in $missing; do
        pkg_add -I "$pkg" || echo "Warning: could not install $pkg, continuing..."
      done
    else
      echo "All required packages are already installed."
    fi
    ;;

  netbsd)
    # pkgsrc binary packages. /usr/pkg is not on root's default PATH, and the
    # package tools live in /usr/sbin (pkg_info) and /usr/pkg/bin (pkgin).
    PATH="$PATH:/usr/sbin:/usr/pkg/bin:/usr/pkg/sbin"
    export PATH

    # X11 is part of NetBSD itself (/usr/X11R7), not of pkgsrc, and packages
    # such as dbus and cairo link against it. A minimal installation (cloud
    # and CI images) lacks it; add the xbase and xcomp release sets then.
    if [ ! -e /usr/X11R7/lib/libX11.so ] || [ ! -e /usr/X11R7/include/X11/Xlib.h ]; then
      sets_url="https://cdn.NetBSD.org/pub/NetBSD/NetBSD-$(uname -r | cut -d_ -f1)/$(uname -m)/binary/sets"
      for set in xbase xcomp; do
        echo "Installing the NetBSD $set set from $sets_url"
        ftp -V -o "/tmp/$set.tar.xz" "$sets_url/$set.tar.xz"
        tar -xpJf "/tmp/$set.tar.xz" -C /
        rm -f "/tmp/$set.tar.xz"
      done
    fi

    while IFS= read -r pkg || [ -n "$pkg" ]; do
      [ -z "$pkg" ] && continue
      if ! pkg_info -qe "$pkg" 2>/dev/null; then
        missing="$missing $pkg"
      fi
    done < "$REQUIREMENTS_FILE"

    if [ -n "$missing" ]; then
      echo "Installing:$missing"
      if command -v pkgin >/dev/null 2>&1; then
        # pkgin reports a failure when any package of the transaction had a
        # problem, including ones that do not matter here; show its log and
        # let the check below decide.
        pkgin -y install $missing ||
          cat /var/db/pkgin/pkg_install-err.log 2>/dev/null || true
      else
        # pkg_add reads PKG_PATH; fall back to the packages built for this
        # release when the user has not set one.
        if [ -z "${PKG_PATH:-}" ]; then
          PKG_PATH="https://cdn.NetBSD.org/pub/pkgsrc/packages/NetBSD/$(uname -p)/$(uname -r | cut -d_ -f1)/All"
          export PKG_PATH
        fi
        for pkg in $missing; do
          pkg_add "$pkg" || echo "Warning: could not install $pkg, continuing..."
        done
      fi
      still_missing=""
      for pkg in $missing; do
        pkg_info -qe "$pkg" 2>/dev/null || still_missing="$still_missing $pkg"
      done
      if [ -n "$still_missing" ]; then
        echo "Could not install:$still_missing"
        exit 1
      fi
    else
      echo "All required packages are already installed."
    fi
    ;;

  nextbsd)
    while IFS= read -r pkg || [ -n "$pkg" ]; do
      [ -z "$pkg" ] && continue
      if ! pkg info "$pkg" >/dev/null 2>&1; then
        missing="$missing $pkg"
      fi
    done < "$REQUIREMENTS_FILE"

    if [ -n "$missing" ]; then
      echo "Installing:$missing"
      pkg install -y $missing
    else
      echo "All required packages are already installed."
    fi
    ;;

  windows)
    # MSYS2: one pacman for both the MSYS-side tools and the mingw-w64 native
    # packages. --needed skips what is already installed, so this is cheap to
    # re-run. Comment lines and blank lines in the requirements file are skipped.
    while IFS= read -r pkg || [ -n "$pkg" ]; do
      pkg="${pkg%%#*}"
      pkg="$(echo "$pkg" | xargs)"
      [ -z "$pkg" ] && continue
      if ! pacman -Qi "$pkg" >/dev/null 2>&1; then
        missing="$missing $pkg"
      fi
    done < "$REQUIREMENTS_FILE"

    # The MSYS2 mirrors regularly stall ("Operation too slow") or serve a
    # truncated file ("invalid or corrupted package"), which fails the whole
    # transaction although nothing is wrong with the package list. A failed
    # transaction installs nothing, so retrying it is safe; the bad download
    # stays in the cache and would be reused, hence the cache of everything
    # not installed and any partial download are dropped before the retry.
    if [ -n "$missing" ]; then
      echo "Installing:$missing"
      attempt=1
      until pacman -S --needed --noconfirm $missing; do
        if [ "$attempt" -ge 3 ]; then
          echo "pacman failed $attempt times; giving up."
          exit 1
        fi
        echo "pacman failed (attempt $attempt of 3); clearing failed downloads and retrying."
        rm -f "$(pacman-conf CacheDir)"/*.part
        pacman -Sc --noconfirm >/dev/null
        sleep $((attempt * 15))
        attempt=$((attempt + 1))
      done
    else
      echo "All required packages are already installed."
    fi
    ;;

  void)
    while IFS= read -r pkg || [ -n "$pkg" ]; do
      [ -z "$pkg" ] && continue
      # A local query is the only reliable installed-check here: "xbps-query -Rs"
      # searches the repositories and exits 0 even for a name that does not exist.
      if ! xbps-query "$pkg" >/dev/null 2>&1; then
        missing="$missing $pkg"
      fi
    done < "$REQUIREMENTS_FILE"

    if [ -n "$missing" ]; then
      echo "Installing:$missing"
      xbps-install -Sy $missing
    else
      echo "All required packages are already installed."
    fi
    ;;

  *)
    echo "Unsupported OS for package checking: $OS_ID"
    exit 1
    ;;
esac
