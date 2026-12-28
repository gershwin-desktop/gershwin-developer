/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */
/* setdpi OUTPUT DPI - writes the RandR output property "DPI" (XLibre's
   per-output DPI, 96 = 1x), creating it on servers that do not have it.
   DPI "-" deletes it again. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <X11/Xlib.h>
#include <X11/Xatom.h>
#include <X11/extensions/Xrandr.h>

int main(int argc, char **argv)
{
  Display *dpy;
  Window root;
  XRRScreenResources *res;
  Atom dpi;
  long value;
  int i, done = 0;

  if (argc != 3)
    {
      fprintf(stderr, "usage: setdpi OUTPUT DPI\n");
      return 2;
    }
  dpy = XOpenDisplay(NULL);
  if (dpy == NULL)
    return 1;
  root = DefaultRootWindow(dpy);
  res = XRRGetScreenResources(dpy, root);
  dpi = XInternAtom(dpy, "DPI", False);
  value = atol(argv[2]);
  for (i = 0; i < res->noutput; i++)
    {
      XRROutputInfo *info = XRRGetOutputInfo(dpy, res, res->outputs[i]);
      if (strcmp(info->name, argv[1]) == 0)
        {
          if (strcmp(argv[2], "-") == 0)
            XRRDeleteOutputProperty(dpy, res->outputs[i], dpi);
          else
            XRRChangeOutputProperty(dpy, res->outputs[i], dpi, XA_INTEGER, 32,
                                    PropModeReplace, (unsigned char *)&value, 1);
          done = 1;
        }
      XRRFreeOutputInfo(info);
    }
  XRRFreeScreenResources(res);
  XSync(dpy, False);
  XCloseDisplay(dpy);
  if (!done)
    {
      fprintf(stderr, "no output %s\n", argv[1]);
      return 1;
    }
  return 0;
}
