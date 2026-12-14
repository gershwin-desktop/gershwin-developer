# screen-work-area-updates.patch

Why: the work area was read only when the screen list was built, at start.
The window manager changes _NET_WORKAREA whenever a panel or a menu bar
reserves space, often after an application is up, and the menu bar
application reserves its own strip only once it runs, so it never saw the
area below its bar. Each application now watches property changes of the
root window and reads the work area again when _NET_WORKAREA changes; any
other root property is dropped after one comparison.

Upstream: not proposed yet. It belongs with gnustep/libs-back#226 and #217
(the work area as its own value beside the screen frame).
