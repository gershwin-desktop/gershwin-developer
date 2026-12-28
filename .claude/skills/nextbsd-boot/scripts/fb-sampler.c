/*
 * fb-sampler <width> <height> [device]
 * Run as root before X starts. Prints epoch time, the console state and five
 * pixels whenever one of them changes, to show who painted a black frame.
 * Assumes 32 bpp and a pitch of width * 4.
 */
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <fcntl.h>
#include <time.h>
#include <unistd.h>
#include <sys/mman.h>
#include <sys/sysctl.h>
#include <string.h>

int
main(int argc, char **argv)
{
	if (argc < 3) {
		fprintf(stderr, "usage: fb-sampler <width> <height> [device]\n");
		return (2);
	}
	size_t w = strtoul(argv[1], NULL, 10);
	size_t h = strtoul(argv[2], NULL, 10);
	int fd = open(argc > 3 ? argv[3] : "/dev/fb0", O_RDWR);
	if (fd < 0) {
		perror("open");
		return (1);
	}
	volatile uint32_t *p = mmap(0, w * h * 4, PROT_READ, MAP_SHARED, fd, 0);
	if (p == MAP_FAILED) {
		perror("mmap");
		return (1);
	}
	/* Corners, center and two off-center points: a whole-screen fill
	 * changes all five in one sample, the splash art only some. */
	size_t at[5] = {
		(h / 36) * w + w / 64,
		(h / 2) * w + w / 2,
		(h / 7) * w + w * 25 / 32,
		(h * 5 / 6) * w + w * 15 / 64,
		(h - h / 36) * w + w * 15 / 16
	};
	uint32_t prev[5] = { 1, 1, 1, 1, 1 };
	char st[32], pst[32] = "";
	for (;;) {
		uint32_t v[5];
		for (int i = 0; i < 5; i++) {
			v[i] = p[at[i]] & 0xffffff;
		}
		size_t sl = sizeof st;
		if (sysctlbyname("hw.iokit.console.state", st, &sl, 0, 0)) {
			st[0] = 0;
		}
		if (memcmp(v, prev, sizeof v) || strcmp(st, pst)) {
			struct timespec t;
			clock_gettime(CLOCK_REALTIME, &t);
			printf("%ld.%03ld %s %06x %06x %06x %06x %06x\n", (long)t.tv_sec,
			    t.tv_nsec / 1000000, st, v[0], v[1], v[2], v[3], v[4]);
			fflush(stdout);
			memcpy(prev, v, sizeof v);
			strcpy(pst, st);
		}
		usleep(5000);
	}
}
