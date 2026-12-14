# menu-transient.patch

Why: a context menu opened with a right-click closed again on the release
of that same click unless the interface style was `NSWindows95InterfaceStyle`.
The patch makes every transient menu ignore that first release, so a
context menu stays open and is dismissed or chosen with a second click.

Kept local: upstream ties this to one interface style on purpose, and the
patch changes menu behavior for every style, which is a choice of this
desktop's look and feel. It touches the same condition in `NSMenuView.m`
as our open gnustep/libs-gui#1061 (choose a context submenu item with one
click); reconcile the two when #1061 is merged.
