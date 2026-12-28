/* List the resources of one X client that the server charges bytes for
 * (pixmaps, mostly), biggest first after `| sort -rn`, with their geometry.
 * usage: DISPLAY=:N ./xpix <client base XID from ./xres>
 * Build: cc -O2 -o xpix xpix.c -lxcb -l:libxcb-res.so.0
 * (declares the few XRes calls itself, so no xcb-res headers are needed).
 * QueryResourceBytes with a type atom may return nothing; ask for
 * type 0 (all) and keep the ones with bytes > 0. */
#include <xcb/xcb.h>
#include <stdio.h>
#include <stdlib.h>
typedef struct { unsigned int sequence; } ck;
typedef struct { uint32_t resource, type; } rspec;
ck xcb_res_query_resource_bytes(xcb_connection_t *, uint32_t, uint32_t, const rspec *);
void *xcb_res_query_resource_bytes_reply(xcb_connection_t *, ck, xcb_generic_error_t **);
int main(int argc, char **argv)
{
  if (argc < 2) { fprintf(stderr, "usage: xpix <client-base-xid>\n"); return 2; }
  xcb_connection_t *c = xcb_connect(NULL, NULL);
  uint32_t client = strtoul(argv[1], NULL, 0);
  rspec s = { 0, 0 };
  unsigned char *r = xcb_res_query_resource_bytes_reply(c, xcb_res_query_resource_bytes(c, client, 1, &s), NULL);
  if (!r) return 1;
  uint32_t n = *(uint32_t *)(r + 8);
  unsigned char *p = r + 32;
  for (uint32_t i = 0; i < n; i++) {
    uint32_t id = *(uint32_t *)p, bytes = *(uint32_t *)(p + 8), ncross = *(uint32_t *)(p + 20);
    if (bytes > 0) {
      xcb_get_geometry_reply_t *g = xcb_get_geometry_reply(c, xcb_get_geometry(c, id), NULL);
      printf("%9u 0x%08x %4dx%-4d d%d\n", bytes, id, g ? g->width : -1, g ? g->height : -1, g ? g->depth : -1);
      free(g);
    }
    p += 24 + ncross * 20;
  }
  return 0;
}
