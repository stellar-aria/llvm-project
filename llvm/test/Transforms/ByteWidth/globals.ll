; Loads from constant globals and store-to-load forwarding with 32-bit bytes.
; RUN: opt -passes=instcombine -S %s | FileCheck %s --check-prefix=IC
; RUN: opt -passes=gvn -S %s | FileCheck %s --check-prefix=GVN
; RUN: opt -O2 -verify-each -disable-output %s
; RUN: opt -O2 -S %s | FileCheck %s --check-prefixes=IC,GVN
; RUN: opt -O0 -verify-each -disable-output %s
; RUN: opt -O1 -verify-each -disable-output %s
; RUN: opt -O3 -verify-each -disable-output %s

target datalayout = "e-m:e-b:32-p:32:32-i64:32-f32:32-f64:32-a:0:32-n32"

@g = constant [4 x i32] [i32 1, i32 2, i32 3, i32 4]
@pair = constant { i32, i64 } { i32 9, i64 81985529216486895 } ; 0x0123456789ABCDEF

; Element 2 is 3.
; IC-LABEL: @elt(
; IC: ret i32 3
define i32 @elt() {
  %p = getelementptr i32, ptr @g, i32 2
  %v = load i32, ptr %p
  ret i32 %v
}

; An i64 load at byte 1 reads elements 1 and 2, little-endian:
; 2 | 3 << 32 = 12884901890.
; IC-LABEL: @wide(
; IC: ret i64 12884901890
define i64 @wide() {
  %p = getelementptr i32, ptr @g, i32 1
  %v = load i64, ptr %p
  ret i64 %v
}

; The high 32 bits of the i64 field (byte 2 of @pair) are 0x01234567.
; IC-LABEL: @field_hi(
; IC: ret i32 19088743
define i32 @field_hi() {
  %p = getelementptr i32, ptr @pair, i32 2
  %v = load i32, ptr %p
  ret i32 %v
}

; Forwarding a stored i64 to a load of its second byte: bits 32-63.
; GVN-LABEL: @fwd(
; GVN: %[[H:.*]] = lshr i64 %x, 32
; GVN: %[[T:.*]] = trunc {{.*}}i64 %[[H]] to i32
; GVN: ret i32 %[[T]]
define i32 @fwd(ptr %p, i64 %x) {
  store i64 %x, ptr %p
  %q = getelementptr i32, ptr %p, i32 1
  %v = load i32, ptr %q
  ret i32 %v
}
