; Heap-to-stack of a calloc initializes the alloca with a memset of the byte
; type (i32 under b:32), not i8.
; RUN: opt -passes=attributor -S %s | FileCheck %s

target datalayout = "e-m:e-b:32-p:32:32-i64:32-f32:32-f64:32-a:0:32-n32"

declare noalias ptr @calloc(i32, i32) allockind("alloc,zeroed") allocsize(0,1) "alloc-family"="malloc"
declare void @free(ptr) allockind("free") "alloc-family"="malloc"

; CHECK-LABEL: @f(
; CHECK-NOT: calloc
; CHECK: call void @llvm.memset.p0.i32(ptr {{.*}}, i32 0, i32 4, i1 false)
define i32 @f() {
  %p = call ptr @calloc(i32 4, i32 1)
  %v = load i32, ptr %p
  call void @free(ptr %p)
  ret i32 %v
}
