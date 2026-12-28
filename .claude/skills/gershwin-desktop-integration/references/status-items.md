# StatusItems rewrite (branch `rewrite` only)

On `dev`, menu extras are `.gsmenuextra` bundles (menu-extras.md). An unmerged rewrite on the `rewrite` branch of gershwin-components replaces them with `NSStatusItem` bundles in `/System/Library/StatusItems` plus a libStatusBar.

Detect it: a `rewrite/` directory, and `STATUS_ITEMS` in `Menu/GNUmakefile.in`. If present, read `rewrite/Menu/STATUS-ITEMS.md` there before changing anything, and do not apply the `.gsmenuextra` install or protocol rules; the "never block", "empty results" and timer-mode rules still apply.
