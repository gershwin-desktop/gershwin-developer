.NOTPARALLEL:

# The repositories and core libraries with a build target of their own, named
# after them (see "Granular build targets" below). Defined before .PHONY,
# which make expands as it reads it.
REPOSITORY_TARGETS = gershwin-filer gershwin-eau-theme gershwin-terminal gershwin-textedit \
	gershwin-windowmanager gershwin-components

LIBRARY_TARGETS = swift-corelibs-libdispatch libobjc2 tools-make libs-base \
	libs-corebase libs-gui libs-back libs-av

# None of these targets produce a file of their own name, so they must never be
# considered up to date: "make install" rebuilds and reinstalls every time.
.PHONY: check_root install bootstrap selfupdate checkout system corelibs filer \
	systempreferences eau-theme terminal textedit windowmanager components \
	tooling test uninstall $(REPOSITORY_TARGETS) $(LIBRARY_TARGETS)

# On Windows (MSYS2) there is no root: /System lives inside the MSYS2 root and
# the build runs as the logged-in user, so the check is skipped there.
check_root:
	@case "`uname -s`" in \
	  MINGW*|MSYS*) ;; \
	  *) if [ `id -u` -ne 0 ]; then \
	       echo "This Makefile must be run as root or with sudo."; \
	       exit 1; \
	     fi ;; \
	esac

install: system

# Every build starts from a refreshed tree: bootstrap.sh installs the host
# packages the build needs and checkout.sh clones/updates Library/Sources.
# Both are re-run on every "make install" so an existing tree is brought up to
# date rather than built as it was left, and the install itself always runs —
# reinstalling over an existing /System is how a rebuild is deployed.
bootstrap: check_root
	@sh ./Library/Scripts/bootstrap.sh

# This checkout is refreshed before checkout.sh runs, so a build never uses a
# stale checkout.sh, patch set or install script. Non-fatal, and skipped with
# SELF_UPDATE=0 -- see the script.
selfupdate: check_root
	@sh ./Library/Scripts/self-update.sh

checkout: check_root selfupdate
	@sh ./Library/Scripts/checkout.sh

system: check_root bootstrap selfupdate checkout
	@echo "Installing GNUstep System Domain..."
	@FROM_MAKEFILE=1 sh ./Library/Scripts/install-system-domain.sh all

# Granular build targets. Each builds and installs one repository from
# Library/Sources and is named after it, assuming the core libraries are
# already installed (run "make corelibs" first). Useful for per-repo CI. One
# rule serves the whole list ($@ is the repository), so adding a repository
# means adding its name to REPOSITORY_TARGETS at the top and its case in
# install-system-domain.sh.
corelibs: check_root
	@FROM_MAKEFILE=1 sh ./Library/Scripts/install-system-domain.sh corelibs

$(REPOSITORY_TARGETS): check_root
	@FROM_MAKEFILE=1 sh ./Library/Scripts/install-system-domain.sh $@

# One core library at a time, for working on it once "make corelibs" has
# installed the rest: built and installed like Software Update does it.
$(LIBRARY_TARGETS): check_root
	@FROM_MAKEFILE=1 sh ./Library/Scripts/install-system-domain.sh build-repo $@
	@FROM_MAKEFILE=1 sh ./Library/Scripts/install-system-domain.sh install-repo $@

# The names the repository targets had before; the CI of every repository
# calls them, so they stay.
filer: gershwin-filer
# System Preferences is a part of gershwin-components that is needed before
# the rest of it, whose panes link its framework.
systempreferences: check_root
	@FROM_MAKEFILE=1 sh ./Library/Scripts/install-system-domain.sh systempreferences
eau-theme: gershwin-eau-theme
terminal: gershwin-terminal
textedit: gershwin-textedit
windowmanager: gershwin-windowmanager
components: gershwin-components

# DriveUI tooling (bundle, drive_ui, run_uitest, uitest_tests harness).
tooling: check_root
	@FROM_MAKEFILE=1 sh ./Library/Scripts/install-system-domain.sh tooling

# Build the DriveUI tooling and run the UI test suite against a built desktop
# (Menu/Filer/WindowManager must be installed; run "make all" first).
test: check_root
	@FROM_MAKEFILE=1 sh ./Library/Scripts/install-system-domain.sh test

uninstall: check_root
	@if [ -d "/usr/lib/system" ]; then \
	  echo "NextBSD system detected. Performing selective uninstall..."; \
	  if [ -d "/System/Applications" ]; then \
	    rm -rf /System/Applications; \
	    echo "Removed /System/Applications"; \
	  fi; \
	  for dir in /System/Library/*/; do \
	    name=$$(basename "$$dir"); \
	    case "$$name" in \
	      Caches|Extensions|LaunchDaemons) \
	        echo "Keeping /System/Library/$$name";; \
	      *) \
	        rm -rf "$$dir"; \
	        echo "Removed /System/Library/$$name";; \
	    esac; \
	  done; \
	  echo "Selective uninstall complete."; \
	elif [ -d "/System/Library" ]; then \
	  rm -rf /System >/dev/null 2>&1 || true; \
	  echo "Removed GNUstep System Domain /System"; \
	  echo "Uninstallation complete: /System"; \
	else \
	  echo "GNUstep appears to be already uninstalled. Nothing was removed."; \
	fi

