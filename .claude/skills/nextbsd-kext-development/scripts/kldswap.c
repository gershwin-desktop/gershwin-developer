/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */

/*
 * kldswap <loaded-file-name> <new .ko path>
 * Unload and load in one process: NextBSD's kext autoloader re-loads the
 * stock kext from its personality within a second of a plain kextunload.
 */
#include <sys/param.h>
#include <sys/linker.h>
#include <errno.h>
#include <stdio.h>
#include <string.h>

int
main(int argc, char **argv)
{
	int id, n;

	if (argc != 3) {
		fprintf(stderr, "usage: kldswap <loaded-file-name> <new.ko>\n");
		return (2);
	}
	id = kldfind(argv[1]);
	if (id >= 0 && kldunload(id) < 0) {
		printf("kldunload: %s\n", strerror(errno));
		return (1);
	}
	n = kldload(argv[2]);
	if (n < 0) {
		printf("kldload: %s\n", strerror(errno));
		return (1);
	}
	printf("old %d new %d\n", id, n);
	return (0);
}
