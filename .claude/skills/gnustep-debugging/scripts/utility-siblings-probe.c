/*
 * utility-siblings-probe - map 3 top-level windows of ONE fake app (same _NET_WM_PID),
 * given _NET_WM_WINDOW_TYPE_NOTIFICATION.  The WM's MapRequest
 * classification (XCBConnection.m) sets windows of this type undecorated
 * (decorated=NO) and gives them the same windowType ("Dialog") that
 * Tooltip/Splash also get - a member of restackDockWindowsAbove's
 * transientTypes set, exactly like _NET_WM_WINDOW_TYPE_UTILITY.  A real
 * UTILITY window (a note window) needs the client's Motif hints to
 * match the WM's borderless-icon-window heuristic exactly, which a
 * synthetic xcb client could not reliably reproduce; NOTIFICATION
 * exercises the byte-identical loop and ordering code with a type the WM
 * classifies undecorated on its own, without that dependency.
 *
 * Prints each window's id, then sends a raise (stack_mode=Above)
 * ConfigureRequest for the window named by argv[1] (1, 2 or 3) - the same
 * request makeKeyAndOrderFront: causes on a real GNUstep client, since
 * normal top-level windows go through the WM's SubstructureRedirect.
 *
 * Build: cc -O1 -o utility-siblings-probe utility-siblings-probe.c -lxcb
 * Run:   DISPLAY=:N ./utility-siblings-probe 1      # raises the FIRST-created window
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

int main(int argc, char **argv) {
  if (argc != 2) { fprintf(stderr, "usage: utility-siblings-probe WHICH_TO_RAISE(1-3)\n"); return 2; }
  int raiseWhich = atoi(argv[1]);

  xcb_connection_t *c = xcb_connect(NULL, NULL);
  xcb_screen_t *s = xcb_setup_roots_iterator(xcb_get_setup(c)).data;

  xcb_atom_t typeAtom = atom(c, "_NET_WM_WINDOW_TYPE");
  xcb_atom_t notifAtom = atom(c, "_NET_WM_WINDOW_TYPE_NOTIFICATION");
  xcb_atom_t pidAtom = atom(c, "_NET_WM_PID");
  uint32_t fakePid = (uint32_t)getpid();

  const char *names[3] = { "Note1", "Note2", "Note3" };
  int xs[3] = { 100, 300, 500 };
  xcb_window_t win[3];

  for (int i = 0; i < 3; i++) {
    win[i] = xcb_generate_id(c);
    uint32_t v[] = { 0x3060a0 };
    xcb_create_window(c, XCB_COPY_FROM_PARENT, win[i], s->root, xs[i], 100,
                       150, 100, 0, XCB_WINDOW_CLASS_INPUT_OUTPUT,
                       s->root_visual, XCB_CW_BACK_PIXEL, v);
    xcb_change_property(c, XCB_PROP_MODE_REPLACE, win[i], typeAtom, XCB_ATOM_ATOM, 32, 1, &notifAtom);
    xcb_change_property(c, XCB_PROP_MODE_REPLACE, win[i], pidAtom, XCB_ATOM_CARDINAL, 32, 1, &fakePid);
    xcb_change_property(c, XCB_PROP_MODE_REPLACE, win[i], XCB_ATOM_WM_NAME, XCB_ATOM_STRING,
                         8, strlen(names[i]), names[i]);
    xcb_map_window(c, win[i]);
  }
  xcb_flush(c);
  for (int i = 0; i < 3; i++) printf("%s 0x%x\n", names[i], win[i]);
  fflush(stdout);

  sleep(1);  /* let the WM adopt/map all three first */

  /* restackDockWindowsAbove only acts on windows of the FOCUSED
   * application (xcb_get_input_focus -> its _NET_WM_PID); a synthetic
   * client that never takes focus leaves fpid==0 and every loop this
   * fix touches is skipped entirely, so the raise below would only be
   * the server's own unmediated ConfigureWindow, not this fix's code
   * path at all.  Focus one of our own windows first, like a real
   * client's makeKeyAndOrderFront: would. */
  xcb_set_input_focus(c, XCB_INPUT_FOCUS_POINTER_ROOT, win[0], XCB_CURRENT_TIME);
  xcb_flush(c);
  sleep(1);

  xcb_window_t target = win[raiseWhich - 1];
  uint32_t mode = XCB_STACK_MODE_ABOVE;
  xcb_configure_window(c, target, XCB_CONFIG_WINDOW_STACK_MODE, &mode);
  xcb_flush(c);
  fprintf(stderr, "raised %s (0x%x)\n", names[raiseWhich - 1], target);

  sleep(15);  /* keep the connection open so the windows stay mapped */
  xcb_disconnect(c);
  return 0;
}
