/*
 * Log root-level X activity with ms timestamps: client messages to root,
 * _NET_ACTIVE_WINDOW changes, maps, reparents, configures (moves, resizes,
 * restacks) of root children, destroys, and the input focus
 * (polled every few ms).  Usage: xmon SECONDS > mon.txt
 * Build: cc -o xmon xmon.c -lxcb
 */
#include <xcb/xcb.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <poll.h>
#include <sys/time.h>

static struct timeval t0;

static long ms(void)
{
    struct timeval t;
    gettimeofday(&t, NULL);
    return (t.tv_sec - t0.tv_sec) * 1000 + (t.tv_usec - t0.tv_usec) / 1000;
}

static const char *aname(xcb_connection_t *c, xcb_atom_t a)
{
    static char b[128];
    xcb_get_atom_name_reply_t *r = xcb_get_atom_name_reply(c, xcb_get_atom_name(c, a), NULL);
    if (!r) {
        snprintf(b, sizeof b, "%u", a);
        return b;
    }
    snprintf(b, sizeof b, "%.*s", xcb_get_atom_name_name_length(r), xcb_get_atom_name_name(r));
    free(r);
    return b;
}

static xcb_atom_t atom(xcb_connection_t *c, const char *n)
{
    xcb_intern_atom_reply_t *r = xcb_intern_atom_reply(c, xcb_intern_atom(c, 0, strlen(n), n), NULL);
    xcb_atom_t a = r ? r->atom : XCB_NONE;
    free(r);
    return a;
}

int main(int argc, char **argv)
{
    int secs = argc > 1 ? atoi(argv[1]) : 20;
    xcb_connection_t *c = xcb_connect(NULL, NULL);
    xcb_screen_t *s = xcb_setup_roots_iterator(xcb_get_setup(c)).data;
    /* SubstructureNotify on root also delivers the ClientMessages that
     * clients send to root for the window manager. */
    uint32_t m = XCB_EVENT_MASK_SUBSTRUCTURE_NOTIFY | XCB_EVENT_MASK_PROPERTY_CHANGE;
    xcb_change_window_attributes(c, s->root, XCB_CW_EVENT_MASK, &m);
    xcb_flush(c);
    xcb_atom_t act = atom(c, "_NET_ACTIVE_WINDOW");

    gettimeofday(&t0, NULL);
    xcb_window_t lastFocus = XCB_NONE;
    struct pollfd p = { xcb_get_file_descriptor(c), POLLIN, 0 };
    while (ms() < secs * 1000) {
        xcb_get_input_focus_reply_t *f = xcb_get_input_focus_reply(c, xcb_get_input_focus(c), NULL);
        if (f) {
            if (f->focus != lastFocus) {
                printf("%6ld focus %x\n", ms(), f->focus);
                lastFocus = f->focus;
            }
            free(f);
        }
        xcb_generic_event_t *e;
        while ((e = xcb_poll_for_event(c))) {
            int t = e->response_type & 0x7f;
            if (t == XCB_CLIENT_MESSAGE) {
                xcb_client_message_event_t *cm = (void *)e;
                printf("%6ld cmsg %s win %x d0 %u d1 %u d2 %x\n", ms(), aname(c, cm->type),
                       cm->window, cm->data.data32[0], cm->data.data32[1], cm->data.data32[2]);
            } else if (t == XCB_PROPERTY_NOTIFY) {
                xcb_property_notify_event_t *pn = (void *)e;
                if (pn->atom == act) {
                    xcb_get_property_reply_t *r = xcb_get_property_reply(c,
                        xcb_get_property(c, 0, s->root, act, XCB_ATOM_WINDOW, 0, 1), NULL);
                    printf("%6ld active %x\n", ms(),
                           r && xcb_get_property_value_length(r) ? *(uint32_t *)xcb_get_property_value(r) : 0);
                    free(r);
                }
            } else if (t == XCB_MAP_NOTIFY) {
                printf("%6ld map %x\n", ms(), ((xcb_map_notify_event_t *)e)->window);
            } else if (t == XCB_REPARENT_NOTIFY) {
                xcb_reparent_notify_event_t *rn = (void *)e;
                printf("%6ld reparent %x -> %x\n", ms(), rn->window, rn->parent);
            } else if (t == XCB_CONFIGURE_NOTIFY) {
                xcb_configure_notify_event_t *cn = (void *)e;
                printf("%6ld configure %x %dx%d+%d+%d above %x\n", ms(), cn->window,
                       cn->width, cn->height, cn->x, cn->y, cn->above_sibling);
            } else if (t == XCB_DESTROY_NOTIFY) {
                printf("%6ld destroy %x\n", ms(), ((xcb_destroy_notify_event_t *)e)->window);
            }
            free(e);
        }
        fflush(stdout);
        poll(&p, 1, 3);
    }
    xcb_disconnect(c);
    return 0;
}
