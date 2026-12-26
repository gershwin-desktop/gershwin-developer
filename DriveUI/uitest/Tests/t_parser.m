/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 *
 * t_parser - ObjectTesting coverage for how UITestParser turns script lines
 * into commands, for the forms whose operands the executor depends on.
 */

#import <Foundation/Foundation.h>
#import "Testing.h"
#import "../UITest.h"
/* Compiled in rather than listed in the GNUmakefile, like t_treeformat. */
#include "../UITestLexer.m"
#include "../UITestParser.m"

static UITestCommand *
parseOne(NSString *line)
{
  UITestParser *parser = [[[UITestParser alloc] init] autorelease];
  UITestProgram *prog = [[[UITestProgram alloc] init] autorelease];
  NSString *err = nil;
  if (![parser parseString: line sourceName: @"t_parser" program: prog
                     error: &err] || [prog.commands count] != 1)
    {
      return nil;
    }
  return [prog.commands objectAtIndex: 0];
}

int
main(void)
{
  NSAutoreleasePool *pool = [NSAutoreleasePool new];
  UITestCommand *cmd;

  /* The timeout after a text wait used to be dropped because "text contains"
   * stayed in front of it, so the wait gave up after the 2 s default. */
  cmd = parseOne(@"wait until text contains \"zzzz\" timeout 10s");
  PASS(cmd != nil && cmd.type == DDSCmdWaitUntil,
       "wait until text contains parses");
  PASS_EQUAL([cmd.words firstObject], @"10s",
             "wait until text contains keeps its timeout");
  PASS_EQUAL(cmd.string, @"zzzz", "wait until text contains keeps its text");
  PASS(cmd.assertKind == DDSAssertExists,
       "wait until text contains waits for presence");

  cmd = parseOne(@"wait until not exists text \"gone\" timeout 500ms");
  PASS_EQUAL([cmd.words firstObject], @"500ms",
             "wait until not exists text keeps its timeout");
  PASS(cmd.assertKind == DDSAssertNotExists,
       "wait until not exists text waits for absence");

  cmd = parseOne(@"wait until button \"OK\" timeout 30s");
  PASS_EQUAL([cmd.words firstObject], @"30s",
             "wait until button keeps its timeout");
  PASS(cmd.role == DDSRoleButton, "wait until button keeps its role");

  /* The count form left its measure, operator and operand in front of the
   * timeout, so the wait gave up after the 2 s default. */
  cmd = parseOne(@"wait until xwindow \"Notepad\" count >= 1 timeout 60s");
  PASS(cmd != nil && cmd.assertKind == DDSAssertXWindowCount,
       "wait until xwindow count parses");
  PASS_EQUAL(cmd.string2, @"count", "wait until xwindow keeps its measure");
  PASS([cmd.words count] == 3
       && [[cmd.words objectAtIndex: 0] isEqual: @">="]
       && [[cmd.words objectAtIndex: 1] isEqual: @"1"]
       && [[cmd.words objectAtIndex: 2] isEqual: @"60s"],
       "wait until xwindow count keeps operator, operand and timeout");

  cmd = parseOne(@"wait until xwindow \"Notepad\" count = 0");
  PASS([cmd.words count] == 2, "wait until xwindow count without a timeout");

  /* Without the text, the assert matched any widget at all, so "not
   * exists" always failed. */
  cmd = parseOne(@"assert not exists text \"was not accepted\"");
  PASS(cmd != nil && cmd.type == DDSCmdAssert, "assert not exists text parses");
  PASS_EQUAL(cmd.string, @"was not accepted",
             "assert not exists text keeps its text");
  PASS(cmd.assertKind == DDSAssertNotExists,
       "assert not exists text asserts absence");

  cmd = parseOne(@"assert text contains \"Hello\"");
  PASS_EQUAL(cmd.string, @"Hello", "assert text contains keeps its text");
  PASS(cmd.assertKind == DDSAssertContains,
       "assert text contains asserts containment");

  [pool release];
  return 0;
}
