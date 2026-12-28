/* Per-client X server usage: pixmap bytes and resource counts (X-Resource).
 * usage: DISPLAY=:N ./xres | sort -rn   (columns: MB, client base XID, pid, comm, counts)
 * Build: cc -O2 -o xres xres.c -lxcb -l:libxcb-res.so.0 */
#include <xcb/xcb.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
typedef struct { unsigned int sequence; } ck;
typedef struct { uint32_t base, mask; } rclient;
typedef struct { uint32_t client, mask; } spec;
extern xcb_extension_t xcb_res_id;
ck xcb_res_query_clients(xcb_connection_t *);
void *xcb_res_query_clients_reply(xcb_connection_t *, ck, xcb_generic_error_t **);
ck xcb_res_query_client_pixmap_bytes(xcb_connection_t *, uint32_t);
void *xcb_res_query_client_pixmap_bytes_reply(xcb_connection_t *, ck, xcb_generic_error_t **);
ck xcb_res_query_client_resources(xcb_connection_t *, uint32_t);
void *xcb_res_query_client_resources_reply(xcb_connection_t *, ck, xcb_generic_error_t **);
ck xcb_res_query_client_ids(xcb_connection_t *, uint32_t, const spec *);
void *xcb_res_query_client_ids_reply(xcb_connection_t *, ck, xcb_generic_error_t **);
int main(void)
{
  xcb_connection_t *c = xcb_connect(NULL, NULL);
  if (xcb_connection_has_error(c)) return 1;
  unsigned char *r = xcb_res_query_clients_reply(c, xcb_res_query_clients(c), NULL);
  if (!r) return 2;
  uint32_t n = *(uint32_t *)(r + 8);
  rclient *cl = (rclient *)(r + 32);
  for (uint32_t i = 0; i < n; i++) {
    uint32_t xid = cl[i].base;
    unsigned char *pb = xcb_res_query_client_pixmap_bytes_reply(c, xcb_res_query_client_pixmap_bytes(c, xid), NULL);
    unsigned long long bytes = pb ? (*(uint32_t *)(pb + 8) + ((unsigned long long)*(uint32_t *)(pb + 12) << 32)) : 0;
    spec s = { xid, 2 };
    unsigned char *ir = xcb_res_query_client_ids_reply(c, xcb_res_query_client_ids(c, 1, &s), NULL);
    int pid = -1;
    if (ir && *(uint32_t *)(ir + 8) > 0) pid = (int)*(uint32_t *)(ir + 32 + 12);
    char comm[64] = "?";
    if (pid > 0) { char p[64]; snprintf(p, sizeof p, "/proc/%d/comm", pid); FILE *f = fopen(p, "r"); if (f) { if (fgets(comm, sizeof comm, f)) comm[strcspn(comm, "\n")] = 0; fclose(f);} }
    unsigned char *rr = xcb_res_query_client_resources_reply(c, xcb_res_query_client_resources(c, xid), NULL);
    char types[512] = "";
    if (rr) {
      uint32_t nt = *(uint32_t *)(rr + 8);
      uint32_t *t = (uint32_t *)(rr + 32);
      for (uint32_t k = 0; k < nt; k++) {
        xcb_get_atom_name_reply_t *an = xcb_get_atom_name_reply(c, xcb_get_atom_name(c, t[2*k]), NULL);
        if (an) { char nm[64]; int l = xcb_get_atom_name_name_length(an); if (l > 63) l = 63; memcpy(nm, xcb_get_atom_name_name(an), l); nm[l] = 0;
          if (t[2*k+1] >= 5 || !strcmp(nm, "PIXMAP") || !strcmp(nm, "PICTURE")) { char b[80]; snprintf(b, sizeof b, " %s=%u", nm, t[2*k+1]); strncat(types, b, sizeof types - strlen(types) - 1);} free(an); }
      }
    }
    printf("%8.1f MB 0x%08x pid %-7d %-16s%s\n", bytes / 1048576.0, xid, pid, comm, types);
    free(pb); free(ir); free(rr);
  }
  return 0;
}
