; GEP canonicalization counts offsets in 32-bit bytes.
; RUN: opt -passes=instcombine -S %s | FileCheck %s
; RUN: opt -O2 -verify-each -disable-output %s
; RUN: opt -O2 -S %s | FileCheck %s
; RUN: opt -O0 -verify-each -disable-output %s
; RUN: opt -O1 -verify-each -disable-output %s
; RUN: opt -O3 -verify-each -disable-output %s

target datalayout = "e-m:e-b:32-p:32:32-i64:32-f32:32-f64:32-a:0:32-n32"

; Element 7 of [10 x i32] is 7 bytes in.
; CHECK-LABEL: @arr(
; CHECK: getelementptr {{.*}}i32, ptr %a, i32 7
define ptr @arr(ptr %a) {
  %p = getelementptr [10 x i32], ptr %a, i32 0, i32 7
  ret ptr %p
}

; One i64 is 2 bytes.
; CHECK-LABEL: @i64step(
; CHECK: getelementptr {{.*}}i32, ptr %p, i32 2
define ptr @i64step(ptr %p) {
  %q = getelementptr i64, ptr %p, i32 1
  ret ptr %q
}

; An i8 occupies a whole byte: one i8 is 1 byte.
; CHECK-LABEL: @i8step(
; CHECK: getelementptr {{.*}}i32, ptr %p, i32 1
define ptr @i8step(ptr %p) {
  %q = getelementptr i8, ptr %p, i32 1
  ret ptr %q
}

; Two GEPs combine: 3 bytes + 2 * 2 bytes = 7.
; CHECK-LABEL: @combine(
; CHECK: getelementptr {{.*}}i32, ptr %p, i32 7
define ptr @combine(ptr %p) {
  %a = getelementptr i32, ptr %p, i32 3
  %b = getelementptr i64, ptr %a, i32 2
  ret ptr %b
}

; Pointer difference of two GEPs is in bytes: (5 - 2) = 3.
; CHECK-LABEL: @diff(
; CHECK: ret i32 3
define i32 @diff(ptr %p) {
  %a = getelementptr i32, ptr %p, i32 5
  %b = getelementptr i32, ptr %p, i32 2
  %ai = ptrtoint ptr %a to i32
  %bi = ptrtoint ptr %b to i32
  %d = sub i32 %ai, %bi
  ret i32 %d
}
