# SHARC M3: non-8-bit bytes in IR and the middle end

Status: design approved in conversation, 2026-10-04
Parent: `2026-10-04-sharc-backend-design.md` (roadmap row M3)
Depends on: nothing; generic LLVM work. M4 (classic SHARC CodeGen) builds on it.

## 1. Goal and scope

Classic SHARC addresses memory in 32-bit words, so its C `char`, `short`
and `int` are all 32 bits and the smallest addressable unit (the IR byte) is
32 bits. M3 makes LLVM IR and the optimizer correct for modules whose
DataLayout says `b:32`, as far as M4 needs:

- import the open upstream stack for non-8-bit bytes (§2);
- test the middle end with a corpus of `b:32` IR shaped like classic-SHARC C,
  and fix or guard the passes that assume 8-bit bytes (§3, §4).

Out of scope: SelectionDAG, GlobalISel, AsmPrinter/MC data emission and debug
info (fixed during M4, in generic commits, when SHARC exercises them);
Clang's `CHAR_BIT`, `sizeof` and string literals (M5); vectorizers beyond
not crashing (SHARC has no vector registers); sanitizers and LTO; byte
widths other than 32 in tests (code stays width-generic where that is free).

Decisions (user, 2026-10-04): import the upstream stack rather than rewrite
it; cover what M4 needs, test-driven, rather than a broad audit; M3 is IR and
middle end, CodeGen fixes belong to M4.

## 2. The upstream stack

Sergei Barannikov's stack (branches `users/s-barannikov/byte/1..7` in
llvm/llvm-project, based on May 2026 `main`; all PRs open):

| # | Commit | PR | Title |
|---|---|---|---|
| 1 | 63fa6c81d677 | #106536 | [DataLayout] Add byte specification |
| 2 | 389835147eab | #106537 | [IR] Make @llvm.memset prototype byte width dependent |
| 3 | 611ae7ec7052 | #106538 | [ValueTracking] Make isBytewiseValue byte width agnostic |
| 4 | 389c7661aa94 | #106539 | [IRBuilder] Add getByteTy and use it in CreatePtrAdd |
| 5 | 966835daf0e3 | (in #106539's branch) | Use DL in ConstantExpr::getPtrAdd() / getInBoundsPtrAdd() |
| 6 | 2e73d7ff5209 | #106540 | [IR] Account for byte width in m_PtrAdd |
| 7 | 3ccd33f9471e | #106541 | [ValueTracking] Add CharWidth argument to getConstantStringInfo (NFC) |
| 8 | 21602592d581 | #106542 | [SimplifyLibCalls] Add initial support for non-8-bit bytes |

Import rules:

- `git cherry-pick -x` in this order onto `sharc`; the author stays Sergei
  Barannikov.
- A probe against today's base (October 2026) showed commit 1 applies
  cleanly and the others conflict in a few files each (intrinsic tables,
  `Constants`, ScalarEvolution, InstCombineCalls, unit tests, one Clang
  AMDGPU file). Conflicts are resolved against today's code and described in
  the commit message ("Conflicts: ...").
- After each commit: build, then its own tests plus `check-llvm-ir` and
  `check-llvm-analysis` pass before the next.
- Parts touching Clang, MLIR or sanitizers are kept as they are (they keep
  the stack coherent) and only compile-checked where the build includes them.
- These are generic commits, kept apart from SHARC target commits.

## 3. Test corpus

`llvm/test/Transforms/ByteWidth/`, generic (no SHARC dependency). Every
file's module has a `b:32` DataLayout (based on the provisional SHARC layout
`e-m:e-p:32:32-i64:32-f64:32-a:0:32-n32` plus `b:32`) and stands for code
Clang will emit for classic SHARC in M5:

| File | Content |
|---|---|
| `strings.ll` | `[N x i32]` strings; `strlen`, `strcmp`, `strchr`, `memcpy` of strings |
| `aggregates.ll` | struct copy, assignment and zero-init (`memcpy`/`memset` lengths in 32-bit bytes) |
| `pointers.ll` | `getelementptr i32`, `ptradd`, `i64` and `i8` GEPs (an `i8` occupies a whole 32-bit byte, so it steps by 1 byte) |
| `loop-idioms.ll` | loops LoopIdiomRecognize turns into `memset`/`memcpy`; LSR-reduced loops |
| `globals.ll` | loads from constant globals and aggregates (ConstantFolding at byte offsets) |
| `sroa.ll` | small struct allocas split by SROA |
| `store-merge.ll` | adjacent stores merged by InstCombine and MemCpyOpt |
| `switch-table.ll` | switch lowering to lookup tables |

Each file has:

1. robustness RUN lines: `opt -O0/-O1/-O2/-O3 -verify-each` (assertions
   build) with no crash and valid IR;
2. FileCheck lines for the facts that matter, computed by hand (a 4-word
   struct copy is `memcpy` of 4 bytes; `strlen` of a 5-character literal
   folds to 5; a GEP over `i32` steps by 1 byte).

## 4. Pass audit

Passes that do byte arithmetic, each tested under `b:32`: SROA, InstCombine
(load/store combining, GEP canonicalization), GVN (VNCoercion), MemCpyOpt,
LoopIdiomRecognize, ConstantFolding, SimplifyLibCalls (covered by the stack),
LSR. More are added when the corpus shows a problem.

For each pass the outcome is one of:

- **fixed:** a generic commit makes it byte-width correct, with a `b:32` test
  in the pass's own test directory;
- **guarded:** fixing is large, so the pass skips modules with
  `DL.getByteWidth() != 8` where it would be wrong; a test shows `b:32` code
  is left alone; the deferred fix is listed in §6;
- **unaffected:** a test shows correct `b:32` behaviour without a change.

Every change also keeps the pass's existing tests green, so 8-bit targets are
unaffected.

## 5. Docs

`llvm/docs/SHARCUsage.rst` gains "Non-8-bit bytes": the imported PRs and
their status, the audit table of §4 with outcomes, and the deferred items.
The LangRef text for `b:` comes with #106536.

## 6. Deferred items

- **SROA slicing (guarded).** `runSROA` promotes only allocas that mem2reg
  handles as they are when the byte width is not 8, and slices nothing.
  A fix makes slice offsets, integer widening and the extract/insert shifts
  in `SROA.cpp` use the byte width (about 40 sites). Until then struct
  allocas stay in memory unless GVN forwards their fields: a code-quality
  cost for M4, not a correctness one.
- **Constant string folding.** `getConstantStringInfo` (upstream #106541)
  returns false unless the character width is 8, so SimplifyLibCalls does
  not fold `strcmp`, `strchr` and similar calls on constant strings under
  `b:32` (`strlen` and the memory calls are handled). A fix needs a
  width-aware replacement for `StringRef` there.
- **Preferred alignment of large globals.** `DataLayout::getPreferredAlign`
  raises globals over 128 bits to `Align(16)`, which is 512 bits under
  `b:32`. Wastes memory; the threshold and alignment should scale with the
  byte width.
- **Switch table narrowing.** SimplifyCFG narrows lookup tables to `i8`
  when the values fit, which under `b:32` saves no space and adds an
  extension per lookup.
- **Narrow loads not forwarded.** VNCoercion and ConstantFolding refuse
  `i1`/`i8`/`i16` values narrower than a byte, so such loads are not
  forwarded from wider stores or memsets. Correct; with the SROA guard it
  keeps `bool`/`char` struct fields in memory.
- **Unreached byte arithmetic.** `AggressiveInstCombine::mergePartStores`
  (bit offset as bytes times 8; would be wrong under `b:32` once TTI allows
  misaligned accesses — audit in M4), LoopIdiomRecognize's `memset_pattern`
  repetition count and memmove check, a MemCpyOpt heuristic, and debug-info
  fragment offsets in DSE and GlobalOpt SRA.
- **Upstream report.** Worth raising on the series: the `getTypeAllocSize`
  integer case and the `half` fallback alignment (#106536; both also wrong
  in the series' own base), the eight `-b16` tests whose expectations depend
  on the former (#106542), and the calloc callers of `CreateMemSet` that
  still pass an `i8` value (#106537).

## 7. Completion criteria

1. All 8 upstream commits are imported with `-x` and authorship kept; each
   builds and passes its own tests.
2. Every corpus file passes `-O0` to `-O3` with `-verify-each`, and its
   FileCheck facts hold.
3. Every pass in §4 is recorded as fixed, guarded or unaffected, each with a
   test.
4. `check-llvm`, `check-lld` and the SHARC tests pass; 8-bit behaviour is
   unchanged.
5. The "Non-8-bit bytes" section of `SHARCUsage.rst` is written.

## 8. Status (2026-11-20)

M3 is implemented on the `sharc` branch. Against §7:

1. **Met.** All 8 upstream commits are imported with `-x` and Sergei
   Barannikov's authorship, from the series as force-pushed on 2026-10-07
   (2a95820c83d1 … e6453a8b16a4, rebased onto 7f9b09dab4c7) rather than the
   May hashes in §2: same commits, adapted to newer main, and closer to the
   branch's base. One textual conflict (memset operand types in
   `Intrinsics.td`) and new callers on main of changed APIs (IRBuilder,
   Verifier, NVPTX) are described under "Conflicts:" in the commit
   messages. Each builds and passes its own tests, with one ordering note:
   commit 4's `IRBuilderTest.CreatePtrAdd` needs commit 5 (constant GEPs
   fold through `ConstantExpr::getPtrAdd`), as in upstream's own order.
2. **Met.** All 8 corpus files pass `-O0` to `-O3` with `-verify-each`,
   and their facts hold after the single pass and, where they should
   survive, after `-O2`/`-O3`.
3. **Met.** Every §4 pass has an outcome and a test (table in
   `SHARCUsage.rst`): fixed — InstCombine (GEP canonicalization, which
   never terminated; calloc-copy memset), GVN (VNCoercion),
   ConstantFolding; guarded — SROA; unaffected — MemCpyOpt,
   LoopIdiomRecognize; LSR shows no miscompile but is not exercised without
   a target cost model; SimplifyLibCalls is covered by #106542 with constant
   string folding deferred. Beyond §4, the final review found and the
   branch fixed: DSE partial-store merging (a miscompile), memset-to-load
   forwarding in `Loads.cpp` (an assertion), and the calloc paths in
   GlobalOpt and the Attributor (an `i8` memset value against the new
   prototype); DataLayout fixes cover the integer allocation size and the
   fallback alignment of `half`. SimplifyCFG switch tables are correct;
   AggressiveInstCombine is not exercised without a target.
4. **Met.** After the review fixes, `llvm/test` and `lld/test`: 73957
   tests, no failures, with the example binaries built
   (`LLVM_BUILD_EXAMPLES` is off, so the 18 Examples tests need them).
   IRTests 936/936, AnalysisTests 724/724, UtilsTests 189/189. 8-bit
   behaviour is unchanged: every touched pass's test directory passes.
5. **Met.** "Non-8-bit bytes" is in `llvm/docs/SHARCUsage.rst`.

Changes against the design made during M3:

- Before the stack, the branch needed a SHARC build fix after its
  October rebase (`MCAsmInfo::ExceptionsType` removed upstream; a missing
  include).
- The plan's string facts expected `strcmp`/`strchr` of constant strings
  to fold; `getConstantStringInfo` supports only 8-bit characters, so the
  corpus checks the correct unfolded forms (§6).
- The corpus's `-O` runs originally only verified IR; a GVN miscompile at
  `-O2` passed them, so end-to-end FileCheck runs were added.
- Builds cover X86 and SHARC only; callers of changed APIs in other
  targets, Clang and MLIR were checked by search, not compiled.
