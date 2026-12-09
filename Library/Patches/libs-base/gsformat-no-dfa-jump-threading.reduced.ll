target datalayout = "e-m:w-p270:32:32-p271:32:32-p272:64:64-i64:64-i128:128-f80:128-n8:16:32:64-S128"
target triple = "x86_64-w64-windows-gnu"

@GSPrivateFormat.step4_jumps = constant [31 x ptr] [ptr blockaddress(@GSPrivateFormat, %.thread), ptr blockaddress(@GSPrivateFormat, %.thread), ptr blockaddress(@GSPrivateFormat, %.thread), ptr blockaddress(@GSPrivateFormat, %.thread), ptr blockaddress(@GSPrivateFormat, %.thread), ptr blockaddress(@GSPrivateFormat, %.thread), ptr blockaddress(@GSPrivateFormat, %.thread), ptr blockaddress(@GSPrivateFormat, %.thread), ptr blockaddress(@GSPrivateFormat, %.thread), ptr blockaddress(@GSPrivateFormat, %.thread), ptr blockaddress(@GSPrivateFormat, %.thread), ptr blockaddress(@GSPrivateFormat, %.thread), ptr blockaddress(@GSPrivateFormat, %.thread), ptr blockaddress(@GSPrivateFormat, %.thread), ptr blockaddress(@GSPrivateFormat, %4), ptr blockaddress(@GSPrivateFormat, %5), ptr blockaddress(@GSPrivateFormat, %8), ptr blockaddress(@GSPrivateFormat, %6), ptr blockaddress(@GSPrivateFormat, %7), ptr blockaddress(@GSPrivateFormat, %9), ptr blockaddress(@GSPrivateFormat, %.preheader1067), ptr blockaddress(@GSPrivateFormat, %14), ptr blockaddress(@GSPrivateFormat, %11), ptr blockaddress(@GSPrivateFormat, %12), ptr blockaddress(@GSPrivateFormat, %13), ptr blockaddress(@GSPrivateFormat, %.preheader1054), ptr blockaddress(@GSPrivateFormat, %10), ptr blockaddress(@GSPrivateFormat, %.thread), ptr blockaddress(@GSPrivateFormat, %.thread), ptr blockaddress(@GSPrivateFormat, %.thread), ptr blockaddress(@GSPrivateFormat, %15)]

define void @GSPrivateFormat(ptr %0, ptr %1, ptr %2, ptr %3) {
find_spec.exit:
  br label %._crit_edge1270

._crit_edge1270:                                  ; preds = %.preheader29.i.preheader, %find_spec.exit
  indirectbr ptr null, [label %.thread, label %15, label %10, label %.preheader1054, label %13, label %12, label %11, label %14, label %.preheader1067, label %9, label %7, label %6, label %8, label %5, label %4]

4:                                                ; preds = %._crit_edge1270
  ret void

5:                                                ; preds = %._crit_edge1270
  ret void

6:                                                ; preds = %._crit_edge1270
  ret void

7:                                                ; preds = %._crit_edge1270
  ret void

8:                                                ; preds = %._crit_edge1270
  %.0814 = phi i32 [ 0, %._crit_edge1270 ]
  switch i32 %.0814, label %.preheader29.i.preheader [
    i32 10, label %.preheader29.i.preheader
  ]

.preheader29.i.preheader:                         ; preds = %8, %8
  br label %._crit_edge1270

9:                                                ; preds = %._crit_edge1270
  ret void

10:                                               ; preds = %._crit_edge1270
  ret void

11:                                               ; preds = %._crit_edge1270
  ret void

12:                                               ; preds = %._crit_edge1270
  ret void

13:                                               ; preds = %._crit_edge1270
  ret void

.preheader1067:                                   ; preds = %._crit_edge1270
  ret void

.preheader1054:                                   ; preds = %._crit_edge1270
  ret void

14:                                               ; preds = %._crit_edge1270
  ret void

15:                                               ; preds = %._crit_edge1270
  ret void

.thread:                                          ; preds = %._crit_edge1270
  ret void
}

