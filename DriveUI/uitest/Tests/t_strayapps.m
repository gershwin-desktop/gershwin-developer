/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 *
 * t_strayapps - ObjectTesting coverage for the cleanup of the applications
 * a failed UI test leaves behind (UITestStrayApps.m).
 */

#import <Foundation/Foundation.h>
#import "Testing.h"
#import "UITestStrayApps.h"
/* Compiled in rather than listed in the GNUmakefile, like t_treeformat. */
#include "UITestStrayApps.m"

/* Started through a shell that exits at once, so the sleeper is reparented
 * like an app launched by run_uitest and leaves no zombie behind.  display
 * is the DISPLAY it gets, as an app started on that display would. */
static pid_t
startSleeper(NSString *dir, NSString *tool, NSString *display)
{
  NSString *link = [dir stringByAppendingPathComponent: tool];
  [[NSFileManager defaultManager] createSymbolicLinkAtPath: link
    withDestinationPath: @"/bin/sleep" error: NULL];
  NSString *cmd = [NSString stringWithFormat:
    @"sh -c 'DISPLAY=%@ %@ 60 </dev/null >/dev/null 2>&1 & echo $!'",
    display, link];
  FILE *fp = popen([cmd UTF8String], "r");
  char line[32] = "0";
  if (fp != NULL)
    {
      if (fgets(line, sizeof(line), fp) == NULL)
        {
          line[0] = '0';
        }
      pclose(fp);
    }
  pid_t pid = (pid_t)atoi(line);
  [NSThread sleepForTimeInterval: 0.2];
  [[NSFileManager defaultManager] createFileAtPath: [dir
    stringByAppendingPathComponent: [NSString stringWithFormat:
    @"driveui.%d.sock", (int)pid]] contents: nil attributes: nil];
  return pid;
}

/* A process that ps lists as "Xvfb ... :N", the virtual server the stray
 * cleanup requires on the test display.  "; :" keeps sh from exec-ing sleep,
 * which would replace the Xvfb command line. */
static pid_t
startFakeXvfb(NSString *dir, NSString *display)
{
  NSString *link = [dir stringByAppendingPathComponent: @"Xvfb"];
  [[NSFileManager defaultManager] createSymbolicLinkAtPath: link
    withDestinationPath: @"/bin/sh" error: NULL];
  NSString *cmd = [NSString stringWithFormat:
    @"sh -c '%@ -c \"sleep 60; :\" Xvfb %@ </dev/null >/dev/null 2>&1 & echo $!'",
    link, display];
  FILE *fp = popen([cmd UTF8String], "r");
  char line[32] = "0";
  if (fp != NULL)
    {
      if (fgets(line, sizeof(line), fp) == NULL)
        {
          line[0] = '0';
        }
      pclose(fp);
    }
  [NSThread sleepForTimeInterval: 0.2];
  return (pid_t)atoi(line);
}

int
main(void)
{
  NSAutoreleasePool *arp = [[NSAutoreleasePool alloc] init];
  NSString *dir = [NSTemporaryDirectory() stringByAppendingPathComponent:
    [NSString stringWithFormat: @"t_strayapps.%d", (int)getpid()]];
  [[NSFileManager defaultManager] createDirectoryAtPath: dir
    withIntermediateDirectories: YES attributes: nil error: NULL];

  /* Display numbers no real server uses, so nothing outside the test can
   * match them. */
  int number = 5000 + (int)getpid() % 1000;
  NSString *testDisplay = [NSString stringWithFormat: @":%d", number];
  NSString *otherDisplay = [NSString stringWithFormat: @":%d", number + 1];

  PASS_EQUAL(UITestDisplayNumber(@":99"), @"99", "a plain display number");
  PASS_EQUAL(UITestDisplayNumber(@":99.0"), @"99", "the screen is dropped");
  PASS_EQUAL(UITestDisplayNumber(@"unix:99"), @"99", "unix: is local");
  PASS_EQUAL(UITestDisplayNumber(@"localhost:99.1"), @"99",
             "localhost: is local");
  PASS(UITestDisplayNumber(@"otherhost:99") == nil,
       "a remote display has no local number");
  PASS(UITestDisplayNumber(@"") == nil && UITestDisplayNumber(nil) == nil,
       "no display has no number");

  NSString *listing = @"/usr/lib/xorg/Xorg :0 -auth /var/run/xauth vt1\n"
    @"Xvfb :99 -screen 0 1024x768x24\n"
    @"/usr/bin/Xvnc :7 -geometry 1024x768\n"
    @"Xephyr -screen 800x600 :12\n"
    @"sleep 60 :13\n";
  PASS(UITestStrayCleanupRefusal(@":0", listing) != nil,
       "the cleanup refuses the user's desktop on :0");
  PASS(UITestStrayCleanupRefusal(@":0.0", @"Xvfb :0\n") != nil,
       "the cleanup refuses :0 even when Xvfb serves it");
  PASS(UITestStrayCleanupRefusal(@":7", listing) != nil,
       "the cleanup refuses a display served by a real X server");
  PASS(UITestStrayCleanupRefusal(@":13", listing) != nil,
       "the cleanup refuses a display it finds no X server for");
  PASS(UITestStrayCleanupRefusal(nil, listing) != nil,
       "the cleanup refuses when the test has no display");
  PASS(UITestStrayCleanupRefusal(@":99", listing) == nil,
       "the cleanup runs on a display served by Xvfb");
  PASS(UITestStrayCleanupRefusal(@":12", listing) == nil,
       "the cleanup runs on a display served by Xephyr");
  PASS(UITestStrayCleanupRefusal(@":9", listing) != nil,
       "a display number is not matched by a prefix of another one");

  pid_t server = startFakeXvfb(dir, testDisplay);
  PASS(UITestStrayCleanupRefusal(testDisplay, nil) == nil,
       "the cleanup finds the Xvfb of the test display with ps");

  pid_t desktop = startSleeper(dir, @"Menu", testDisplay);
  PASS_EQUAL(UITestProcessDisplay(desktop), testDisplay,
             "the display of a process is read from its environment");
  NSSet *before = UITestDriveUIPids(dir);
  PASS([before containsObject: [NSNumber numberWithInt: desktop]],
       "a live app with a DriveUI socket is listed");

  pid_t stray = startSleeper(dir, @"AppGardenFake", testDisplay);
  pid_t elsewhere = startSleeper(dir, @"TypicalAnalogFake", otherDisplay);
  pid_t old = desktop;
  NSSet *keep = [NSSet setWithObject: @"Menu"];
  NSArray *killed = UITestTerminateStrayApps(before, dir, testDisplay, keep,
                                             2.0, nil);

  NSArray *expected = [NSArray arrayWithObject: [NSNumber numberWithInt: stray]];
  PASS([killed isEqual: expected],
       "only the app that appeared on the test display is a stray");
  PASS(kill(stray, 0) != 0,
       "the stray app on the test display is terminated");
  PASS(kill(elsewhere, 0) == 0,
       "an app that appeared on another display is left alone");
  PASS(kill(old, 0) == 0, "an app that was there before is left alone");
  NSString *strayPath = [dir stringByAppendingPathComponent:
    [NSString stringWithFormat: @"driveui.%d.sock", (int)stray]];
  BOOL socketLeft = [[NSFileManager defaultManager]
    fileExistsAtPath: strayPath];
  PASS(!socketLeft, "the stray's socket is removed");

  /* A desktop component that restarted during the test is not a stray. */
  pid_t restarted = startSleeper(dir, @"Menu2", testDisplay);
  keep = [NSSet setWithObject: @"Menu2"];
  killed = UITestTerminateStrayApps(before, dir, testDisplay, keep, 2.0, nil);
  PASS([killed count] == 0 && kill(restarted, 0) == 0,
       "a kept desktop component survives even when it is new");

  /* A test run on the user's desktop must not close what the user opened. */
  pid_t users = startSleeper(dir, @"UserAppFake", @":0");
  killed = UITestTerminateStrayApps(before, dir, @":0",
                                    [NSSet set], 2.0, nil);
  PASS([killed count] == 0 && kill(users, 0) == 0,
       "nothing is closed when the test runs on :0");

  kill(old, SIGKILL);
  kill(restarted, SIGKILL);
  kill(elsewhere, SIGKILL);
  kill(users, SIGKILL);
  kill(server, SIGKILL);
  [[NSFileManager defaultManager] removeItemAtPath: dir error: NULL];
  [arp release];
  return 0;
}
