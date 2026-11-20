; SROA and struct allocas of 32-bit-byte fields. SROA's slicing assumes
; 8-bit bytes and is skipped for other byte widths (see
; Transforms/SROA/byte-width-32.ll), so these allocas stay; what matters is
; that nothing is split at 8-bit offsets. When SROA becomes byte-width
; aware, these become promotion checks: @pair adds %b and zext %a with no
; alloca, @low is "trunc i64 %b to i32" and @high is "lshr i64 %b, 32".
; RUN: opt -passes=sroa -S %s | FileCheck %s
; RUN: opt -O0 -verify-each -disable-output %s
; RUN: opt -O1 -verify-each -disable-output %s
; RUN: opt -O2 -verify-each -disable-output %s
; RUN: opt -O2 -S %s | FileCheck %s --check-prefix=O2
; RUN: opt -O3 -verify-each -disable-output %s

target datalayout = "e-m:e-b:32-p:32:32-i64:32-f32:32-f64:32-a:0:32-n32"

; CHECK-NOT: i8

; At -O2 GVN forwards the stores, end to end:
; O2-LABEL: @pair(
; O2-NOT: alloca
; O2: %[[X:.*]] = zext i32 %a to i64
; O2: %[[S:.*]] = add i64 %b, %[[X]]
; O2: ret i64 %[[S]]
; O2-LABEL: @low(
; O2: %[[L:.*]] = trunc i64 %b to i32
; O2: ret i32 %[[L]]
; Byte 2 of the struct is bits 32-63 of %b.
; O2-LABEL: @high(
; O2: %[[H:.*]] = lshr i64 %b, 32
; O2: %[[T:.*]] = trunc {{.*}}i64 %[[H]] to i32
; O2: ret i32 %[[T]]

; { i32, i64 }: the i64 is at byte 1 and is 2 bytes.
; CHECK-LABEL: @pair(
; CHECK: %t = alloca { i32, i64 }
; CHECK: getelementptr { i32, i64 }, ptr %t, i32 0, i32 1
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

; The low half of the i64 field (byte 1 of the struct).
; CHECK-LABEL: @low(
; CHECK: %t = alloca { i32, i64 }
; CHECK: %lo = load i32, ptr %f1
define i32 @low(i64 %b) {
  %t = alloca { i32, i64 }
  %f1 = getelementptr { i32, i64 }, ptr %t, i32 0, i32 1
  store i64 %b, ptr %f1
  %lo = load i32, ptr %f1
  ret i32 %lo
}

; The high half is at byte 2 of the struct, one 32-bit byte past %f1.
; CHECK-LABEL: @high(
; CHECK: %t = alloca { i32, i64 }
; CHECK: %hi.p = getelementptr i32, ptr %f1, i32 1
; CHECK: %hi = load i32, ptr %hi.p
define i32 @high(i64 %b) {
  %t = alloca { i32, i64 }
  %f1 = getelementptr { i32, i64 }, ptr %t, i32 0, i32 1
  store i64 %b, ptr %f1
  %hi.p = getelementptr i32, ptr %f1, i32 1
  %hi = load i32, ptr %hi.p
  ret i32 %hi
}
