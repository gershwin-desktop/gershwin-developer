/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 *
 * The applications a failed UI test leaves behind.  A test that times out
 * does not reach its own "quit", and an application still open with its
 * windows covers the next test's drag source or answers its title lookups,
 * so one failure would fail the tests after it as well.
 */

#import <Foundation/Foundation.h>

/* Pids of the live applications that serve DriveUI (a driveui.<pid>.sock in
 * socketDir, owned by a process that still exists). */
NSSet *UITestDriveUIPids(NSString *socketDir);

/* The display number of a local DISPLAY value (":99", ":99.0", "unix:99",
 * "localhost:99" -> @"99"), nil for a remote or malformed one. */
NSString *UITestDisplayNumber(NSString *display);

/* The DISPLAY a process of the calling user runs on, nil when it cannot be
 * read (another user's process, no DISPLAY, an unsupported system). */
NSString *UITestProcessDisplay(pid_t pid);

/* Why stray cleanup must not run on display, or nil when it may.  It may
 * only on a display served by a virtual X server (Xvfb, Xephyr), which no
 * login manager starts: never on :0 or on a display whose server is a real
 * one (Xorg, Xvnc, ...), where the user's own applications live.
 * serverListing is the output of "ps -ax -o command=", nil to run ps. */
NSString *UITestStrayCleanupRefusal(NSString *display, NSString *serverListing);

/* Terminate every application of the calling user that runs on display,
 * serves DriveUI now and did not before, except those whose process name is
 * in keepNames (the desktop components the session itself starts).  Nothing
 * at all when UITestStrayCleanupRefusal() refuses display: an application on
 * another display, or on the user's desktop, is never the test's.  SIGTERM
 * first so an app can save, SIGKILL after grace seconds for one that is
 * wedged.  Every termination is logged.  Returns the pids that were
 * terminated.  inspect (may be nil) is called for each one first, while it
 * is still alive, to record why it was left open. */
NSArray *UITestTerminateStrayApps(NSSet *before, NSString *socketDir,
                                  NSString *display, NSSet *keepNames,
                                  NSTimeInterval grace,
                                  void (^inspect)(pid_t pid, NSString *name));
