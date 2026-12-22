// A template whose dependent __builtin_shufflevector call was parsed in a module
// is instantiated by an importer that never names the builtin itself. Rebuilding
// the call must declare the builtin in the importer rather than find no
// declaration of it (a reduced BMI does not make the module's visible).
//
// RUN: rm -rf %t
// RUN: split-file %s %t
//
// RUN: %clang_cc1 -std=c++20 -triple x86_64-unknown-linux-gnu %t/m.cppm \
// RUN:   -emit-reduced-module-interface -o %t/m.pcm
// RUN: %clang_cc1 -std=c++20 -triple x86_64-unknown-linux-gnu %t/use.cpp \
// RUN:   -fmodule-file=m=%t/m.pcm -emit-llvm -o - | FileCheck %t/use.cpp
//
// RUN: %clang_cc1 -std=c++20 -triple x86_64-unknown-linux-gnu %t/m.cppm \
// RUN:   -emit-module-interface -o %t/m-full.pcm
// RUN: %clang_cc1 -std=c++20 -triple x86_64-unknown-linux-gnu %t/use.cpp \
// RUN:   -fmodule-file=m=%t/m-full.pcm -emit-llvm -o - | FileCheck %t/use.cpp

//--- m.cppm
module;
typedef float v2f __attribute__((__vector_size__(8)));
template <int L> v2f dup(v2f v) { return __builtin_shufflevector(v, v, L, L); }
export module m;
export template <int L> v2f broadcast(v2f v) { return dup<L>(v); }

//--- use.cpp
import m;
typedef float v2f __attribute__((__vector_size__(8)));
v2f f(v2f v) { return broadcast<1>(v); }

// CHECK: shufflevector <2 x float> %{{.*}}, <2 x float> %{{.*}}, <2 x i32> <i32 1, i32 1>
