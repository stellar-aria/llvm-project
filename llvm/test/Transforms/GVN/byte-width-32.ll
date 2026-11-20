; GVN load forwarding (VNCoercion) with 32-bit bytes: byte offsets are
; 32 bits apart, and memset splats a 32-bit byte value.
; RUN: opt -passes=gvn -S %s | FileCheck %s

target datalayout = "e-m:e-b:32-p:32:32-i64:32-f32:32-f64:32-a:0:32-n32"

declare void @llvm.memset.p0.i32(ptr, i32, i32, i1)

; Little-endian: byte 0 of an i64 is bits 0-31.
; CHECK-LABEL: @store_lo(
; CHECK: %[[V:.*]] = trunc i64 %b to i32
; CHECK: ret i32 %[[V]]
define i32 @store_lo(ptr %p, i64 %b) {
  store i64 %b, ptr %p
  %v = load i32, ptr %p
  ret i32 %v
}

; Byte 1 of an i64 is bits 32-63: a shift by 32, not 8.
; CHECK-LABEL: @store_hi(
; CHECK: %[[S:.*]] = lshr i64 %b, 32
; CHECK: %[[V:.*]] = trunc i64 %[[S]] to i32
; CHECK: ret i32 %[[V]]
define i32 @store_hi(ptr %p, i64 %b) {
  store i64 %b, ptr %p
  %q = getelementptr i32, ptr %p, i32 1
  %v = load i32, ptr %q
  ret i32 %v
}

; memset of 2 bytes of 7 then an i64 load: 7 in each 32-bit half,
; 0x0000000700000007 = 30064771079.
; CHECK-LABEL: @memset_const(
; CHECK: ret i64 30064771079
define i64 @memset_const(ptr %p) {
  call void @llvm.memset.p0.i32(ptr %p, i32 7, i32 2, i1 false)
  %v = load i64, ptr %p
  ret i64 %v
}

; With a variable byte value the splat is (zext %c) | (zext %c << 32).
; CHECK-LABEL: @memset_var(
; CHECK: %[[Z:.*]] = zext i32 %c to i64
; CHECK: %[[SH:.*]] = shl i64 %[[Z]], 32
; CHECK: or i64 %[[Z]], %[[SH]]
define i64 @memset_var(ptr %p, i32 %c) {
  call void @llvm.memset.p0.i32(ptr %p, i32 %c, i32 2, i1 false)
  %v = load i64, ptr %p
  ret i64 %v
}
