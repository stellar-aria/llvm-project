; Merging adjacent stores and loads with 32-bit bytes.
; RUN: opt -passes=instcombine -S %s | FileCheck %s
; RUN: opt -O2 -verify-each -disable-output %s
; RUN: opt -O3 -verify-each -disable-output %s
; RUN: opt -O0 -verify-each -disable-output %s
; RUN: opt -O1 -verify-each -disable-output %s

target datalayout = "e-m:e-b:32-p:32:32-i64:32-f32:32-f64:32-a:0:32-n32"

; Loading an i64 and storing its halves: the low half goes to byte 0, the
; high half (bits 32-63) to byte 1.
; CHECK-LABEL: @split(
; CHECK: %[[H:.*]] = lshr i64 %x, 32
define void @split(ptr %p, i64 %x) {
  %lo = trunc i64 %x to i32
  %h = lshr i64 %x, 32
  %hi = trunc i64 %h to i32
  store i32 %lo, ptr %p
  %p1 = getelementptr i32, ptr %p, i32 1
  store i32 %hi, ptr %p1
  ret void
}

; Combining two i32 loads into an i64 (load combining in AggressiveInstCombine
; at -O3) must use 32-bit lanes: (hi << 32) | lo.
define i64 @join(ptr %p) {
  %lo = load i32, ptr %p
  %p1 = getelementptr i32, ptr %p, i32 1
  %hi = load i32, ptr %p1
  %lo64 = zext i32 %lo to i64
  %hi64 = zext i32 %hi to i64
  %sh = shl i64 %hi64, 32
  %r = or i64 %sh, %lo64
  ret i64 %r
}
; RUN: opt -passes=aggressive-instcombine -S %s | FileCheck %s --check-prefix=AIC
; If folded, the result is one i64 load from %p; otherwise the two i32 loads
; stay. Either is correct; a load of i64 from %p + anything else is not.
; AIC-LABEL: @join(
; AIC-NOT: load i64, ptr %p1

; RUN: opt -O3 -S %s | FileCheck %s --check-prefix=O3
; O3-LABEL: @join(
; O3: %[[HP:.*]] = getelementptr {{.*}}i32, ptr %p, i32 1
; O3: %[[H:.*]] = load i32, ptr %[[HP]]
; O3: %[[HZ:.*]] = zext i32 %[[H]] to i64
; O3: %[[SH:.*]] = shl {{.*}}i64 %[[HZ]], 32
; O3: %[[L:.*]] = load i32, ptr %p
; O3: %[[LZ:.*]] = zext i32 %[[L]] to i64
; O3: or {{.*}}i64 %[[SH]], %[[LZ]]
