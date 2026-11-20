; Struct copy and zero-initialization with 32-bit bytes: %S is 4 bytes.
; RUN: opt -passes=instcombine -S %s | FileCheck %s --check-prefix=IC
; RUN: opt -passes=memcpyopt -S %s | FileCheck %s --check-prefix=MCO
; RUN: opt -O0 -verify-each -disable-output %s
; RUN: opt -O1 -verify-each -disable-output %s
; RUN: opt -O2 -verify-each -disable-output %s
; RUN: opt -O3 -verify-each -disable-output %s

target datalayout = "e-m:e-b:32-p:32:32-i64:32-f32:32-f64:32-a:0:32-n32"

%S = type { i32, i32, i32, i32 }

declare void @llvm.memcpy.p0.p0.i32(ptr, ptr, i32, i1)
declare void @llvm.memset.p0.i32(ptr, i32, i32, i1)

; A one-byte memcpy is one i32 load and store (not i8).
; IC-LABEL: @copy1(
; IC: %[[V:.*]] = load i32, ptr %s
; IC: store i32 %[[V]], ptr %d
define void @copy1(ptr %d, ptr %s) {
  call void @llvm.memcpy.p0.p0.i32(ptr %d, ptr %s, i32 1, i1 false)
  ret void
}

; A two-byte memcpy is 64 bits.
; IC-LABEL: @copy2(
; IC: load i64, ptr %s
; IC: store i64
define void @copy2(ptr %d, ptr %s) {
  call void @llvm.memcpy.p0.p0.i32(ptr %d, ptr %s, i32 2, i1 false)
  ret void
}

; A one-byte memset of 7 is a store of i32 7.
; IC-LABEL: @set1(
; IC: store i32 7, ptr %d
define void @set1(ptr %d) {
  call void @llvm.memset.p0.i32(ptr %d, i32 7, i32 1, i1 false)
  ret void
}

; GEP over %S by 1 element is 4 bytes.
; IC-LABEL: @next(
; IC: getelementptr {{.*}}i32, ptr %p, i32 4
define ptr @next(ptr %p) {
  %q = getelementptr %S, ptr %p, i32 1
  ret ptr %q
}

; Four zero stores to consecutive bytes become one 4-byte memset of i32 0
; (MemCpyOpt always gives merged memsets an i64 length).
; MCO-LABEL: @zero(
; MCO: call void @llvm.memset.p0.i64(ptr {{.*}}%p, i32 0, i64 4, i1 false)
define void @zero(ptr %p) {
  store i32 0, ptr %p
  %p1 = getelementptr i32, ptr %p, i32 1
  store i32 0, ptr %p1
  %p2 = getelementptr i32, ptr %p, i32 2
  store i32 0, ptr %p2
  %p3 = getelementptr i32, ptr %p, i32 3
  store i32 0, ptr %p3
  ret void
}

; A struct copy through a temporary: memcpy-memcpy forwarding keeps 4 bytes
; (a memmove, since %d and %s may alias).
; MCO-LABEL: @forward(
; MCO: call void @llvm.memmove.p0.p0.i32(ptr {{.*}}%d, ptr {{.*}}%s, i32 4, i1 false)
define void @forward(ptr %d, ptr %s) {
  %t = alloca %S
  call void @llvm.memcpy.p0.p0.i32(ptr %t, ptr %s, i32 4, i1 false)
  call void @llvm.memcpy.p0.p0.i32(ptr %d, ptr %t, i32 4, i1 false)
  ret void
}
