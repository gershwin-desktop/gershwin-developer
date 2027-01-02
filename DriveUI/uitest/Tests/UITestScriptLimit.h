/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 *
 * The wall-clock limit a script asks for when its work, such as a large
 * download, cannot fit the limit that is there to stop stuck scripts.
 */

#import <Foundation/Foundation.h>

/* The seconds named by a "# wall-clock limit: N s" line of the script, or 0
 * when it has none. */
double UITestScriptLimit(NSString *script);
