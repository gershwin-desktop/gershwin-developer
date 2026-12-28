# Geometry method: relationships, alignment, audit

General method for precise layouts and for reconstructing a UI from a reference.
Under Gershwin, the values in [appearance-metrics.md](appearance-metrics.md)
win over any generic number here.

## Precedence and units

1. Explicit measurement for this exact element.
2. Explicit measurement for this layout context.
3. General spacing rule.
4. Visual balance.
5. Judgment.

Never reverse the order: an element specified 3 px from a bar's top is not
"vertically centered". Never normalize a specified value (13 is not 12, 18 is
not 16) and do not force an 8 px grid. State the unit (points, device pixels,
reference pixels) and convert once, at the rendering boundary. Name metrics as
constants and document derived values. When both exact reproduction and adaptive
behavior are needed, make them explicit modes (exact reference sizes; or
platform metrics, accessibility and scaling with the same spacing hierarchy) and
never mix them silently.

## Hierarchy

Four levels: frame (title bar, toolbar, bottom bar), margins, groups, local
relationships. A margin is not a gap. Do not fix a level-2 problem with a
level-4 metric: a dialog cramped against its edges is not helped by a control
gap. Members of a group get the small gap, sections a larger one, structurally
separate things at least the major one. Try whitespace before boxes or lines.

## Alignment

- Forms have a label column and a field column; `label.right = LABEL_X`,
  `field.left = FIELD_X` in every row. Do not tune per row for string length.
- Align text by baseline, not by box center.
- Equivalent choices (OK/Cancel, stacked buttons) share one width; related text
  fields share leading edge and width unless expected content differs.
- Center the group, not each object; then align inside it. Balance visual mass
  (labels, icons, transparent padding), not only bounding boxes.
- Keep control box, icon frame and artwork bounds apart: place artwork inside
  the specified icon frame; do not resize a control for padded artwork. Define
  frame and artwork size per icon class (application, interface, toolbar,
  control).

## Control sizes

Regular by default; one size per visual context (a compact pane may differ from
the window around it). Choose small only when the UI is really constrained,
after considering a larger window; mini only after small. Compactness comes from
smaller controls and fewer containers, not from shrinking every gap.

## Sizing and resizing

- Classify every dimension: fixed, intrinsic, minimum, maximum, flexible.
- Margins stay fixed and content grows: `contentWidth = windowWidth - left -
  right`. Express positions as offsets from edges, not absolute coordinates.
- Variable text: intrinsic size plus padding, not a literal width.
- Derive the minimum window size from the content:
  `top + margins + content heights + gaps + bottom`; a group of `n` controls is
  `n*h + (n-1)*gap`, a row is the sum of widths plus gaps.
- Constraint priority: intrinsic control minimum, readability, outer margins,
  control gaps, group spacing, decoration. When too small, drop decoration,
  then flexible content, optional controls, compact controls, reflow.
- Integer coordinates at 1x; 1 px hairlines stay 1 px (fix contrast or space
  instead); separators on the pixel grid with equal space above and below.

## Bottom bars (generic reference profile)

For reconstructions that use bottom bars; do not mix the two profiles.

| Metric | Regular | Small |
|---|---:|---:|
| Bar height | 32 | 22 |
| Control top offset | 3 | 1 |
| Left inset | 8 | 8 |
| Control gap | 8 | 8 |
| Text baseline below bar top | 18 | 13 |

Body height is the window body minus the bar.

The rest of that generic profile, for non-Gershwin reference work: 4 tight, 8
control gap and label-to-control, 12 group gap and each side of a separator, 14
title/frame to content, 16 major gap, 18 help/secondary control, 20 side and
bottom margin.

## Audit and diagnosis

Record per container: size, margins, top and bottom offsets; per repeated group:
control size, gaps, label gap, section gap. Assert invariants in tests
(margins, gaps, bar offsets, baselines).

From a screenshot: establish the scale, find window, content and control
rectangles, measure margins, repeated gaps and baselines, then look for
systematic errors. Fix the shared constraint, not five controls.

| Symptom | Broken metric |
|---|---|
| Everything shifted equally | container offset |
| Rows drift progressively | row gap |
| Labels align, fields do not | field column |
| First control right, later ones wrong | repeated gap |
| Cramped at every edge | outer margin |
| Bottom bar looks off | bar height, control offset, baseline (not control height) |

Do not nudge by +1/-2 px until it looks right; find the violated relationship
(baseline, gap, margin, group spacing, centering, intrinsic size).
