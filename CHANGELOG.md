# Changelog

Each release lists what changed since the release before it. The changes made
since the most recent release are under Unreleased.

## Unreleased

- Add the Gum module `base64`, which encodes and decodes Base64 text with the
  standard or the URL-safe alphabet, with or without padding. `wattle gum
  base64` copies it into a project.
- Add the Gum module `snip`, which edits edn text by path. Comments, discarded
  forms and the layout of everything else are unchanged. `wattle gum snip`
  copies it into a project.
- Add `update`, `update-in` and `assoc-in`, which return a new vector or map
  with one value replaced. `update-in` and `assoc-in` take a path of keys and
  create a missing nested collection as a map.
- Add `set?`, which checks whether a value is a set.
- Allow a `:native` lib in `info.edn` to import modules from Zig packages.
  `:pkgs` declares each package with `:url` and `:hash`, or `:path`, and its
  build options under `:args`. A build of a package with no `:hash` prints
  the hash. A lib's `:imports` names a package with `:pkg`
  and one of its modules with `:module`. `ExecutableNative` in `build.zig`
  has an `imports` field of `NativeImport`s, each resolved once for the host
  and once for the target.
- Accept a set in `vec`. The elements appear in the vector in iteration order.
- Show how to collect a fiber's remaining values with `(seq [x :in fiber] x)`
  in the error for a fiber passed where an indexed value is expected. This
  includes splicing and the final argument of `apply`.
- Accept `:winch` in `os/sigaction` and `os/proc-kill` on platforms with
  `SIGWINCH`. A terminal program can now handle window size changes.
- Report 128 plus the signal number from `os/execute` and `os/proc-wait` on
  Linux when a child is killed by a signal that dumps core, such as SIGSEGV.
  The result was 128.

## 0.5.1 (2026-12-07)

- Add examples to the wattle-peg(7) man page and clarify the wording of it
  and wattle(7).

## 0.5.0 (2026-12-07)

- Rename the PEG operators by what they do to the captures. An operator
  without a marker only matches, a `$` prefix adds a value to the result, and
  a `!` suffix changes the captures its pattern produced. `rep` takes one
  count, two counts or a pattern that captures the count. The old names are
  refused, so `'` inside a PEG no longer captures and `%` is no longer an
  alias of `join!`. `!` replaces `/` as the alias of `replace!`. A marshalled
  PEG reads as before.
- Add `$str` as the long name of the PEG operator `$`.
- Add `wattle serve`, with the alias `s`, which evaluates code for an editor.
  It reads one JSON request per line from standard input and writes JSON
  replies to standard output. Each file has its own environment, and a form
  that redefines a binding causes the forms that depend on it to be evaluated
  again. `res/editor/nvim/` is a Neovim client for it.
- Add a fifth argument to `compile`. When it is an array, the compiler appends
  a vector `[kind sym]` for each global binding the form defines or uses.
- Support `:cd` in `os/spawn` and `os/execute` on musl Linux.
- Add the wattle-peg(7) man page, which describes PEGs.

## 0.4.0 (2026-11-15)

- Require Zig 0.17.1.
- Allow `#` inside symbols and keywords, so `:div#main.post` and `foo#bar`
  each read as one token. A `#` that begins a form still opens dispatch. A
  name may not end in `#` and a keyword's name may not begin with one, so
  `x#`, `:div#` and `:#foo` are parse errors, as is `a#{1}`.
- Give a program built with `wattle build exe` or `wattle build web` a
  version label from the `:version` string in `info.edn`. A `:version` of
  `DEVEL` gives `DEVEL-` and the abbreviated hash of the project's commit.
  Code run at compile time reads the label from `*build-version*`, which
  `wattle build img --build-version` sets.
- Allow an `ffi/struct` or `ffi/signature` value to be passed to another
  thread with `ev/thread`.
- Make the single-type predicates, such as `number?`, `string?` and
  `fiber?`, native functions. A call with the wrong number of arguments
  raises when it runs rather than at compile time, and an abstract type
  named like a built-in type no longer satisfies that type's predicate.
- Speed up reading an array, tuple or vector element with `in`, `get` and
  `next`, and table lookups.
- Add a TextMate grammar for Wattle source in `res/editor/textmate`.
- Fix a `peg` callback that grew the buffer being matched moving the bytes
  the matcher was reading. Growing the buffer now raises. Fix the `peg`
  compiler panicking on the count -2147483648 and on a zero-width int or
  uint.
- Fix a closure over a local in a slot above 255 reading the wrong value.
  The compiler now raises an error for it.
- Fix `asm`, the bytecode verifier, unmarshalling and `debug/stack`
  accepting malformed sourcemaps, environment indices, fibers, channels
  and captured environments.
- Fix `os/stat` and `os/lstat` returning nil for every path on Linux
  before 4.11, which has no `statx`. On x86-64 and aarch64 they fall back to
  `newfstatat`. On other architectures they raise an error that names
  `statx` as the call that is not available.
- Fix `os/strftime` with a result that does not fit its buffer, and
  printing a buffer into itself.

## 0.3.1 (2026-10-24)

- Fix `wattle build exe` and `wattle build web` linking a stale image when a
  module that the entry file imports, or a file that a macro reads at compile
  time, changed and the entry file did not. `wattle build img --depfile path`
  writes a Makefile rule that lists each file read while the image was
  compiled, and `file/open` puts each path it opens for reading in the table
  bound to `*files-read*`.

## 0.3.0 (2026-10-23)

- Link the executables that `wattle build exe` builds for a musl target,
  such as `x86_64-linux-musl`, statically, so they start on a host without
  `/lib/ld-musl-<arch>.so.1`. `--no-static` links them dynamically. A static
  executable cannot load a native module at run time other than those whose
  `:for` names it.
- Allow a `:native` lib in `info.edn` to compile C into the module.
  `:c-sources` lists the C files, `:c-includes` the include directories and
  `:c-flags` the flags for the C compiler. `ExecutableNative` in `build.zig`
  has `c_sources`, `c_includes` and `c_flags` fields.
- Fix `wattle apps install` hashing a local directory in full before
  refusing it as not an application. The hash failed when a file under the
  directory was removed during the walk or the tree held a symbolic link.

## 0.2.2 (2026-10-15)

- Strip debug information and the static symbol table from the executables
  that `wattle build exe` builds. `--no-strip` (`-S`) keeps them.
  `ExecutableOptions` in `build.zig` has a `strip` field, false by default.

## 0.2.1 (2026-10-15)

- Strip debug information from the Windows release build and leave
  `wattle.pdb` out of its archive. The archive shrinks from about 4.2 MB to
  about 2.1 MB.
- Fix fetching a `:remote` lib or an application from Git failing at random
  with "No such file or directory" for `.git/objects/maintenance.lock`.
  Git's automatic maintenance ran in the background while the clone was
  removed, and is now turned off for these commands.

## 0.2.0 (2026-10-15)

- Require Zig 0.17.0. A native module must be built with the same Zig
  version as the runtime, so a module built with 0.16.0 no longer loads.
- Declare the host's types, constants and functions in Zig, from Zig's
  standard library where it has them, in place of `@cImport`. (`@cImport`
  was removed in Zig 0.17.0.)
- Build for macOS, Linux with glibc or musl, Windows with mingw, WASI and
  FreeBSD. Code for other platforms is removed.
- Write `ev/lock`, `ev/rwlock` and the channel lock in Zig on every
  platform. Releasing an `ev/lock` from a thread that does not hold it
  raises on Windows, as it already did elsewhere.
- Remove the file watcher: the `filewatch/*` functions, the
  `filewatch/watcher` type and the `-Dfilewatch` build option.
- `wattle build` and `wattle test` run without the event loop. A build
  without processes refuses them with "is not supported without
  processes", and a reduced-OS build with "is not supported with reduced os".
- Replace `wattle pkg` with `wattle apps` and `wattle deps`. `wattle apps`
  has install, upgrade, remove and list, and `wattle deps` has vendor,
  which copies each entry of `:vendored` in `info.edn` into the project.
  The verbs reinstall, update, clean and uninstall are removed. The `pkg/`
  functions become `app/`, `dep/` and `build/` functions, the
  `:uninstall` hook is `:remove`, and the hook script is `hooks.wattle` or
  `hooks/init.wattle`.
- Install an application in `lib/wattle/apps/<group>/<name>` under the
  prefix. `info.edn` needs a `:group`, and a name is unique across groups.
  The manifest records `:rev`, the revision of the installed source.
- Remove package dependencies: `info.edn` no longer takes `:dependencies`,
  and the `:postdeps` hook, `pkg/topolist` and `:auto-remove` are removed.
- Declare what a project builds in the `:exes`, `:libs` and `:docs`
  vectors of `info.edn` in place of `:artifacts` and `:man`. A lib or a
  doc names the exes it belongs to with `:for`. An exe of type `:source`
  is installed as Wattle source and run by `app/run`. A lib of type
  `:remote` is fetched from a Git repository or a tarball and pinned by
  `:hash`.
- Read `info.edn` only from the root of a project, not from `pkg/`.
- A bare import searches the directories of the `:modpath` binding,
  `.wattle` and `zig-out/lib` in a project, and finds only a lib that
  `info.edn` declares. It no longer searches `lib/wattle` under the
  prefix. The `:prefix:` replacement of `module/expand-path`,
  `module/add-prefix`, `app/add-file`, `app/add-directory` and `app/add`
  are removed.
- Add `crypto/hash`, `crypto/hasher`, `crypto/update!`, `crypto/digest`,
  `crypto/hmac` and `crypto/equal?` for SHA-256, SHA-512 and BLAKE3.
- Give each subcommand its own man page, and add wattle-applications(7),
  wattle-dependencies(7) and wattle-projects(7).
- Fix `%w` and `%y` printing one pair of a map twice and omitting another
  when the map contains a larger map.
- Fix `os/execute` and `os/spawn` on Windows dropping an empty-string
  argument, and failing to pass a stream from `os/open` to the child.
- Fix a failed `wattle apps upgrade` not restoring the previous
  application.

## 0.1.1 (2026-10-05)

- Strip debug information from the Linux release builds. On aarch64 the
  `wattle` executable shrinks from about 11 MB to about 2 MB. The new build
  option `-Dstrip=true` strips the executable in any build.
- Fix a contract test that aborted in optimized builds on glibc.

## 0.1.0 (2026-10-05)

- Initial release.
