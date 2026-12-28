/* xres - per-client pixmap bytes (X-Resource through libxcb-res; declared by hand, so no -dev package is needed) */
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <xcb/xcb.h>
typedef struct { unsigned int sequence; } ck_t;
typedef struct { uint32_t resource_base, resource_mask; } client_t;
typedef struct { uint8_t response_type, pad0; uint16_t sequence; uint32_t length, num_clients; uint8_t pad1[20]; } clients_reply_t;
typedef struct { uint8_t response_type, pad0; uint16_t sequence; uint32_t length, bytes, bytes_overflow; } pix_reply_t;
ck_t xcb_res_query_clients(xcb_connection_t *);
clients_reply_t *xcb_res_query_clients_reply(xcb_connection_t *, ck_t, xcb_generic_error_t **);
client_t *xcb_res_query_clients_clients(const clients_reply_t *);
ck_t xcb_res_query_client_pixmap_bytes(xcb_connection_t *, uint32_t);
pix_reply_t *xcb_res_query_client_pixmap_bytes_reply(xcb_connection_t *, ck_t, xcb_generic_error_t **);
int main(void) {
  xcb_connection_t *c = xcb_connect(NULL, NULL);
  if (xcb_connection_has_error(c)) return 1;
  clients_reply_t *r = xcb_res_query_clients_reply(c, xcb_res_query_clients(c), NULL);
  if (!r) return 2;
  client_t *cl = xcb_res_query_clients_clients(r);
  for (uint32_t i = 0; i < r->num_clients; i++) {
    pix_reply_t *p = xcb_res_query_client_pixmap_bytes_reply(c, xcb_res_query_client_pixmap_bytes(c, cl[i].resource_base), NULL);
    if (p && p->bytes > 4*1024*1024) printf("%8u KB base=0x%x\n", p->bytes / 1024, cl[i].resource_base);
    free(p);
  }
  return 0;
}
