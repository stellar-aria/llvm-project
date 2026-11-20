; Constant folding loads from globals with 32-bit bytes: each byte is
; 32 bits, so reinterpreting loads assemble 32-bit pieces.
; RUN: opt -passes=instsimplify -S %s | FileCheck %s

target datalayout = "e-m:e-b:32-p:32:32-i64:32-f32:32-f64:32-a:0:32-n32"

@g = constant [4 x i32] [i32 1, i32 2, i32 3, i32 4]
@pair = constant { i32, i64 } { i32 9, i64 81985529216486895 } ; 0x0123456789ABCDEF
@f = constant [2 x float] [float 1.0, float 2.0]

; An i64 load at byte 1 reads elements 1 and 2: 2 | 3 << 32 = 12884901890.
; CHECK-LABEL: @wide(
; CHECK: ret i64 12884901890
define i64 @wide() {
  %p = getelementptr i32, ptr @g, i32 1
  %v = load i64, ptr %p
  ret i64 %v
}

; Byte 2 of @pair is the high half of the i64: 0x01234567 = 19088743.
; CHECK-LABEL: @field_hi(
; CHECK: ret i32 19088743
define i32 @field_hi() {
  %p = getelementptr i32, ptr @pair, i32 2
  %v = load i32, ptr %p
  ret i32 %v
}

; Byte 1 of @pair is the low half: 0x89ABCDEF = 2309737967 = -1985229329.
; CHECK-LABEL: @field_lo(
; CHECK: ret i32 -1985229329
define i32 @field_lo() {
  %p = getelementptr i32, ptr @pair, i32 1
  %v = load i32, ptr %p
  ret i32 %v
}

; An i64 load of the whole field reassembles it.
; CHECK-LABEL: @field(
; CHECK: ret i64 81985529216486895
define i64 @field() {
  %p = getelementptr i32, ptr @pair, i32 1
  %v = load i64, ptr %p
  ret i64 %v
}

; Two floats read as an i64: 1.0f = 0x3F800000, 2.0f = 0x40000000, so
; 0x400000003F800000 = 4611686019492741120.
; CHECK-LABEL: @floats(
; CHECK: ret i64 4611686019492741120
define i64 @floats() {
  %v = load i64, ptr @f
  ret i64 %v
}
