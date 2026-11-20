; Copying out of a removed calloc becomes a memset of the byte type (i32
; under b:32), not i8.
; RUN: opt -passes=instcombine -S %s | FileCheck %s

target datalayout = "e-m:e-b:32-p:32:32-i64:32-f32:32-f64:32-a:0:32-n32"

declare noalias ptr @calloc(i32, i32) allockind("alloc,zeroed") allocsize(0,1) "alloc-family"="malloc"
declare void @free(ptr) allockind("free") "alloc-family"="malloc"
declare void @llvm.memcpy.p0.p0.i32(ptr, ptr, i32, i1)

; CHECK-LABEL: @f(
; CHECK-NEXT: call void @llvm.memset.p0.i32(ptr {{.*}}%dst, i32 0, i32 4, i1 false)
; CHECK-NEXT: ret void
define void @f(ptr %dst) {
  %p = call ptr @calloc(i32 4, i32 1)
  call void @llvm.memcpy.p0.p0.i32(ptr %dst, ptr %p, i32 4, i1 false)
  call void @free(ptr %p)
  ret void
}
