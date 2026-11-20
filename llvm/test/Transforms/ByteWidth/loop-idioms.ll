; Loop idioms with 32-bit bytes: an i32 element is one byte, so lengths are
; element counts and any i32 value is "bytewise".
; RUN: opt -passes=loop-idiom -S %s | FileCheck %s
; RUN: opt -passes='loop-reduce' -S %s | FileCheck %s --check-prefix=LSR
; RUN: opt -O2 -verify-each -disable-output %s
; RUN: opt -O2 -S %s | FileCheck %s
; RUN: opt -O3 -verify-each -disable-output %s
; RUN: opt -O0 -verify-each -disable-output %s
; RUN: opt -O1 -verify-each -disable-output %s

target datalayout = "e-m:e-b:32-p:32:32-i64:32-f32:32-f64:32-a:0:32-n32"

; for (i = 0; i < n; i++) a[i] = 0;  ->  memset(a, 0, n)
; CHECK-LABEL: @zero(
; CHECK: call void @llvm.memset.p0.i32(ptr {{.*}}%a, i32 0, i32 %n, i1 false)
define void @zero(ptr %a, i32 %n) {
entry:
  %c = icmp sgt i32 %n, 0
  br i1 %c, label %loop, label %exit
loop:
  %i = phi i32 [ 0, %entry ], [ %i.next, %loop ]
  %p = getelementptr i32, ptr %a, i32 %i
  store i32 0, ptr %p
  %i.next = add nuw nsw i32 %i, 1
  %done = icmp eq i32 %i.next, %n
  br i1 %done, label %exit, label %loop
exit:
  ret void
}

; Any i32 is a single byte, so storing 7 is also a memset (of i32 7).
; CHECK-LABEL: @seven(
; CHECK: call void @llvm.memset.p0.i32(ptr {{.*}}%a, i32 7, i32 %n, i1 false)
define void @seven(ptr %a, i32 %n) {
entry:
  %c = icmp sgt i32 %n, 0
  br i1 %c, label %loop, label %exit
loop:
  %i = phi i32 [ 0, %entry ], [ %i.next, %loop ]
  %p = getelementptr i32, ptr %a, i32 %i
  store i32 7, ptr %p
  %i.next = add nuw nsw i32 %i, 1
  %done = icmp eq i32 %i.next, %n
  br i1 %done, label %exit, label %loop
exit:
  ret void
}

; for (i = 0; i < n; i++) d[i] = s[i];  ->  memcpy(d, s, n)
; CHECK-LABEL: @copy(
; CHECK: call void @llvm.memcpy.p0.p0.i32(ptr {{.*}}%d, ptr {{.*}}%s, i32 %n, i1 false)
define void @copy(ptr noalias %d, ptr noalias %s, i32 %n) {
entry:
  %c = icmp sgt i32 %n, 0
  br i1 %c, label %loop, label %exit
loop:
  %i = phi i32 [ 0, %entry ], [ %i.next, %loop ]
  %ps = getelementptr i32, ptr %s, i32 %i
  %v = load i32, ptr %ps
  %pd = getelementptr i32, ptr %d, i32 %i
  store i32 %v, ptr %pd
  %i.next = add nuw nsw i32 %i, 1
  %done = icmp eq i32 %i.next, %n
  br i1 %done, label %exit, label %loop
exit:
  ret void
}

; An i64 array: element i is 2 * i bytes; memset length is 2 * n.
; CHECK-LABEL: @zero64(
; CHECK: %[[L:.*]] = shl nuw {{.*}}i32 %n, 1
; CHECK: call void @llvm.memset.p0.i32(ptr {{.*}}%a, i32 0, i32 %[[L]], i1 false)
define void @zero64(ptr %a, i32 %n) {
entry:
  %c = icmp sgt i32 %n, 0
  br i1 %c, label %loop, label %exit
loop:
  %i = phi i32 [ 0, %entry ], [ %i.next, %loop ]
  %p = getelementptr i64, ptr %a, i32 %i
  store i64 0, ptr %p
  %i.next = add nuw nsw i32 %i, 1
  %done = icmp eq i32 %i.next, %n
  br i1 %done, label %exit, label %loop
exit:
  ret void
}

; LSR steps the pointer by 2 bytes per i64 element.
; LSR-LABEL: @sum64(
; LSR: getelementptr {{.*}}i32, ptr %{{.*}}, i32 2
define i64 @sum64(ptr %a, i32 %n) {
entry:
  br label %loop
loop:
  %i = phi i32 [ 0, %entry ], [ %i.next, %loop ]
  %s = phi i64 [ 0, %entry ], [ %s.next, %loop ]
  %p = getelementptr i64, ptr %a, i32 %i
  %v = load i64, ptr %p
  %s.next = add i64 %s, %v
  %i.next = add nuw nsw i32 %i, 1
  %done = icmp eq i32 %i.next, %n
  br i1 %done, label %exit, label %loop
exit:
  ret i64 %s.next
}
