/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause OR GPL-3.0-or-later
 */

/* Prints map/unmap of every top-level-ish window with ms timestamps. */
#include <X11/Xlib.h>
#include <stdio.h>
#include <sys/time.h>
static double now(void){struct timeval t;gettimeofday(&t,0);return t.tv_sec*1000.0+t.tv_usec/1000.0;}
static int eh(Display*d,XErrorEvent*e){return 0;}
int main(void){
  Display*d=XOpenDisplay(0); if(!d)return 1; XSetErrorHandler(eh);
  Window r=DefaultRootWindow(d); XSelectInput(d,r,SubstructureNotifyMask);
  XEvent e; setvbuf(stdout,0,_IOLBF,0);
  for(;;){XNextEvent(d,&e);
    if(e.type==CreateNotify){XSelectInput(d,e.xcreatewindow.window,StructureNotifyMask|SubstructureNotifyMask);}
    else if(e.type==MapNotify||e.type==UnmapNotify){Window w=e.type==MapNotify?e.xmap.window:e.xunmap.window;
      XWindowAttributes a; int ok=XGetWindowAttributes(d,w,&a);
      printf("%.0f %s 0x%lx %dx%d+%d+%d or=%d\n",now(),e.type==MapNotify?"MAP":"UNMAP",w,ok?a.width:0,ok?a.height:0,ok?a.x:0,ok?a.y:0,ok?a.override_redirect:-1);}
  }}
