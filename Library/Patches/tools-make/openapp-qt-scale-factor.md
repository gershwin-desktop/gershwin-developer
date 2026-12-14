# openapp-qt-scale-factor.patch

Why: Qt applications started with openapp come up at 1:1 on a desktop scaled with GSScaleFactor, because Qt scales itself only from QT_SCALE_FACTOR. The patch exports QT_SCALE_FACTOR from GSScaleFactor (environment, else the NSGlobalDomain default read in the C locale), only if it is a plain positive number.

Kept local: openapp is the generic launcher for GNUstep applications; a toolkit-specific environment variable for a foreign toolkit does not belong in it, and a tools-make maintainer would ask why openapp reads user defaults and knows Qt. It also requires the `defaults` tool and parses its locale-dependent output with awk, and GSScaleFactor is a libs-back/libs-gui setting, not a tools-make concept (no related PR or issue exists upstream). The right place is the session or the launcher that starts foreign-toolkit programs (set QT_SCALE_FACTOR there), so the patch stays a local convenience.
