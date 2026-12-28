/*
 * typedwin - map one top-level window of a given _NET_WM_WINDOW_TYPE, print
 * its id, keep the connection open for SECONDS, then exit.
 *
 * Why: splash/notification/menu-type windows are unframed, so the client id
 * IS the top-level id the compositor keys its per-window state by, and the
 * first window a new client creates reuses a just-gone client's id base.
 * Two runs in a row therefore land on the same id (0x600000 on a fresh Xvfb).
 *
 * Build: cc -O1 -o typedwin typedwin.c -lxcb
 * Run:   DISPLAY=:<slot> ./typedwin SPLASH 100 100 200 150 4
 *        (TYPE is the atom suffix: SPLASH, NOTIFICATION, DOCK, MENU, ...)
 */
#include <xcb/xcb.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
static xcb_atom_t atom(xcb_connection_t *c, const char *n) {
  xcb_intern_atom_reply_t *r = xcb_intern_atom_reply(c, xcb_intern_atom(c, 0, strlen(n), n), NULL);
  xcb_atom_t a = r->atom; free(r); return a; }
int main(int argc, char **argv) {
  if (argc != 7) { fprintf(stderr, "usage: typedwin TYPE X Y W H SECONDS\n"); return 2; }
  xcb_connection_t *c = xcb_connect(NULL, NULL);
  xcb_screen_t *s = xcb_setup_roots_iterator(xcb_get_setup(c)).data;
  xcb_window_t w = xcb_generate_id(c);
  uint32_t v[] = { 0x3060a0 };
  xcb_create_window(c, XCB_COPY_FROM_PARENT, w, s->root, atoi(argv[2]), atoi(argv[3]),
                    atoi(argv[4]), atoi(argv[5]), 0, XCB_WINDOW_CLASS_INPUT_OUTPUT,
                    s->root_visual, XCB_CW_BACK_PIXEL, v);
  char tn[128]; snprintf(tn, sizeof tn, "_NET_WM_WINDOW_TYPE_%s", argv[1]);
  xcb_atom_t t = atom(c, tn);
  xcb_change_property(c, XCB_PROP_MODE_REPLACE, w, atom(c, "_NET_WM_WINDOW_TYPE"), XCB_ATOM_ATOM, 32, 1, &t);
  xcb_change_property(c, XCB_PROP_MODE_REPLACE, w, XCB_ATOM_WM_NAME, XCB_ATOM_STRING, 8, strlen(argv[1]), argv[1]);
  xcb_map_window(c, w); xcb_flush(c);
  printf("0x%x\n", w); fflush(stdout);
  sleep(atoi(argv[6]));
  xcb_disconnect(c); return 0; }
