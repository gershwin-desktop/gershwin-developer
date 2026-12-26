/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 *
 * Executor for the GNUstep UI Automation UITest (see UITest.h / Executor.md).
 *
 * Walks UITestProgram.commands sequentially, translating each UITestCommand into a
 * semantic query on the UITestQueryEngine.  Contains no GNUstep-specific logic;
 * all accessibility lives in the engine.  Implements the on_error policy and
 * produces a per-command timed log (Executor.md sections 15/19).
 *
 * Durations ("100ms", "2s", "5m") are parsed here to seconds.
 */

#import "UITest.h"
#import "../DriveUITreeFormat.h"
#import "../X11Support.h"

@implementation UITestExecutor

- (id)initWithProgram:(UITestProgram *)program engine:(UITestQueryEngine *)engine
{
  if ((self = [super init]))
    {
      program_ = [program retain];
      engine_ = [engine retain];
      policy_ = @"stop";
      retryCount_ = 0;
      log_ = [[NSMutableString alloc] init];
      macros_ = [[NSMutableDictionary alloc] init];
      frameRefs_ = [[NSMutableDictionary alloc] init];
      /* Register every macro definition before running, so `call` works even
       * when the definition textually follows the call site (or lives inside
       * a block).  Nested blocks are walked recursively. */
      [self collectMacrosInto: macros_ from: program_.commands];
    }
  return self;
}
- (void)dealloc
{
  [program_ release];
  [engine_ release];
  [policy_ release];
  [log_ release];
  [macros_ release];
  [frameRefs_ release];
  [super dealloc];
}
- (NSString *)log { return log_; }

- (void)collectMacrosInto:(NSMutableDictionary *)macros
                    from:(NSArray *)commands
{
  for (UITestCommand *cmd in commands)
    {
      if (cmd.type == DDSCmdMacro && cmd.string)
        [macros setObject: cmd.body ?: [NSArray array] forKey: cmd.string];
      [self collectMacrosInto: macros from: cmd.body];
      [self collectMacrosInto: macros from: cmd.elseBody];
    }
}

/* Parse a duration "100ms"/"2s"/"5m" to seconds. */
 + (double)durationForString:(NSString *)s
{
  if (!s) return 0;
  if ([s hasSuffix: @"ms"]) return [[s substringToIndex: [s length] - 2] doubleValue] / 1000.0;
  if ([s hasSuffix: @"s"])  return [[s substringToIndex: [s length] - 1] doubleValue];
  if ([s hasSuffix: @"m"])  return [[s substringToIndex: [s length] - 1] doubleValue] * 60.0;
  return [s doubleValue];
}

/* Substitute ${VAR} references with the current value of a runtime variable
 * (set via setcount); unknown variables expand to an empty string.  Static
 * `set VAR="value"` variables were already expanded at parse time. */
- (NSString *)expandVariables:(NSString *)s
{
  if (s == nil) return nil;
  for (NSString *key in [program_.variables allKeys])
    {
      NSString *placeholder = [NSString stringWithFormat: @"${%@}", key];
      if ([s rangeOfString: placeholder].location != NSNotFound)
        s = [s stringByReplacingOccurrencesOfString: placeholder
          withString: [program_.variables objectForKey: key]];
    }
  return s;
}

static void SleepSeconds(double sec)
{
  if (sec <= 0) return;
  struct timespec ts;
  ts.tv_sec = (time_t)sec;
  ts.tv_nsec = (long)((sec - (double)ts.tv_sec) * 1e9);
  nanosleep(&ts, NULL);
}

static NSString *CommandName(UITestCommandType t)
{
  switch (t)
    {
      case DDSCmdActivate:    return @"activate application";
      case DDSCmdActivateXWindow: return @"activate xwindow";
      case DDSCmdTarget:      return @"target application";
      case DDSCmdLaunchApp:   return @"launch application";
      case DDSCmdFocusWindow: return @"focus window";
      case DDSCmdCloseWindow: return @"close window";
      case DDSCmdSelectMenu:  return @"select menu";
      case DDSCmdSelectTab:   return @"select tab";
      case DDSCmdSelectGlobalMenu: return @"select global menu";
      case DDSCmdInvokeButton: return @"invoke button";
      case DDSCmdClick:       return @"click";
      case DDSCmdDoubleClick: return @"doubleclick";
      case DDSCmdRightClick:  return @"rightclick";
      case DDSCmdClickAndWait: return @"click and wait until";
      case DDSCmdMenuAndWait: return @"select menu and wait until";
      case DDSCmdContextMenu: return @"context menu";
      case DDSCmdHover:       return @"hover";
      case DDSCmdScroll:      return @"scroll";
      case DDSCmdDrag:        return @"drag";
      case DDSCmdGrab:        return @"grab";
      case DDSCmdMovePointer: return @"move pointer";
      case DDSCmdReleasePointer: return @"release pointer";
      case DDSCmdType:        return @"type";
      case DDSCmdClear:       return @"clear";
      case DDSCmdPress:       return @"press";
      case DDSCmdPressKey:    return @"press key";
      case DDSCmdRun:         return @"run";
      case DDSCmdShell:       return @"shell";
      case DDSCmdWait:        return @"wait";
      case DDSCmdWaitUntil:   return @"wait until";
      case DDSCmdAssert:      return @"assert";
      case DDSCmdCapture:     return @"capture screenshot";
      case DDSCmdRecord:      return @"record";
      case DDSCmdLog:         return @"log";
      case DDSCmdOptions:     return @"on_error";
      case DDSCmdRepeat:      return @"repeat";
      case DDSCmdIf:          return @"if";
      case DDSCmdMacro:       return @"macro";
      case DDSCmdCall:        return @"call";
      default:                return @"?";
    }
}

/* `by <dx> <dy>` or `to left|right|top|bottom [edge]` - where a grabbed
 * pointer goes next. */
- (BOOL)movePointerWithWords:(NSArray *)words error:(NSString **)err
{
  NSMutableArray *w = [NSMutableArray array];
  for (NSString *word in words)
    [w addObject: [self expandVariables: word]];
  [w removeObject: @"edge"];
  if ([w count] == 2 && [[w objectAtIndex: 0] isEqualToString: @"to"])
    return [engine_ movePointerToEdge: [w objectAtIndex: 1] error: err];
  if ([w count] == 3 && [[w objectAtIndex: 0] isEqualToString: @"by"])
    return [engine_ movePointerByX: [[w objectAtIndex: 1] doubleValue]
                                 y: [[w objectAtIndex: 2] doubleValue] error: err];
  if (err) *err = @"the pointer moves `by <dx> <dy>` or `to left|right|top|bottom edge`";
  return NO;
}

/* drag titlebar "Title" by <dx> <dy> | to <edge> edge [hold <dur>]: grab the
 * titlebar, move, rest, release.  The button comes up whatever happened on
 * the way, or it would stay down for the rest of the session. */
- (BOOL)dragTitlebar:(UITestCommand *)cmd error:(NSString **)err
{
  NSMutableArray *w = [NSMutableArray arrayWithArray: [cmd words]];
  NSTimeInterval hold = 0;
  NSUInteger h = [w indexOfObject: @"hold"];
  if (h != NSNotFound)
    {
      if (h + 1 >= [w count])
        {
          if (err) *err = @"hold needs a duration";
          return NO;
        }
      hold = [UITestExecutor durationForString:
        [self expandVariables: [w objectAtIndex: h + 1]]];
      [w removeObjectsInRange: NSMakeRange(h, 2)];
    }

  if (![engine_ grabTitlebar: cmd.string error: err])
    return NO;
  BOOL ok = [self movePointerWithWords: w error: err];
  /* Where the pointer rests before the button comes up is what the window
   * manager acts on; a snap zone, for one, wants the pointer to linger. */
  if (ok)
    SleepSeconds(0.15 + hold);
  NSString *releaseErr = nil;
  if (![engine_ releasePointer: &releaseErr] && ok)
    {
      if (err) *err = releaseErr;
      return NO;
    }
  return ok;
}

- (NSString *)formatCommand:(UITestCommand *)cmd
{
  NSMutableString *s = [NSMutableString stringWithString: CommandName(cmd.type)];
  if ((cmd.type == DDSCmdClick || cmd.type == DDSCmdDoubleClick ||
       cmd.type == DDSCmdRightClick || cmd.type == DDSCmdClickAndWait ||
       cmd.type == DDSCmdClear || cmd.type == DDSCmdHover ||
       cmd.type == DDSCmdDrag) &&
      cmd.role != DDSRoleAny)
    {
      NSString *rn = UITestRoleName(cmd.role);
      if (rn) [s appendFormat: @" %@", rn];
    }
  if (cmd.type == DDSCmdScroll && cmd.role != DDSRoleAny)
    {
      NSString *rn = UITestRoleName(cmd.role);
      if (rn) [s appendFormat: @" %@", rn];
    }
  if (cmd.string) [s appendFormat: @" \"%@\"", cmd.string];
  if (cmd.type == DDSCmdClick && cmd.role == DDSRoleTitlebar && cmd.string2)
    [s appendFormat: @" %@", cmd.string2];
  if (cmd.windowTitle)
    [s appendFormat: @" in window \"%@\"", cmd.windowTitle];
  if (cmd.type == DDSCmdRepeat && [[cmd words] count] > 0)
    [s appendFormat: @" %@", [[cmd words] objectAtIndex: 0]];
  if (cmd.type == DDSCmdScroll && [[cmd words] count] > 0)
    {
      [s appendFormat: @" %@", [[cmd words] objectAtIndex: 0]];
      if ([[cmd words] count] > 1)
        [s appendFormat: @" %@", [[cmd words] objectAtIndex: 1]];
    }
  if ((cmd.type == DDSCmdDrag && cmd.role == DDSRoleTitlebar)
      || cmd.type == DDSCmdMovePointer)
    [s appendFormat: @" %@", [[cmd words] componentsJoinedByString: @" "]];
  else if (cmd.type == DDSCmdDrag && [[cmd words] count] > 0)
    {
      [s appendFormat: @" by %@", [[cmd words] objectAtIndex: 0]];
      if ([[cmd words] count] > 1) [s appendFormat: @" %@", [[cmd words] objectAtIndex: 1]];
    }
  if (cmd.type == DDSCmdClickAndWait || cmd.type == DDSCmdMenuAndWait)
    {
      NSString *waitRoleName = UITestRoleName(cmd.waitRole);
      if (cmd.assertKind == DDSAssertNotExists) [s appendString: @" not"];
      if (waitRoleName) [s appendFormat: @" %@", waitRoleName];
      if (cmd.string2) [s appendFormat: @" \"%@\"", cmd.string2];
    }
  return s;
}

/* Execute one command.  On success returns 0; otherwise an exit code and
 * reason.  This is the Executor.md "execute(node)" step. */
- (int)execute:(UITestCommand *)cmd reason:(NSString **)reason
{
  NSString *err = nil;
  NSDate *start = nil;
  int rc = 0;

  /* free-form duration timeout for wait-until is carried in words (the
   * parser stores only the duration token after the "timeout" keyword): in
   * words[0], or in words[2] for the count form (assertKind ==
   * DDSAssertXWindowCount), whose operator and operand come first. */
  double cTimeout = 2.0;
  NSUInteger durIndex = (cmd.assertKind == DDSAssertXWindowCount) ? 2 : 0;
  if (cmd.type == DDSCmdWaitUntil && [[cmd words] count] > durIndex)
    {
      NSString *durTok = [[cmd words] objectAtIndex: durIndex];
      /* durationForString: honours the "ms"/"s"/"m" suffix; a raw doubleValue
       * would turn "timeout 200ms" into 200 SECONDS. */
      cTimeout = [UITestExecutor durationForString: durTok];
    }
  (void)cTimeout;

  start = [NSDate date];
  switch (cmd.type)
    {
    case DDSCmdActivate:
      /* A desktop app can be momentarily unresponsive (its DriveUI server
       * posts work to the main thread; a busy Workspace stalls the reply for
       * a few seconds).  Retry the resolve+activate a few times so a
       * transient stall does not fail a test that the app recovers from. */
      rc = DDSAccessibilityError;
      for (int attempt = 0; attempt < 5; attempt++)
        {
          if ([engine_ resolveApplication: cmd.string error: &err] &&
              [engine_ activate: &err])
            {
              rc = 0;
              break;
            }
          if (attempt < 4) usleep(2000000);
        }
      break;
    case DDSCmdActivateXWindow:
      rc = ([engine_ activateXWindow: cmd.string error: &err])
        ? 0 : DDSAccessibilityError;
      break;
    case DDSCmdTarget:
      /* Point subsequent queries at the named app without raising it (see the
       * parser comment); a click would dismiss popups like the Action Search. */
      rc = ([engine_ resolveApplication: cmd.string error: &err])
        ? 0 : DDSAccessibilityError;
      break;
    case DDSCmdLaunchApp:
      rc = ([engine_ launchApplication: cmd.string error: &err])
        ? 0 : DDSAccessibilityError;
      break;
    case DDSCmdFocusWindow:
      if ([engine_ pid] == 0)
        rc = ([engine_ resolveApplication: cmd.string error: &err])
          ? 0 : DDSAccessibilityError;
      else rc = ([engine_ focusMainWindow: &err]) ? 0 : DDSAccessibilityError;
      break;
    case DDSCmdCloseWindow:
      if ([engine_ pid] == 0)
        { err = @"close window needs a target application"; rc = 2; break; }
      rc = ([engine_ closeWindowTitle: cmd.string error: &err])
        ? 0 : DDSAccessibilityError;
      break;
    case DDSCmdInvokeButton:
      if ([engine_ pid] == 0)
        { err = @"invoke button needs a target application"; rc = 2; break; }
      rc = ([engine_ invokeModalButton: cmd.string error: &err])
        ? 0 : DDSAccessibilityError;
      break;
    case DDSCmdSelectMenu:
      if (!cmd.string) { err = @"select menu needs a path (use \"Top/Sub\")"; rc = 1; break; }
      rc = ([engine_ selectMenuPath: cmd.string error: &err])
        ? 0 : DDSAccessibilityError;
      break;
    case DDSCmdSelectTab:
      if (!cmd.string) { err = @"select tab needs a label (use \"select tab \\\"Label\\\"\")"; rc = 1; break; }
      rc = ([engine_ selectTabItem: cmd.string inWindow: cmd.windowTitle
                             error: &err]) ? 0 : DDSAccessibilityError;
      break;
    case DDSCmdSelectGlobalMenu:
      if (!cmd.string) { err = @"select global menu needs a path (use \"Top/Sub\")"; rc = 1; break; }
      rc = ([engine_ triggerGlobalMenuPath: cmd.string error: &err])
        ? 0 : DDSAccessibilityError;
      break;
    case DDSCmdClick:
    case DDSCmdDoubleClick:
    case DDSCmdRightClick:
      if (cmd.type == DDSCmdClick && cmd.role == DDSRoleTitlebar)
        {
          rc = [engine_ clickTitlebarButton: cmd.string2 ofWindow: cmd.string error: &err]
            ? 0 : DDSAccessibilityError;
          break;
        }
      {
        int btn = (cmd.type == DDSCmdRightClick) ? 3 : 1;
        int cnt = (cmd.type == DDSCmdDoubleClick) ? 2 : 1;
        rc = [engine_ clickRole: cmd.role title: cmd.string inWindow: cmd.windowTitle
          button: btn count: cnt error: &err] ? 0 : DDSAccessibilityError;
      }
      break;
    case DDSCmdClickAndWait:
      {
        /* Compound verb: perform the click, then wait for the stated condition.
         * `click button "OK" and wait until window "Saving"`. */
        if (cmd.clickButton == 0) { cmd.clickButton = 1; cmd.clickCount = 1; }
        if ([engine_ clickRole: cmd.role title: cmd.string inWindow: cmd.windowTitle
          button: cmd.clickButton count: cmd.clickCount error: &err])
          {
            double to = 30.0;
            if ([[cmd words] count] > 0)
              to = [UITestExecutor durationForString: [[cmd words] objectAtIndex: 0]];
            if ([engine_ waitUntilRole: cmd.waitRole title: cmd.string2
                               inWindow: nil
                notExists: (cmd.assertKind == DDSAssertNotExists)
                          timeout: to error: &err])
              rc = 0;
            else
              rc = DDSTimeout;
          }
        else
          rc = DDSAccessibilityError;
      }
      break;
    case DDSCmdMenuAndWait:
      {
        /* Compound verb: select the menu item, then wait for the condition.
         * `select menu "File/Open" and wait until window "Open"`. */
        if ([engine_ selectMenuPath: cmd.string error: &err])
          {
            double to = 30.0;
            if ([[cmd words] count] > 0)
              to = [UITestExecutor durationForString: [[cmd words] objectAtIndex: 0]];
            if ([engine_ waitUntilRole: cmd.waitRole title: cmd.string2
                               inWindow: nil
                notExists: (cmd.assertKind == DDSAssertNotExists)
                          timeout: to error: &err])
              rc = 0;
            else
              rc = DDSTimeout;
          }
        else
          rc = DDSAccessibilityError;
      }
      break;
    case DDSCmdHover:
      rc = [engine_ hoverRole: cmd.role title: cmd.string inWindow: cmd.windowTitle
        error: &err] ? 0 : DDSAccessibilityError;
      break;
    case DDSCmdContextMenu:
      if (!cmd.string || !cmd.string2)
        { err = @"context menu needs \"Widget\" \"Item Title\""; rc = 1; break; }
      rc = ([engine_ contextMenuRole: cmd.role title: cmd.string
          itemTitle: cmd.string2 inWindow: cmd.windowTitle error: &err])
        ? 0 : DDSAccessibilityError;
      break;
    case DDSCmdScroll:
      {
        NSString *dir = ([[cmd words] count] > 0) ? [[cmd words] objectAtIndex: 0] : @"down";
        int amount = 1;
        if ([[cmd words] count] > 1) amount = [[[cmd words] objectAtIndex: 1] intValue];
        rc = [engine_ scrollRole: cmd.role title: cmd.string inWindow: cmd.windowTitle
          direction: dir amount: amount error: &err] ? 0 : DDSAccessibilityError;
      }
      break;
    case DDSCmdDrag:
      if (cmd.role == DDSRoleTitlebar)
        {
          rc = [self dragTitlebar: cmd error: &err] ? 0 : DDSAccessibilityError;
          break;
        }
      {
        double dx = 0, dy = 0;
        if (cmd.string2 != nil)
          {
            NSTimeInterval hold = ([[cmd words] count] > 0)
              ? [UITestExecutor durationForString: [[cmd words] objectAtIndex: 0]] : 0;
            rc = [engine_ dragRole: cmd.role title: cmd.string inWindow: cmd.windowTitle
                          ontoRole: cmd.role2 title: cmd.string2 hold: hold error: &err]
              ? 0 : DDSAccessibilityError;
            break;
          }
        NSArray *w = [cmd words];
        NSUInteger idx = 0;
        if ([w count] > 0 && [[w objectAtIndex: 0] isEqualToString: @"by"]) idx = 1;
        if ([w count] > idx) dx = [[w objectAtIndex: idx] doubleValue];
        if ([w count] > idx + 1) dy = [[w objectAtIndex: idx + 1] doubleValue];
        if (dx == 0 && dy == 0)
          {
            err = @"drag needs an offset (e.g. drag window \"...\" by 30 20)";
            rc = 1;
            break;
          }
        rc = [engine_ dragRole: cmd.role title: cmd.string inWindow: cmd.windowTitle
          byX: dx byY: dy error: &err] ? 0 : DDSAccessibilityError;
      }
      break;
    case DDSCmdGrab:
      rc = [engine_ grabTitlebar: cmd.string error: &err] ? 0 : DDSAccessibilityError;
      if (rc == 0) pointerGrabbed_ = YES;
      break;
    case DDSCmdMovePointer:
      rc = [self movePointerWithWords: [cmd words] error: &err] ? 0 : DDSAccessibilityError;
      break;
    case DDSCmdReleasePointer:
      rc = [engine_ releasePointer: &err] ? 0 : DDSAccessibilityError;
      pointerGrabbed_ = NO;
      break;
    case DDSCmdType:
      rc = [engine_ type: cmd.string error: &err] ? 0 : DDSAccessibilityError;
      break;
    case DDSCmdClear:
      rc = [engine_ clearRole: cmd.role title: cmd.string inWindow: cmd.windowTitle
        error: &err] ? 0 : DDSAccessibilityError;
      break;
    case DDSCmdPress:
      /* `press` with no argument means Return (the common submit action). */
      rc = [engine_ pressKeyCombo: cmd.string ?: @"Return" error: &err]
        ? 0 : DDSAccessibilityError;
      break;
    case DDSCmdPressKey:
      if (!cmd.string) { err = @"press key needs a key combo (use \"press key \\\"Cmd+C\\\"\")"; rc = 1; break; }
      rc = [engine_ pressPhysicalKeyCombo: cmd.string error: &err]
        ? 0 : DDSAccessibilityError;
      break;
    case DDSCmdRun:
      rc = [engine_ runCommandInRunDialog: cmd.string error: &err]
        ? 0 : DDSAccessibilityError;
      break;
    case DDSCmdShell:
      {
        /* A fixture that silently failed to appear would only surface later
         * as a confusing timeout, so a non-zero exit fails the step here. */
        if (!cmd.string) { err = @"shell needs a command"; rc = 1; break; }
        NSTask *task = [[[NSTask alloc] init] autorelease];
        [task setLaunchPath: @"/bin/sh"];
        [task setArguments: [NSArray arrayWithObjects: @"-c", cmd.string, nil]];
        [task launch];
        [task waitUntilExit];
        int status = [task terminationStatus];
        if (status != 0)
          {
            err = [NSString stringWithFormat: @"shell command exited with %d", status];
            rc = 1;
          }
        else
          rc = 0;
      }
      break;
    case DDSCmdWait:
      SleepSeconds([UITestExecutor durationForString: cmd.string]);
      rc = 0;
      break;
    case DDSCmdWaitUntil:
      {
        double to = cTimeout;
        BOOL ok = NO;
        NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow: to];
        while ([[NSDate date] compare: deadline] == NSOrderedAscending)
          {
            if (cmd.assertKind == DDSAssertXWindowCount)
              {
                NSString *op = ([cmd.words count] > 0) ? [cmd.words objectAtIndex: 0] : @"=";
                NSString *expectedStr = [self expandVariables: [cmd.words objectAtIndex: 1]];
                int expected = [expectedStr intValue];
                ok = [engine_ assertXWindow: cmd.string measure: cmd.string2 op: op
                  expected: expected error: nil];
              }
            else if (cmd.assertKind == DDSAssertMenuBar || cmd.assertKind == DDSAssertMenuBarNot)
              {
                ok = [engine_ menuBarHasItem: cmd.string
                  exists: (cmd.assertKind == DDSAssertMenuBar) error: nil];
              }
            else
              {
                BOOL present = [engine_ doesWidgetExist: cmd.role title: cmd.string
                  contains: nil inWindow: cmd.windowTitle error: &err];
                ok = (cmd.assertKind == DDSAssertNotExists) ? !present : present;
              }
            if (ok) break;
            usleep(100000);
          }
        rc = ok ? 0 : DDSTimeout;
        if (!ok) err = @"timed out waiting for condition";
      }
      break;
    case DDSCmdSetCount:
      {
        /* setcount VAR = count|x|y|width|height xwindow "Title" - store the
         * window count, or a coordinate of the window's frame, at runtime so
         * later comparisons can be relative. */
        NSString *var = cmd.string;
        NSString *title = cmd.string2;
        NSString *measure = ([[cmd words] count] > 0) ? [[cmd words] objectAtIndex: 0] : @"count";
        int value = 0;
        if (var == nil || [var length] == 0 || title == nil)
          { err = @"setcount needs VAR and a title"; rc = 1; break; }
        if (![engine_ measureXWindow: title measure: measure value: &value error: &err])
          { rc = 1; break; }
        [program_.variables setObject: [NSString stringWithFormat: @"%d", value]
                               forKey: var];
        rc = 0;
      }
      break;
    case DDSCmdAssert:
      if ([engine_ pid] == 0) { err = @"assert needs a target application"; rc = 2; break; }
      if (cmd.assertKind == DDSAssertFrameConstant)
        {
          NSString *e2 = nil;
          rc = [self assertFrameConstantForWindow: cmd.string error: &e2]
            ? 0 : DDSAssertFailed;
          err = e2;
        }
      else if (cmd.assertKind == DDSAssertMenuExists
               || cmd.assertKind == DDSAssertMenuNotExists
               || cmd.assertKind == DDSAssertMenuChecked
               || cmd.assertKind == DDSAssertMenuNotChecked
               || cmd.assertKind == DDSAssertMenuEnabled
               || cmd.assertKind == DDSAssertMenuDisabled
               || cmd.assertKind == DDSAssertMenuShortcut)
        {
          NSString *e2 = nil;
          rc = [engine_ assertMenuItemPath: cmd.string kind: cmd.assertKind
            shortcut: cmd.string2 error: &e2] ? 0 : DDSAssertFailed;
          err = e2;
        }
      else if (cmd.assertKind == DDSAssertXWindowCount)
        {
          NSString *op = ([cmd.words count] > 0) ? [cmd.words objectAtIndex: 0] : @"=";
          NSString *expectedStr = [self expandVariables: [cmd.words lastObject]];
          int expected = [expectedStr intValue];
          NSString *e2 = nil;
          rc = [engine_ assertXWindow: cmd.string measure: cmd.string2 op: op
            expected: expected error: &e2] ? 0 : DDSAssertFailed;
          err = e2;
        }
      else if (cmd.assertKind == DDSAssertMenuBar || cmd.assertKind == DDSAssertMenuBarNot)
        {
          NSString *e2 = nil;
          rc = [engine_ menuBarHasItem: cmd.string
            exists: (cmd.assertKind == DDSAssertMenuBar) error: &e2]
            ? 0 : DDSAssertFailed;
          err = e2;
        }
      else
        rc = [engine_ assertRole: cmd.role title: cmd.string inWindow: cmd.windowTitle
          kind: cmd.assertKind needle: cmd.string error: &err] ? 0 : DDSAssertFailed;
      break;
    case DDSCmdCapture:
      {
        NSString *outPath = nil;
        rc = [engine_ captureScreenshotToPath: cmd.string outPath: &outPath
          error: &err] ? 0 : DDSAccessibilityError;
        if (rc == 0 && outPath)
          fprintf(stderr, "[uitest] screenshot saved to %s\n", [outPath UTF8String]);
      }
      break;
    case DDSCmdRecord:
      {
        /* Capture the on-screen widget state into the execution log: a
         * read-only dump of the visible tree, complementing `capture
         * screenshot` (which saves a PNG). */
        NSString *tree = [engine_ widgetTreeText];
        if (!tree) { rc = DDSAccessibilityError; break; }
        NSString *label = cmd.string ?: @"";
        fprintf(stderr, "[uitest] record %s\n%s\n", [label UTF8String], [tree UTF8String]);
      }
      rc = 0;
      break;
    case DDSCmdRepeat:
      {
        int count = ([[cmd words] count] > 0) ? [[[cmd words] objectAtIndex: 0] intValue] : 0;
        int bodyRc = 0;
        for (int i = 0; i < count; i++)
          {
            bodyRc = [self runSequence: cmd.body applyPolicy: NO];
            if (bodyRc != 0) break;
          }
        rc = bodyRc;
      }
      break;
    case DDSCmdIf:
      {
        if (cmd.assertKind == DDSAssertDocked
            || cmd.assertKind == DDSAssertNotDocked)
          {
            BOOL state = [engine_ assertRole: cmd.role title: cmd.string
              inWindow: cmd.windowTitle kind: cmd.assertKind needle: nil error: &err];
            BOOL takeThen = state;
            rc = takeThen
              ? [self runSequence: cmd.body applyPolicy: NO]
              : [self runSequence: cmd.elseBody ?: [NSArray array] applyPolicy: NO];
            break;
          }
        if (cmd.assertKind == DDSAssertMenuExists
            || cmd.assertKind == DDSAssertMenuNotExists
            || cmd.assertKind == DDSAssertMenuChecked
            || cmd.assertKind == DDSAssertMenuNotChecked
            || cmd.assertKind == DDSAssertMenuEnabled
            || cmd.assertKind == DDSAssertMenuDisabled
            || cmd.assertKind == DDSAssertMenuShortcut)
          {
            BOOL state = [engine_ assertMenuItemPath: cmd.string
              kind: cmd.assertKind shortcut: cmd.string2 error: &err];
            BOOL takeThen = state;
            rc = takeThen
              ? [self runSequence: cmd.body applyPolicy: NO]
              : [self runSequence: cmd.elseBody ?: [NSArray array] applyPolicy: NO];
            break;
          }
        BOOL present = [engine_ doesWidgetExist: cmd.role title: cmd.string
          contains: nil inWindow: cmd.windowTitle error: &err];
        BOOL takeThen = (cmd.assertKind == DDSAssertNotExists) ? !present : present;
        rc = takeThen
          ? [self runSequence: cmd.body applyPolicy: NO]
          : [self runSequence: cmd.elseBody ?: [NSArray array] applyPolicy: NO];
      }
      break;
    case DDSCmdMacro:
      /* Macro definitions are registered up front (see initWithProgram:), so
       * reaching the definition itself is a no-op. */
      rc = 0;
      break;
    case DDSCmdCall:
      {
        NSArray *body = cmd.string ? [macros_ objectForKey: cmd.string] : nil;
        if (!body)
          {
            err = [NSString stringWithFormat: @"call: no macro named '%@'",
              cmd.string ?: @"(unnamed)"];
            rc = 1;
            break;
          }
        rc = [self runSequence: body applyPolicy: NO];
      }
      break;
    case DDSCmdLog:
      fprintf(stderr, "[uitest] %s\n", [cmd.string ?: @"" UTF8String]);
      rc = 0;
      break;
    case DDSCmdOptions:
      if ([[cmd words] count] > 0)
        policy_ = [[cmd words] objectAtIndex: 0];
      retryCount_ = 0;
      if ([[cmd words] count] > 1)
        retryCount_ = [[[cmd words] objectAtIndex: 1] intValue];
      rc = 0;
      break;
    default:
      rc = 1;
      err = @"unhandled command";
    }

  double ms = -[start timeIntervalSinceNow] * 1000.0;
  if ([log_ length]) [log_ appendString: @"\n"];
  if (rc == 0)
    [log_ appendFormat: @"%.3f %@ (line %lu)\n  SUCCESS  %.0f ms",
      ms / 1000.0, [self formatCommand: cmd], (unsigned long)cmd.line, ms];
  else
    [log_ appendFormat: @"%.3f %@ (line %lu)\n  %@  %.0f ms",
      ms / 1000.0, [self formatCommand: cmd], (unsigned long)cmd.line,
      err ?: @"runtime error", ms];
  if (reason) *reason = err;
  return rc;
}

/* Assert that a window's on-screen frame is identical to the one first
 * observed for that title in this run: the first observation is the reference
 * and passes, every later one must match it exactly.  Used to pin window
 * placement across repeated opens (e.g. a viewer window must open at the same
 * position every time). */
/* Frame string comparison with a small tolerance: the window manager can
 * round a restored frame by a pixel or two, so an exact string match would
 * flake on placement that is in fact stable.  A mismatch beyond 2px is a
 * real placement regression. */
- (BOOL)frameString:(NSString *)a matches:(NSString *)b
{
  NSRect ra = NSRectFromString (a);
  NSRect rb = NSRectFromString (b);
  return (fabs (NSMinX (ra) - NSMinX (rb)) <= 0.0
&& fabs (NSMinY (ra) - NSMinY (rb)) <= 0.0
         && fabs (NSWidth (ra) - NSWidth (rb)) <= 0.0
         && fabs (NSHeight (ra) - NSHeight (rb)) <= 0.0);
}

- (BOOL)assertFrameConstantForWindow:(NSString *)title error:(NSString **)err
{
  /* A freshly opened viewer animates in (birth animation) and the Workspace
   * re-applies the exact frame (with the title bar) asynchronously after the
   * window maps, so the frame keeps changing for a moment after `wait until
   * window` succeeds.  Poll until the frame has been STABLE across a
   * sustained period (two consecutive reads 500ms apart within tolerance) so
   * the animation is over before the frame-constant check records/compares -
   * a read mid-animation and a read after it would otherwise look like a 22px
   * placement change. */
  NSString *frame = nil;
  NSString *prev = nil;
  int stable = 0;
  for (int i = 0; i < 30; i++)
    {
      NSString *f = [engine_ frameOfWindowTitle: title error: nil];
      if (f != nil)
        {
          if (prev != nil && [self frameString: prev matches: f])
            {
              stable++;
              if (stable >= 6)
                {
                  /* The frame has been stable across a sustained period - the
                   * birth animation / decoration correction is over.  Wait a
                   * beat more so a trailing settle can never be caught
                   * mid-flight, then record. */
                  usleep (50000);
                  frame = [engine_ frameOfWindowTitle: title error: nil] ?: f;
                  break;
                }
            }
          else
            {
              stable = 0;
            }
          prev = f;
        }
      usleep (500000);
    }
  if (frame == nil)
    {
      frame = prev;
    }
  if (frame == nil)
    {
      return [engine_ frameOfWindowTitle: title error: err] != nil;
    }
  NSString *ref = [frameRefs_ objectForKey: title];
  if (!ref)
    {
      [frameRefs_ setObject: frame forKey: title];
      fprintf(stderr, "[uitest] frame of window '%s' recorded: %s\n",
        [title UTF8String], [frame UTF8String]);
      return YES;
    }
  if ([self frameString: ref matches: frame])
    {
      fprintf(stderr, "[uitest] frame of window '%s' stable: %s\n",
        [title UTF8String], [frame UTF8String]);
      return YES;
    }
  if (err) *err = [NSString stringWithFormat:
    @"frame of window '%@' changed (was %@, now %s)",
    title, ref, [frame UTF8String]];
  return NO;
}

/* Walk a command sequence, applying the error policy only at the top level
 * (a nested repeat/if/macro body propagates its first failure up to the
 * surrounding sequence, which then reacts to it). */
- (int)runSequence:(NSArray *)commands applyPolicy:(BOOL)applyPolicy
{
  int rc = 0;
  int retries = 0;
  for (UITestCommand *cmd in commands)
    {
      /* Each command runs in its own autorelease pool: every drive_ui
       * subprocess spawns pipes and file handles, and without a drain those
       * fds accumulate for the whole script and a long one (e.g.
       * menu_follows_app) exhausts the file-descriptor limit (EMFILE). */
      @autoreleasepool
        {
          NSString *reason = nil;
          rc = [self execute: cmd reason: &reason];
          if (rc != 0)
            {
              if (!applyPolicy) return rc;
              if ([policy_ caseInsensitiveCompare: @"continue"] == NSOrderedSame)
                continue;
              else if ([policy_ caseInsensitiveCompare: @"retry"] == NSOrderedSame &&
                       retries < retryCount_)
                {
                  retries++;
                  /* re-run the failed command */
                  rc = [self execute: cmd reason: &reason];
                  if (rc == 0) { retries = 0; continue; }
                  return rc;
                }
              return rc;  /* stop (default) */
            }
          retries = 0;
        }
    }
  return 0;
}

/* What the application showed when the script stopped.  A click that missed,
 * a button that was disabled or a drag that never started leaves no other
 * trace, and on a CI machine the log is all there is to read afterwards. */
- (void)logVisibleWidgets
{
  NSDate *scriptStart = startedAt_ ?: [NSDate distantPast];

  NSString *tree = [engine_ widgetTreeText];

  if (tree == nil)
    {
      fprintf(stderr, "[uitest] no widget tree (the application is gone)\n");
      NSString *ending = [engine_ launchedAppExitDescription];
      if (ending != nil)
        fprintf(stderr, "[uitest] %s\n", [ending UTF8String]);
      return;
    }
  fprintf(stderr, "[uitest] visible widgets when the script stopped:\n");
  int printed = 0;
  for (NSArray *f in DriveUIParseTree(tree))
    {
      if ([f count] < 9) continue;
      if ([[f objectAtIndex: 6] isEqualToString: @"1"]) continue;
      /* Rows without text (scrollers, clip views, table rows of a long list)
       * say nothing about why a step failed and would bury what does. */
      if ([[f objectAtIndex: 2] length] == 0) continue;
      if (printed++ >= 200)
        {
          fprintf(stderr, "  ...\n");
          break;
        }
      fprintf(stderr, "  %s\t%s\tenabled=%s\t%s\t%s\n",
        [[f objectAtIndex: 1] UTF8String], [[f objectAtIndex: 2] UTF8String],
        [[f objectAtIndex: 7] UTF8String], [[f objectAtIndex: 5] UTF8String],
        [[f objectAtIndex: 9] UTF8String]);
    }

  /* What the application itself said.  A script that starts an application
   * with its output redirected into UITEST_LOG_DIR (/tmp/uitest-logs by
   * default) gets those lines here, which is the only way to see a message
   * such as "cannot open the audio device" from a build machine. */
  NSString *logDir = [[[NSProcessInfo processInfo] environment]
    objectForKey: @"UITEST_LOG_DIR"] ?: @"/tmp/uitest-logs";
  NSFileManager *fm = [NSFileManager defaultManager];
  for (NSString *name in [[fm contentsOfDirectoryAtPath: logDir error: NULL]
                           sortedArrayUsingSelector: @selector(compare:)])
    {
      NSString *path = [logDir stringByAppendingPathComponent: name];
      /* A log another script left behind says nothing about this failure. */
      NSDate *written = [[fm attributesOfItemAtPath: path error: NULL]
        objectForKey: NSFileModificationDate];
      if (written != nil && [written compare: scriptStart] == NSOrderedAscending)
        continue;
      NSString *text = [NSString stringWithContentsOfFile: path
        encoding: NSUTF8StringEncoding error: NULL];
      if ([text length] == 0) continue;
      NSArray *lines = [text componentsSeparatedByString: @"\n"];
      NSUInteger from = ([lines count] > 40) ? [lines count] - 40 : 0;
      fprintf(stderr, "[uitest] last lines of %s:\n", [path UTF8String]);
      for (NSUInteger i = from; i < [lines count]; i++)
        fprintf(stderr, "  %s\n", [[lines objectAtIndex: i] UTF8String]);
    }

  /* Where the application's X windows really are: a subwindow over a control
   * (an OpenGL view draws into one) takes the clicks meant for it, and the
   * widget tree above would still show the control as visible and enabled. */
  NSString *xwindows = [X11Support windowTreeDescriptionForPID: [engine_ pid]];
  if ([xwindows length] > 0)
    fprintf(stderr, "[uitest] X windows of the application:\n%s",
      [xwindows UTF8String]);
}

- (int)run
{
  startedAt_ = [[NSDate date] retain];
  int rc = [self runSequence: program_.commands applyPolicy: YES];
  if (rc != 0)
    [self logVisibleWidgets];
  /* A script that stops between grab and release would leave the button
   * down in the X server, turning every later click into a drag. */
  if (pointerGrabbed_)
    {
      [engine_ releasePointer: nil];
      pointerGrabbed_ = NO;
    }
  return rc;
}

@end