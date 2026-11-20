; With 32-bit bytes the canonical constant-offset GEP is "getelementptr i32"
; (the byte type), not "getelementptr i8". InstCombine must treat it as
; already canonical rather than rewriting it into itself.
; RUN: opt -passes=instcombine -S %s | FileCheck %s

target datalayout = "e-m:e-b:32-p:32:32-i64:32-f32:32-f64:32-a:0:32-n32"

; Field 1 of { i32, i64 } is at byte 1; one i32 past it is byte 2.
; CHECK-LABEL: @high(
; CHECK: %f1 = getelementptr inbounds nuw i32, ptr %t, i32 1
; CHECK: %hi.p = getelementptr inbounds nuw i32, ptr %t, i32 2
define i32 @high(i64 %b) {
  %t = alloca { i32, i64 }
  %f1 = getelementptr { i32, i64 }, ptr %t, i32 0, i32 1
  store i64 %b, ptr %f1
  %hi.p = getelementptr i32, ptr %f1, i32 1
  %hi = load i32, ptr %hi.p
  ret i32 %hi
}

; A variable index over a struct type becomes an array of the byte type of
; the struct's size: { i32, i64 } is 3 bytes.
; CHECK-LABEL: @var(
; CHECK: %q = getelementptr [3 x i32], ptr %p, i32 %i
; CHECK: %r = getelementptr i32, ptr %q, i32 1
define ptr @var(ptr %p, i32 %i) {
  %q = getelementptr { i32, i64 }, ptr %p, i32 %i
  %r = getelementptr i32, ptr %q, i32 1
  ret ptr %r
}
