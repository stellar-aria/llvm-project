; Loads from memory set by a memset, with 32-bit bytes: the memset value is
; one 32-bit byte.
; RUN: opt -passes=instcombine -S %s | FileCheck %s

target datalayout = "e-m:e-b:32-p:32:32-i64:32-f32:32-f64:32-a:0:32-n32"

declare void @llvm.memset.p0.i32(ptr, i32, i32, i1)
declare void @use(ptr)

; An i8 narrower than the byte reads its low 8 bits: 0x107 -> 7.
; CHECK-LABEL: @narrow(
; CHECK: ret i8 7
define i8 @narrow(ptr %p) {
  call void @llvm.memset.p0.i32(ptr %p, i32 263, i32 3, i1 false)
  %q = getelementptr i32, ptr %p, i32 2
  %v = load i8, ptr %q
  ret i8 %v
}

; An i64 is two bytes of 7: 0x0000000700000007 = 30064771079.
; CHECK-LABEL: @wide(
; CHECK: ret i64 30064771079
define i64 @wide(ptr %p) {
  call void @llvm.memset.p0.i32(ptr %p, i32 7, i32 2, i1 false)
  %v = load i64, ptr %p
  ret i64 %v
}

; Byte 2 is outside a 2-byte memset, so the load stays.
; CHECK-LABEL: @outside(
; CHECK: %v = load i32, ptr %q
define i32 @outside(ptr %p) {
  call void @llvm.memset.p0.i32(ptr %p, i32 7, i32 2, i1 false)
  %q = getelementptr i32, ptr %p, i32 2
  %v = load i32, ptr %q
  ret i32 %v
}
