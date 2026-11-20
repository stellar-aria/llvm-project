; DSE merging a later partial store into an earlier constant store, with
; 32-bit bytes: byte offsets are 32 bits apart.
; RUN: opt -passes=dse -S %s | FileCheck %s
; RUN: sed -e 's/^target datalayout = "e-/target datalayout = "E-/' %s | opt -passes=dse -S | FileCheck %s --check-prefix=BE

target datalayout = "e-m:e-b:32-p:32:32-i64:32-f32:32-f64:32-a:0:32-n32"

; Little-endian: byte 1 of the i64 is bits 32-63, so 7 lands at 7 << 32
; = 30064771072. Big-endian: byte 1 is bits 0-31, so the value is 7.
; CHECK-LABEL: @hi(
; CHECK-NEXT: store i64 30064771072, ptr %p
; CHECK-NEXT: ret void
; BE-LABEL: @hi(
; BE-NEXT: store i64 7, ptr %p
; BE-NEXT: ret void
define void @hi(ptr %p) {
  store i64 0, ptr %p
  %hi = getelementptr i32, ptr %p, i32 1
  store i32 7, ptr %hi
  ret void
}

; Byte 0: little-endian bits 0-31 (7); big-endian bits 32-63 (7 << 32).
; CHECK-LABEL: @lo(
; CHECK-NEXT: store i64 7, ptr %p
; CHECK-NEXT: ret void
; BE-LABEL: @lo(
; BE-NEXT: store i64 30064771072, ptr %p
; BE-NEXT: ret void
define void @lo(ptr %p) {
  store i64 0, ptr %p
  store i32 7, ptr %p
  ret void
}
