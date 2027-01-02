/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 *
 */

#import "UITestScriptLimit.h"

double
UITestScriptLimit(NSString *script)
{
  NSString *prefix = @"# wall-clock limit:";
  for (NSString *line in [script componentsSeparatedByString: @"\n"])
    {
      if ([line hasPrefix: prefix])
        {
          return [[line substringFromIndex: [prefix length]] doubleValue];
        }
    }
  return 0.0;
}
