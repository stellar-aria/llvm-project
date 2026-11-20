; Switch-to-lookup-table with 32-bit bytes: the index is in elements, which
; are bytes, so it is not scaled by 4. (The values are not linear, or
; SimplifyCFG would compute them instead of building a table.)
; RUN: opt -passes='simplifycfg<switch-to-lookup>' -S %s | FileCheck %s --check-prefixes=CHECK,SCFG
; RUN: opt -O2 -verify-each -disable-output %s
; RUN: opt -O2 -S %s | FileCheck %s --check-prefixes=CHECK,O2
; RUN: opt -O0 -verify-each -disable-output %s
; RUN: opt -O1 -verify-each -disable-output %s
; RUN: opt -O3 -verify-each -disable-output %s

target datalayout = "e-m:e-b:32-p:32:32-i64:32-f32:32-f64:32-a:0:32-n32"

; The values fit in 8 bits, so the table is narrowed to i8 (10, 25, 7, 40).
; Each i8 still occupies a whole 32-bit byte, so element %x is byte %x.
; CHECK: @switch.table.f = private unnamed_addr constant [4 x i8] c"\0A\19\07("
; CHECK-LABEL: @f(
; CHECK-NOT: mul
; CHECK-NOT: shl
; SCFG: %switch.gep = getelementptr inbounds [4 x i8], ptr @switch.table.f, i32 0, i32 %x
; At -O2 the GEP is canonicalized to the byte type, still %x bytes.
; O2: %switch.gep = getelementptr inbounds nuw i32, ptr @switch.table.f, i32 %x
; CHECK: load i8, ptr %switch.gep
define i32 @f(i32 %x) {
entry:
  switch i32 %x, label %def [
    i32 0, label %a
    i32 1, label %b
    i32 2, label %c
    i32 3, label %d
  ]
a: br label %ret
b: br label %ret
c: br label %ret
d: br label %ret
def: br label %ret
ret:
  %r = phi i32 [ 10, %a ], [ 25, %b ], [ 7, %c ], [ 40, %d ], [ 0, %def ]
  ret i32 %r
}
