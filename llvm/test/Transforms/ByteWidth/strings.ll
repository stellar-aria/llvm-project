; Strings on a target with 32-bit bytes: a char is one 32-bit byte, strings
; are [N x i32], and size_t is i32.
; RUN: opt -passes=instcombine -S %s | FileCheck %s
; RUN: opt -O0 -verify-each -disable-output %s
; RUN: opt -O1 -verify-each -disable-output %s
; RUN: opt -O2 -verify-each -disable-output %s
; RUN: opt -O3 -verify-each -disable-output %s

target datalayout = "e-m:e-b:32-p:32:32-i64:32-f32:32-f64:32-a:0:32-n32"

@hello = private constant [6 x i32] [i32 104, i32 101, i32 108, i32 108, i32 111, i32 0]
@abc = private constant [4 x i32] [i32 97, i32 98, i32 99, i32 0]
@abd = private constant [4 x i32] [i32 97, i32 98, i32 100, i32 0]
; A character that does not fit in 8 bits: 0x263A.
@wide = private constant [3 x i32] [i32 9786, i32 65, i32 0]

declare i32 @strlen(ptr)
declare i32 @strcmp(ptr, ptr)
declare ptr @strchr(ptr, i32)
declare void @llvm.memcpy.p0.p0.i32(ptr, ptr, i32, i1)

; "hello" has 5 characters.
; CHECK-LABEL: @len(
; CHECK: ret i32 5
define i32 @len() {
  %n = call i32 @strlen(ptr @hello)
  ret i32 %n
}

; A 32-bit character is one character, not four.
; CHECK-LABEL: @len_wide(
; CHECK: ret i32 2
define i32 @len_wide() {
  %n = call i32 @strlen(ptr @wide)
  ret i32 %n
}

; "abc" < "abd". Constant string folding needs 8-bit characters
; (getConstantStringInfo gives up for other widths), so this is not folded
; to -1; strcmp of two strings of known length becomes memcmp of
; 3 characters + NUL = 4 bytes.
; CHECK-LABEL: @cmp(
; CHECK: call i32 @memcmp(ptr {{.*}}@abc, ptr {{.*}}@abd, i32 4)
define i32 @cmp() {
  %r = call i32 @strcmp(ptr @abc, ptr @abd)
  ret i32 %r
}

; strchr("hello", 'l') would be @hello + 2 bytes, but without constant
; string folding for 32-bit characters the call is left alone.
; CHECK-LABEL: @chr(
; CHECK: call ptr @strchr(ptr {{.*}}@hello, i32 108)
define ptr @chr() {
  %p = call ptr @strchr(ptr @hello, i32 108)
  ret ptr %p
}

; Copying the string is 6 bytes; whatever instcombine does with it, no
; 8-bit types appear.
; CHECK-LABEL: @copy(
; CHECK-NOT: i8
; CHECK: ret void
define void @copy(ptr %d) {
  call void @llvm.memcpy.p0.p0.i32(ptr %d, ptr @hello, i32 6, i1 false)
  ret void
}
