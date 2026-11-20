//===- DataLayoutByteWidthTest.cpp - DataLayout byte width ----------------===//
//
// Part of the LLVM Project, under the Apache License v2.0 with LLVM Exceptions.
// See https://llvm.org/LICENSE.txt for license information.
// SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
//
//===----------------------------------------------------------------------===//

#include "llvm/IR/DataLayout.h"
#include "llvm/IR/DerivedTypes.h"
#include "llvm/IR/LLVMContext.h"
#include "llvm/Testing/Support/Error.h"
#include "gtest/gtest.h"

using namespace llvm;

namespace {

// The layout of the SHARC byte-width corpus (llvm/test/Transforms/ByteWidth).
const char *Layout32 = "e-m:e-b:32-p:32:32-i64:32-f32:32-f64:32-a:0:32-n32";

TEST(DataLayoutByteWidth, Parse) {
  EXPECT_EQ(DataLayout().getByteWidth(), 8u);
  auto DL = DataLayout::parse(Layout32);
  ASSERT_THAT_EXPECTED(DL, Succeeded());
  EXPECT_EQ(DL->getByteWidth(), 32u);
  EXPECT_THAT_EXPECTED(DataLayout::parse("b:12"), Failed());
  EXPECT_THAT_EXPECTED(DataLayout::parse("b:"), Failed());
}

TEST(DataLayoutByteWidth, Sizes) {
  LLVMContext C;
  DataLayout DL = cantFail(DataLayout::parse(Layout32));
  // Sizes are bits / 32, rounded up to whole bytes.
  EXPECT_EQ(DL.getTypeStoreSize(Type::getInt32Ty(C)).getFixedValue(), 1u);
  EXPECT_EQ(DL.getTypeStoreSize(Type::getInt64Ty(C)).getFixedValue(), 2u);
  EXPECT_EQ(DL.getTypeStoreSize(Type::getInt8Ty(C)).getFixedValue(), 1u);
  EXPECT_EQ(DL.getTypeAllocSize(PointerType::get(C, 0)).getFixedValue(), 1u);
  EXPECT_EQ(DL.getTypeAllocSizeInBits(Type::getInt64Ty(C)).getFixedValue(),
            64u);
  auto *S = StructType::get(C, {Type::getInt32Ty(C), Type::getInt64Ty(C)});
  EXPECT_EQ(DL.getTypeAllocSize(S).getFixedValue(), 3u);
  EXPECT_EQ(DL.getStructLayout(S)->getElementOffset(1).getFixedValue(), 1u);
  auto *A = ArrayType::get(Type::getInt32Ty(C), 6);
  EXPECT_EQ(DL.getTypeAllocSize(A).getFixedValue(), 6u);
}

TEST(DataLayoutByteWidth, NarrowFloatFallbackAlign) {
  LLVMContext C;
  DataLayout DL = cantFail(DataLayout::parse(Layout32));
  // No f16 spec: the fallback is the store size rounded up to a power of
  // two, here 16 bits -> one 32-bit byte.
  EXPECT_EQ(DL.getABITypeAlign(Type::getHalfTy(C)), Align(1));
  EXPECT_EQ(DL.getTypeAllocSize(Type::getHalfTy(C)).getFixedValue(), 1u);
}

TEST(DataLayoutByteWidth, RoundTrip) {
  DataLayout DL = cantFail(DataLayout::parse(Layout32));
  DataLayout Again = cantFail(DataLayout::parse(DL.getStringRepresentation()));
  EXPECT_EQ(Again.getByteWidth(), 32u);
  EXPECT_EQ(DL, Again);
}

} // namespace
