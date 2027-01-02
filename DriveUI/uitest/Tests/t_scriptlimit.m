/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 *
 * t_scriptlimit - ObjectTesting coverage for UITestScriptLimit.m.
 */

#import <Foundation/Foundation.h>
#import "Testing.h"
#import "UITestScriptLimit.h"
/* Compiled in rather than listed in the GNUmakefile, like t_strayapps. */
#include "UITestScriptLimit.m"

int
main(void)
{
  NSAutoreleasePool *pool = [NSAutoreleasePool new];

  PASS(UITestScriptLimit(@"#!/usr/bin/env run_uitest\n# wall-clock limit: 600 s\n") == 600.0,
       "the declared limit is found");
  PASS(UITestScriptLimit(@"# Bottler\nwait 3s\n") == 0.0,
       "a script without one declares nothing");
  PASS(UITestScriptLimit(@"log \"# wall-clock limit: 600 s\"\n") == 0.0,
       "only a comment line declares it");

  [pool release];
  return 0;
}
