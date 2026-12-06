/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

#import <errno.h>
#import <signal.h>
#import <stdio.h>
#import <string.h>
#import <unistd.h>
#if defined(__FreeBSD__) || defined(__NetBSD__) || defined(__OpenBSD__)
#import <sys/types.h>
#import <sys/sysctl.h>
#endif
#import "UITestStrayApps.h"

NSSet *
UITestDriveUIPids(NSString *socketDir)
{
  NSMutableSet *pids = [NSMutableSet set];
  NSArray *entries = [[NSFileManager defaultManager]
    contentsOfDirectoryAtPath: socketDir error: NULL];
  for (NSString *entry in entries)
    {
      if (![entry hasPrefix: @"driveui."] || ![entry hasSuffix: @".sock"])
        {
          continue;
        }
      NSRange range = NSMakeRange(8, [entry length] - 8 - 5);
      int pid = [[entry substringWithRange: range] intValue];
      /* A crashed app leaves its socket behind; only a live process counts. */
      if (pid > 0 && kill((pid_t)pid, 0) == 0)
        {
          [pids addObject: [NSNumber numberWithInt: pid]];
        }
    }
  return pids;
}

/* The process name when the process belongs to the calling user, else nil.
 * ps rather than /proc, which the BSDs do not mount. */
static NSString *
ownProcessName(pid_t pid)
{
  char cmd[96];
  snprintf(cmd, sizeof(cmd), "ps -o uid= -o comm= -p %d 2>/dev/null", (int)pid);
  FILE *fp = popen(cmd, "r");
  if (fp == NULL)
    {
      return nil;
    }
  char line[512];
  NSString *name = nil;
  if (fgets(line, sizeof(line), fp) != NULL)
    {
      int uid = -1;
      char comm[480];
      if (sscanf(line, "%d %479[^\n]", &uid, comm) == 2
        && uid == (int)getuid())
        {
          name = [[NSString stringWithUTF8String: comm] lastPathComponent];
        }
    }
  pclose(fp);
  return name;
}

NSString *
UITestDisplayNumber(NSString *display)
{
  NSRange colon = [display rangeOfString: @":" options: NSBackwardsSearch];
  if (display == nil || colon.location == NSNotFound)
    {
      return nil;
    }
  NSString *host = [display substringToIndex: colon.location];
  if ([host length] > 0 && ![host isEqualToString: @"unix"]
    && ![host isEqualToString: @"localhost"])
    {
      return nil;
    }
  NSString *rest = [display substringFromIndex: NSMaxRange(colon)];
  NSRange dot = [rest rangeOfString: @"."];
  NSString *number = (dot.location == NSNotFound)
    ? rest : [rest substringToIndex: dot.location];
  NSCharacterSet *nonDigits = [[NSCharacterSet decimalDigitCharacterSet]
    invertedSet];
  if ([number length] == 0
    || [number rangeOfCharacterFromSet: nonDigits].location != NSNotFound)
    {
      return nil;
    }
  return number;
}

/* The value of DISPLAY in a block of NUL-terminated "NAME=value" strings. */
static NSString *
displayInEnvironment(const char *block, size_t length)
{
  size_t offset = 0;
  while (offset < length)
    {
      const char *entry = block + offset;
      size_t entryLength = strnlen(entry, length - offset);
      if (entryLength > 8 && strncmp(entry, "DISPLAY=", 8) == 0)
        {
          return [[[NSString alloc] initWithBytes: entry + 8
            length: entryLength - 8 encoding: NSUTF8StringEncoding]
            autorelease];
        }
      offset += entryLength + 1;
    }
  return nil;
}

#if defined(__FreeBSD__) || defined(__NetBSD__) || defined(__OpenBSD__)
/* The process environment through sysctl, since the BSDs do not mount /proc.
 * The kernel answers ENOMEM while the buffer is too small; an environment
 * past the cap is not an application's. */
static NSMutableData *
environmentBlock(pid_t pid)
{
#if defined(__FreeBSD__)
  int mib[4] = { CTL_KERN, KERN_PROC, KERN_PROC_ENV, (int)pid };
#else
  int mib[4] = { CTL_KERN, KERN_PROC_ARGS, (int)pid, KERN_PROC_ENV };
#endif
  size_t size = 65536;
  while (size <= 16 * 1024 * 1024)
    {
      NSMutableData *buffer = [NSMutableData dataWithLength: size];
      size_t length = size;
      if (sysctl(mib, 4, [buffer mutableBytes], &length, NULL, 0) == 0)
        {
          [buffer setLength: length];
          return buffer;
        }
      if (errno != ENOMEM)
        {
          return nil;
        }
      size *= 2;
    }
  return nil;
}
#endif

NSString *
UITestProcessDisplay(pid_t pid)
{
#if defined(__linux__)
  NSData *block = [NSData dataWithContentsOfFile:
    [NSString stringWithFormat: @"/proc/%d/environ", (int)pid]];
  if (block == nil)
    {
      return nil;
    }
  return displayInEnvironment([block bytes], [block length]);
#elif defined(__FreeBSD__) || defined(__NetBSD__)
  NSMutableData *block = environmentBlock(pid);
  if (block == nil)
    {
      return nil;
    }
  return displayInEnvironment([block bytes], [block length]);
#elif defined(__OpenBSD__)
  /* OpenBSD returns a NULL-terminated vector of pointers into the buffer
   * itself, followed by the strings. */
  NSMutableData *block = environmentBlock(pid);
  if (block == nil)
    {
      return nil;
    }
  char **vector = (char **)[block mutableBytes];
  for (size_t i = 0; vector[i] != NULL; i++)
    {
      NSString *value = displayInEnvironment(vector[i], strlen(vector[i]));
      if (value != nil)
        {
          return value;
        }
    }
  return nil;
#else
  /* Unknown system: no display can be proven, so nothing is ever closed. */
  return nil;
#endif
}

NSString *
UITestStrayCleanupRefusal(NSString *display, NSString *serverListing)
{
  NSString *number = UITestDisplayNumber(display);
  if (number == nil)
    {
      return [NSString stringWithFormat:
        @"the test display \"%@\" is not a local X display", display];
    }
  if ([number intValue] == 0)
    {
      return [NSString stringWithFormat:
        @"the test runs on %@, the user's desktop", display];
    }
  if (serverListing == nil)
    {
      FILE *fp = popen("ps -ax -ww -o command= 2>/dev/null", "r");
      if (fp == NULL)
        {
          return @"ps could not be run to find the X server";
        }
      NSMutableData *output = [NSMutableData data];
      char chunk[4096];
      size_t got;
      while ((got = fread(chunk, 1, sizeof(chunk), fp)) > 0)
        {
          [output appendBytes: chunk length: got];
        }
      pclose(fp);
      serverListing = [[[NSString alloc] initWithData: output
        encoding: NSUTF8StringEncoding] autorelease];
    }

  NSString *token = [@":" stringByAppendingString: number];
  NSString *virtualServer = nil;
  for (NSString *line in [serverListing componentsSeparatedByString: @"\n"])
    {
      NSArray *words = [[line stringByTrimmingCharactersInSet:
        [NSCharacterSet whitespaceCharacterSet]]
        componentsSeparatedByString: @" "];
      NSString *server = [[words objectAtIndex: 0] lastPathComponent];
      if (![server hasPrefix: @"X"] || ![words containsObject: token])
        {
          continue;
        }
      /* Only a virtual server is known never to carry a login session; a
       * login manager starts a real one (Xorg) or a remote one (Xvnc). */
      if ([server isEqualToString: @"Xvfb"]
        || [server isEqualToString: @"Xephyr"])
        {
          virtualServer = server;
        }
      else
        {
          return [NSString stringWithFormat:
            @"%@ is served by %@, a desktop session's server", display,
            server];
        }
    }
  if (virtualServer == nil)
    {
      return [NSString stringWithFormat:
        @"no Xvfb or Xephyr serving %@ was found", display];
    }
  return nil;
}

NSArray *
UITestTerminateStrayApps(NSSet *before, NSString *socketDir,
                         NSString *display, NSSet *keepNames,
                         NSTimeInterval grace,
                         void (^inspect)(pid_t pid, NSString *name))
{
  NSMutableArray *strays = [NSMutableArray array];
  NSString *refusal = UITestStrayCleanupRefusal(display, nil);
  if (refusal != nil)
    {
      NSLog(@"uitest: not closing applications left open: %@", refusal);
      return strays;
    }
  NSString *testNumber = UITestDisplayNumber(display);
  for (NSNumber *number in UITestDriveUIPids(socketDir))
    {
      if ([before containsObject: number])
        {
          continue;
        }
      NSString *name = ownProcessName((pid_t)[number intValue]);
      if (name == nil || [keepNames containsObject: name])
        {
          continue;
        }
      NSString *appDisplay = UITestProcessDisplay((pid_t)[number intValue]);
      if (![UITestDisplayNumber(appDisplay) isEqualToString: testNumber])
        {
          NSLog(@"uitest: leaving %@ (%@) alone: it runs on display %@, "
            @"the test on %@", number, name, appDisplay, display);
          continue;
        }
      NSLog(@"uitest: terminating %@ (%@) on display %@, left open by the "
        @"failed test", number, name, appDisplay);
      [strays addObject: number];
      if (inspect != nil)
        {
          inspect((pid_t)[number intValue], name);
        }
    }

  for (NSNumber *number in strays)
    {
      kill((pid_t)[number intValue], SIGTERM);
    }
  NSDate *limit = [NSDate dateWithTimeIntervalSinceNow: grace];
  BOOL alive = YES;
  while (alive && [limit timeIntervalSinceNow] > 0)
    {
      alive = NO;
      for (NSNumber *number in strays)
        {
          if (kill((pid_t)[number intValue], 0) == 0)
            {
              alive = YES;
            }
        }
      if (alive)
        {
          usleep(100000);
        }
    }
  for (NSNumber *number in strays)
    {
      if (kill((pid_t)[number intValue], 0) == 0)
        {
          kill((pid_t)[number intValue], SIGKILL);
        }
      /* The socket of a killed app is never removed by the app itself. */
      unlink([[socketDir stringByAppendingPathComponent: [NSString
        stringWithFormat: @"driveui.%d.sock", [number intValue]]] UTF8String]);
    }
  return strays;
}
