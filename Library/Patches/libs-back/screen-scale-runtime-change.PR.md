gnustep/libs-back#268 https://github.com/gnustep/libs-back/pull/268 (branch probonopd:fix-scale-factor-cursor, stacked on #253)

**This PR is stacked on gnustep/libs-back#253 and needs it: please merge #253 first** (and with it gnustep/libs-gui#1019, which #253 depends on). Until then the diff here also shows #253's commit; only the last commit, "x11: resize the pointer when GSScaleFactor changes at run time", belongs to this PR.

With #253 the pointer gets the size of the monitor under it, and while the monitors report no factor of their own that size comes from GSScaleFactor. The factors are computed once and kept until the screens change, so when GSScaleFactor is changed while an application runs (`defaults write NSGlobalDomain GSScaleFactor 2`), the application's pointer stays at the old size until it is restarted.

Calculator on Xvfb, GSScaleFactor 1 at launch, pointer over its window, then `defaults write NSGlobalDomain GSScaleFactor 2`; pointer size from XFixesGetCursorImage every 10 seconds:

```
#253 alone                      #253 + this PR
t=0  factor 1: 24x24 left_ptr   t=0  factor 1: 24x24 left_ptr
t=10 factor 2: 24x24            t=10 factor 2: 24x24
t=20 factor 2: 24x24            t=20 factor 2: 24x24
t=30 factor 2: 24x24            t=30 factor 2: 48x48
t=60 factor 2: 24x24            t=60 factor 2: 48x48
```

The backend now observes NSUserDefaultsDidChangeNotification; when GSScaleFactor has a new value it drops the cached factors and sets the current cursor again in the new size. The delay is the time NSUserDefaults takes to pick up a change written by another process.

cc @pkgdemon
