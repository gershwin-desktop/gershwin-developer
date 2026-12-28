/*
 * Copyright (c) 2026 Simon Peter
 *
 * SPDX-License-Identifier: BSD-2-Clause
 */
/* pixman-probe.c - does pixman sample garbage for pixels whose PROJECTIVE
 * source point is negative?  (Seen with the WM window flip on pixman 0.44.)
 *
 * Build:  cc -O1 -o /tmp/pixman-probe pixman-probe.c -I/usr/include/pixman-1 -lpixman-1 -lm
 * Run:    /tmp/pixman-probe [scale] [filter]      filter 1 bilinear (default), 0 nearest
 *         AFFINE=1 /tmp/pixman-probe              same map without the perspective row
 *         SHOW=1 /tmp/pixman-probe                print the first garbage pixels
 * Expect: "painted outside (garbage) 0" on a fixed pixman; any other number
 * reproduces the bug.
 *
 * A 100x100 opaque white source is drawn through a projective transform into
 * a 300x300 transparent dest; every dest pixel whose exact source point lies
 * outside [0,100) must stay transparent.  The scale is applied to the whole
 * matrix (projective maps are scale-free), to show the result does not depend
 * on fixed-point magnitudes. */
#include <pixman.h>
#include <stdio.h>
#include <stdlib.h>
#include <math.h>

int main(int argc, char **argv) {
    double k = argc > 1 ? atof(argv[1]) : 1.0;
    int filter = argc > 2 ? atoi(argv[2]) : 1;
    uint32_t *src = malloc(100 * 100 * 4), *dst = calloc(300 * 300, 4);
    for (int i = 0; i < 100 * 100; i++) {
        src[i] = 0xffffffff;
    }
    pixman_image_t *s = pixman_image_create_bits(PIXMAN_a8r8g8b8, 100, 100, src, 400);
    pixman_image_t *d = pixman_image_create_bits(PIXMAN_a8r8g8b8, 300, 300, dst, 1200);
    /* dest -> source: a turned plane, source centred in the dest. */
    double m[3][3] = { { 1.0, 0.0, -100.0 }, { 0.0, 0.9, -100.0 }, { 0.002, 0.0, 0.8 } };
    if (getenv("AFFINE")) { m[2][0] = 0.0; m[2][2] = 1.0; }
    pixman_transform_t t;
    for (int i = 0; i < 3; i++) {
        for (int j = 0; j < 3; j++) {
            t.matrix[i][j] = (pixman_fixed_t)lround(m[i][j] * k * 65536.0);
        }
    }
    pixman_image_set_transform(s, &t);
    pixman_image_set_filter(s, filter ? PIXMAN_FILTER_BILINEAR : PIXMAN_FILTER_NEAREST, NULL, 0);
    pixman_image_composite32(PIXMAN_OP_OVER, s, NULL, d, 0, 0, 0, 0, 0, 0, 300, 300);
    int bad = 0, good = 0;
    for (int y = 0; y < 300; y++) {
        for (int x = 0; x < 300; x++) {
            double X = x + 0.5, Y = y + 0.5;
            double w = m[2][0] * X + m[2][1] * Y + m[2][2];
            double u = (m[0][0] * X + m[0][1] * Y + m[0][2]) / w;
            double v = (m[1][0] * X + m[1][1] * Y + m[1][2]) / w;
            int outside = u < -1.0 || v < -1.0 || u > 101.0 || v > 101.0;
            if (outside && dst[y * 300 + x] != 0) {
                bad++;
                if (getenv("SHOW") && bad < 8) {
                    printf("  garbage at %d,%d source %.1f,%.1f w %.3f\n", x, y, u, v, w);
                }
            }
            if (!outside && dst[y * 300 + x] != 0) {
                good++;
            }
        }
    }
    printf("scale %g filter %s: painted inside %d, painted outside (garbage) %d\n",
           k, filter ? "bilinear" : "nearest", good, bad);
    return 0;
}
