/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */
/* cursorprobe [x y] - warp the pointer (own test display only), then print
 * the cursor image the server really shows (XFixes), the bounding box of its
 * opaque pixels and the deepest window under the pointer. */
#include <X11/Xlib.h>
#include <X11/Xatom.h>
#include <X11/Xutil.h>
#include <X11/extensions/Xfixes.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

int main(int argc, char **argv)
{
  Display *d = XOpenDisplay(NULL);
  if (!d) { fprintf(stderr, "no display\n"); return 1; }
  const char *dn = DisplayString(d);
  /* :0 is the user's live desktop: reading is fine, warping is not */
  if (argc >= 3 && (strcmp(dn, ":0") == 0 || strncmp(dn, ":0.", 3) == 0))
    { fprintf(stderr, "refusing to warp on :0\n"); return 1; }
  Window root = DefaultRootWindow(d);
  if (argc >= 3)
    {
      XWarpPointer(d, None, root, 0, 0, 0, 0, atoi(argv[1]), atoi(argv[2]));
      XSync(d, False);
      usleep(300000);
    }
  XFixesCursorImage *ci = XFixesGetCursorImage(d);
  if (!ci) { fprintf(stderr, "no cursor image\n"); return 1; }
  int minx = ci->width, miny = ci->height, maxx = -1, maxy = -1;
  for (int y = 0; y < ci->height; y++)
    for (int x = 0; x < ci->width; x++)
      if ((ci->pixels[y * ci->width + x] >> 24) & 0xff)
        {
          if (x < minx) minx = x;
          if (y < miny) miny = y;
          if (x > maxx) maxx = x;
          if (y > maxy) maxy = y;
        }
  Window r, c, w = root, last = root;
  int rx, ry, wx, wy; unsigned int m;
  while (XQueryPointer(d, w, &r, &c, &rx, &ry, &wx, &wy, &m) && c != None)
    { last = c; w = c; }
  char *name = NULL;
  XFetchName(d, last, &name);
  XClassHint ch = {0};
  XGetClassHint(d, last, &ch);
  printf("at %d,%d cursor %dx%d hot %d,%d opaque %dx%d name '%s' serial %lu "
         "win 0x%lx '%s' class '%s'\n",
         rx, ry, ci->width, ci->height, ci->xhot, ci->yhot,
         maxx - minx + 1, maxy - miny + 1, ci->name ? ci->name : "",
         ci->cursor_serial, last, name ? name : "",
         ch.res_class ? ch.res_class : "");
  if (argc == 4)
    {
      /* the cursor image as a PAM file (RGBA), for side-by-side pictures */
      FILE *f = fopen(argv[3], "wb");
      if (f)
        {
          fprintf(f, "P7\nWIDTH %d\nHEIGHT %d\nDEPTH 4\nMAXVAL 255\nTUPLTYPE RGB_ALPHA\nENDHDR\n",
                  ci->width, ci->height);
          for (int i = 0; i < ci->width * ci->height; i++)
            {
              unsigned long p = ci->pixels[i];
              unsigned char px[4] = { (p >> 16) & 0xff, (p >> 8) & 0xff, p & 0xff, (p >> 24) & 0xff };
              fwrite(px, 1, 4, f);
            }
          fclose(f);
        }
    }
  return 0;
}
