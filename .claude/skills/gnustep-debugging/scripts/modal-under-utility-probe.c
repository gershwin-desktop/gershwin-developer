/*
 * modal-under-utility-probe - reproduces the modal-buried-under-panel bug: one plain "utility
 * panel" window and one "modal password dialog" window of the SAME app
 * (same _NET_WM_PID), both _NET_WM_WINDOW_TYPE_NOTIFICATION (see
 * utility-siblings-probe.c for why NOTIFICATION stands in for UTILITY/DIALOG here -
 * the WM classifies it undecorated on its own, and restackDockWindowsAbove
 * treats every member of its transientTypes set identically).  The
 * dialog also carries _NET_WM_STATE with _NET_WM_STATE_MODAL.
 *
 * Sequence: map the modal dialog, then the panel (so initial stacking has
 * the panel on top, mirroring the reported bug); wait; then the PANEL
 * asks to be raised (stack_mode=Above) - which must NOT bury the modal
 * dialog underneath it.
 *
 * Build: cc -O1 -o modal-under-utility-probe modal-under-utility-probe.c -lxcb
 * Run:   DISPLAY=:N ./modal-under-utility-probe
 */
#include <xcb/xcb.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

static xcb_atom_t atom(xcb_connection_t *c, const char *n) {
  xcb_intern_atom_reply_t *r = xcb_intern_atom_reply(c, xcb_intern_atom(c, 0, strlen(n), n), NULL);
  xcb_atom_t a = r->atom; free(r); return a;
}

int main(void) {
  xcb_connection_t *c = xcb_connect(NULL, NULL);
  xcb_screen_t *s = xcb_setup_roots_iterator(xcb_get_setup(c)).data;

  xcb_atom_t typeAtom = atom(c, "_NET_WM_WINDOW_TYPE");
  xcb_atom_t notifAtom = atom(c, "_NET_WM_WINDOW_TYPE_NOTIFICATION");
  xcb_atom_t pidAtom = atom(c, "_NET_WM_PID");
  xcb_atom_t stateAtom = atom(c, "_NET_WM_STATE");
  xcb_atom_t modalAtom = atom(c, "_NET_WM_STATE_MODAL");
  uint32_t fakePid = (uint32_t)getpid();

  xcb_window_t dialog = xcb_generate_id(c);
  xcb_window_t panel = xcb_generate_id(c);
  uint32_t v[] = { 0x3060a0 };

  xcb_create_window(c, XCB_COPY_FROM_PARENT, dialog, s->root, 100, 100, 150, 100,
                     0, XCB_WINDOW_CLASS_INPUT_OUTPUT, s->root_visual, XCB_CW_BACK_PIXEL, v);
  xcb_change_property(c, XCB_PROP_MODE_REPLACE, dialog, typeAtom, XCB_ATOM_ATOM, 32, 1, &notifAtom);
  xcb_change_property(c, XCB_PROP_MODE_REPLACE, dialog, pidAtom, XCB_ATOM_CARDINAL, 32, 1, &fakePid);
  xcb_change_property(c, XCB_PROP_MODE_REPLACE, dialog, stateAtom, XCB_ATOM_ATOM, 32, 1, &modalAtom);
  xcb_change_property(c, XCB_PROP_MODE_REPLACE, dialog, XCB_ATOM_WM_NAME, XCB_ATOM_STRING, 8, 6, "Dialog");
  xcb_map_window(c, dialog);
  xcb_flush(c);

  xcb_create_window(c, XCB_COPY_FROM_PARENT, panel, s->root, 300, 100, 150, 100,
                     0, XCB_WINDOW_CLASS_INPUT_OUTPUT, s->root_visual, XCB_CW_BACK_PIXEL, v);
  xcb_change_property(c, XCB_PROP_MODE_REPLACE, panel, typeAtom, XCB_ATOM_ATOM, 32, 1, &notifAtom);
  xcb_change_property(c, XCB_PROP_MODE_REPLACE, panel, pidAtom, XCB_ATOM_CARDINAL, 32, 1, &fakePid);
  xcb_change_property(c, XCB_PROP_MODE_REPLACE, panel, XCB_ATOM_WM_NAME, XCB_ATOM_STRING, 8, 5, "Panel");
  xcb_map_window(c, panel);
  xcb_flush(c);

  printf("Dialog 0x%x\n", dialog);
  printf("Panel 0x%x\n", panel);
  fflush(stdout);

  sleep(1);  /* let the WM adopt/map both first */

  /* restackDockWindowsAbove only acts on the FOCUSED application's
   * windows (see utility-siblings-probe.c) - focus the panel itself, the same as a
   * real click on it right before it calls makeKeyAndOrderFront:. */
  xcb_set_input_focus(c, XCB_INPUT_FOCUS_POINTER_ROOT, panel, XCB_CURRENT_TIME);
  xcb_flush(c);
  sleep(1);

  uint32_t mode = XCB_STACK_MODE_ABOVE;
  xcb_configure_window(c, panel, XCB_CONFIG_WINDOW_STACK_MODE, &mode);
  xcb_flush(c);
  fprintf(stderr, "raised Panel (0x%x)\n", panel);

  sleep(15);
  xcb_disconnect(c);
  return 0;
}
