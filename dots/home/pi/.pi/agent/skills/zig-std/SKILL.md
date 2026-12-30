---
name: zig-std
description: Look up and explain the Zig standard library from the locally installed Zig compiler's own std source. Use when writing Zig code, choosing std APIs, or answering questions about Zig std (strings, collections, allocators, I/O, JSON, formatting, CLI, testing).
---

# Zig standard library from local source

Zig's std changes between releases, and online examples are often stale. The installed compiler's own std source is the ground truth. Version-specific traps and task/keyword layouts live in `references/`; load the matching file, then search the real source.

## 1. Locate std and version

Run the helper (resolve the skill directory relative to this file):

```bash
bash <skill-dir>/scripts/find-std.sh --dir
zig version
```

The helper runs `zig env` and prints `std_dir`. Record `zig version`.

If `zig` is missing from PATH, tell the user and stop. Do not guess standard-library APIs from memory.

## 2. Load the matching version reference

Read the reference file that matches the detected version before searching:

| Detected version | Reference file |
| --- | --- |
| `0.17.x` | `<skill-dir>/references/0.17.md` |
| `0.16.x` | `<skill-dir>/references/0.16.md` |
| `0.15.x` | `<skill-dir>/references/0.15.md` |
| `0.14.x` and older | `<skill-dir>/references/0.14.md` |

- Read the matching file first. It contains version traps and the task -> keyword/module layout.
- For a dev/master build or an unlisted version, use the nearest older reference as a map only, and verify every path against local source.
- Reference files are hints. Local source for the detected version always wins.

## 3. Search the local std source

Search with the helper:

```bash
bash <skill-dir>/scripts/find-std.sh <query> [module]
```

Examples: `find-std.sh ArrayList`, `find-std.sh Writer Io`, `find-std.sh toSlice process`.

Or search with `rg` directly:

```bash
rg -n --glob '*.zig' -B 10 '^ *pub (fn|const|struct|enum|union|type|var) .*Name' "$STD_DIR"
```

Then read the relevant source:

- Start at `$STD_DIR/std.zig` for the module map and re-exports (`pub const mem = @import("mem.zig");`). Follow `@import` aliases; the actual type may live in a subdirectory.
- Read the `///` doc comments above a declaration, then its signature and body when docs are thin.
- Check `test "..."` blocks in the same file; they are working usage examples for this exact compiler.
- Never cite an API you have not seen in this version's source.

## 4. Mine std for real usage examples

The std source is the best-practice reference for this exact Zig version. Use its tests and internal call sites as the primary example bank.

- List tests in a file, then read their bodies:
  `rg -n 'test "' "$STD_DIR/array_list.zig"`
- Find how std itself calls an API:
  `rg -n --glob '*.zig' '\bFunctionName\(' "$STD_DIR" | head -n 30`
- Read methods and tests together to learn the intended pattern: initialization, explicit allocator passing, `defer` cleanup, error propagation, iteration, and edge cases.
- Doc comments often contain small code snippets or usage notes; quote them when useful.
- Prefer in-repo patterns over guesses, blog posts, or memory.

## 5. Answer for a beginner (show more code)

- Name the one or two relevant std entries and what each is for; do not dump a whole module.
- Lead with code. Include:
  1. A minimal complete runnable example (`const std = @import("std");`, `main` or `test`, allocator, `defer deinit`, `try`).
  2. One or two short excerpts from std's own tests or call sites that show idiomatic usage, quoted from the local source with `$STD_DIR/file.zig:line` citations, plus a sentence explaining what each part demonstrates.
  3. A fuller example when the task takes several steps (initialize, append or parse, use, print, clean up; error handling; edge cases).
- Borrow the exact style std uses: `.empty` for `ArrayList`, allocator argument on each method, explicit cleanup, `try` propagation, `std.testing` in tests.
- Show and annotate the std test case; do not just describe it in prose. Point out the lines a beginner should copy.
- If `zig` is available, save the example to a temporary `.zig` file and run `zig run` or `zig test` to prove it compiles. Fix it until it works, or say clearly it was not verified.
- Cite the local source path and line for both the API and the example (`$STD_DIR/...:line`).
- When nothing in std fits, say so and suggest a small implementation or an external package. Do not invent std names.
- When helping the user learn, point out the next file or declaration to read so they can find similar APIs themselves.
