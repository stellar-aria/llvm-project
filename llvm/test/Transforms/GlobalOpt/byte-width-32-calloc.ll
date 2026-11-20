; A calloc stored to a global becomes a global body initialized by a memset
; of the byte type (i32 under b:32), not i8.
; RUN: opt -passes=globalopt -S %s | FileCheck %s

target datalayout = "e-m:e-b:32-p:32:32-i64:32-f32:32-f64:32-a:0:32-n32"

@g = internal global ptr null

declare noalias ptr @calloc(i32, i32) allockind("alloc,zeroed") allocsize(0,1) "alloc-family"="malloc"

; calloc(4, 1) is 4 bytes.
; CHECK: @g.body = internal unnamed_addr global [4 x i32] undef
; CHECK-LABEL: @init(
; CHECK: call void @llvm.memset.p0.i64(ptr @g.body, i32 0, i64 4, i1 false)
define void @init() {
  %p = call ptr @calloc(i32 4, i32 1)
  store ptr %p, ptr @g
  ret void
}

define i32 @get() {
  %p = load ptr, ptr @g
  %v = load i32, ptr %p
  ret i32 %v
}
