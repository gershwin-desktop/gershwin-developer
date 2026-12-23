/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 *
 * What happened to the usable screen area while a script ran: every change
 * of _NET_WORKAREA, of the space a panel reserves (_NET_WM_STRUT_PARTIAL)
 * and of the size of a top-level window, each with its time.  A window that
 * is too small in a failing test often got its size from an area that was
 * small for a moment only, which a look at the end no longer shows.
 *
 * Uses XCB, not Xlib: Xlib ends the program when the X server goes away, and
 * the harness still has its report to write then.
 */

#ifndef UITEST_SCREEN_HISTORY_H
#define UITEST_SCREEN_HISTORY_H

#include <stdio.h>

/* Starts watching $DISPLAY on a thread of its own.  Returns 0, or -1 when
 * there is no display; the other functions then do nothing. */
int UITestScreenHistoryStart(void);

/* Forgets the changes seen so far. */
void UITestScreenHistoryMark(void);

/* Writes the changes since the last mark and the state now. */
void UITestScreenHistoryReport(FILE *out, const char *label);

#endif
