; SROA's slicing assumes 8-bit bytes. With 32-bit bytes it only promotes
; allocas that mem2reg handles as they are and leaves the others alone.
; RUN: opt -passes=sroa -S %s | FileCheck %s

target datalayout = "e-m:e-b:32-p:32:32-i64:32-f32:32-f64:32-a:0:32-n32"

; A scalar alloca with only whole loads and stores is still promoted.
; CHECK-LABEL: @scalar(
; CHECK-NOT: alloca
; CHECK: ret i64 %b
define i64 @scalar(i64 %b) {
  %t = alloca i64
  store i64 %b, ptr %t
  %v = load i64, ptr %t
  ret i64 %v
}

; Reading the high half of an i64 (byte 1 of the i64 under b:32) needs
; slicing, which would split at 8-bit offsets; the alloca is left alone.
; CHECK-LABEL: @high(
; CHECK-NEXT: %t = alloca i64, align 1
; CHECK-NEXT: store i64 %b, ptr %t, align 1
; CHECK-NEXT: %hi.p = getelementptr i32, ptr %t, i32 1
; CHECK-NEXT: %hi = load i32, ptr %hi.p, align 1
; CHECK-NEXT: ret i32 %hi
define i32 @high(i64 %b) {
  %t = alloca i64
  store i64 %b, ptr %t
  %hi.p = getelementptr i32, ptr %t, i32 1
  %hi = load i32, ptr %hi.p
  ret i32 %hi
}

; A struct alloca accessed field by field is not split either.
; CHECK-LABEL: @pair(
; CHECK: alloca { i32, i64 }
define i64 @pair(i32 %a, i64 %b) {
  %t = alloca { i32, i64 }
  store i32 %a, ptr %t
  %f1 = getelementptr { i32, i64 }, ptr %t, i32 0, i32 1
  store i64 %b, ptr %f1
  %x = load i32, ptr %t
  %y = load i64, ptr %f1
  %x64 = zext i32 %x to i64
  %s = add i64 %y, %x64
  ret i64 %s
}
