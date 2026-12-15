# The Zig runtime

Wattle's runtime is written in Zig. This document describes its source layout,
module dependencies, implementation rules and extension procedures.

[`module.zig`](module.zig) is the native module package's root. It documents
the interface for module authors, including abstract-type callbacks and which
callbacks may raise. [`../test/README.md`](../test/README.md) describes the test
strategy and the checks required for a change.

## Overview

`src/` contains Zig source and no C source. The runtime links libc.
macOS requires `libSystem` for kernel access, and native module loading uses
`dlopen`.

Host types, constants and functions use Zig's standard library declarations
where available: `std.c`, `std.posix`, `std.os.linux` or `std.os.windows`.
Declarations absent from the standard library are written in Zig beside their
callers. The runtime supports macOS, Linux with glibc or musl, Windows with
mingw, WASI and FreeBSD.

The following rules apply throughout the runtime:

- Raises return error unions. The runtime uses no non-local jumps, so `defer`
  and `errdefer` are legal everywhere. See [Raising](#raising).

- Native modules call runtime functions through a table of function pointers.
  Runtime files use `@import` for internal dependencies. See
  [Boundaries](#boundaries).

- Pointer types follow a fixed set of conventions. `[*c]` is restricted to
  the C boundary. A counted byte range is a slice. A pointer to a single object
  is `*T`, or `?*T` when the code tests for absence. A C string uses
  `[*:0]const u8` only when the terminating NUL is read.

- The build supplies configuration through `options.<name>` or `config`.
  See [Configuration](#configuration).

## Source tree

Source files are grouped by compilation. A native module's shared library
compiles `src/api/` and its root files. It must not compile `src/host/` or
`src/runtime/`.

| directory      | compiled by                                      |
| -------------- | ------------------------------------------------ |
| `src/api/`     | a native module's shared library and the runtime |
| `src/host/`    | the runtime                                      |
| `src/runtime/` | the runtime, as a single compilation             |
| `src/boot/`    | the image generator                              |
| `src/client/`  | the `wattle`, executable and web clients         |

`src/gum/` contains optional Wattle source modules distributed with Wattle.
They are not loaded by default, and a project copies the modules it uses into
its own source tree. The one exception is `gum/args.wattle`, which the image
generator evaluates so that `cli-main` in `boot/boot.wattle` can parse the
`wattle` command line. See [`gum/README.md`](gum/README.md).

The REPL's `lineedit` module consists of `src/client/lineedit.zig` and the files
under `src/client/lineedit/`. It imports nothing from the runtime and performs
no terminal I/O. It takes terminal input bytes and returns display bytes.
The client, the `test/lineedit` step, the contract driver and
`res/tools/layout.zig` import it.

`src/client/terminal.zig` implements raw mode and terminal I/O for POSIX and the
Windows console. `src/client/prompt.zig` integrates the terminal and editor with
the runtime. Its `getline` uses the editor when standard input and standard
error are terminals, and the plain reader otherwise.

The line editor's classifier, `lineedit/highlight.zig`, assigns a display class
to each byte. It implements the grammar separately from `runtime/parser.zig`.
Both use the lexical tables in `src/lexicon.zig`, but independently implement
dispatch, `!` lookahead, quote sequences and prefix adjacency. Grammar changes
must be applied to both implementations. `test/highlight.zig` checks their
results against each other.

`-Dlineedit` selects the editor. It is enabled by default, disabled on wasm and
independent of `-Dev`. With the event loop enabled, the editor waits for input
through the loop so other fibers can run during editing. Without the loop,
input reads block. Windows always uses blocking reads because a completion port
cannot wait on a console handle. The Windows event loop does not run while a
line is open.

While a line is open, `runtime/io.zig`'s `divert` redirects every `write` and
`putChar` for standard output or standard error to the editor. The editor
writes the output above the input line and redraws the line below it. The
redirection is thread-local and ends when the line ends. Output goes directly
to the streams when no line is open or the editor is disabled.

`src/root.zig` is the runtime's module root. It specifies the files compiled for
each configuration and imports from `api/`, `host/` and `runtime/`.
`src/module.zig` is the native module package's root. Module authors import only
`wattle`. Zig restricts relative imports to the module root's directory, so both
roots are above the directories they import from. `src/lexicon.zig` defines the
source lexical tables in a separate module imported by the runtime and the line
editor.

`src/api/` contains the interface files for module authors: `abstract_type.zig`,
`abi.zig`, `constants.zig`, `fingerprint.zig`, `interface.zig`, `raise.zig` and
`repr.zig`. `src/host/` contains `host.zig` and `cabi.zig`.

The directory layout does not enforce import restrictions. Both package roots
are at `src/`, so relative imports can cross between directories.
`api/raise.zig`, for example, imports runtime files in a branch excluded from
native module builds. `res/examples/native-consumer` checks the separation by
consuming the package through a path dependency, as an external module would.
Compiler enforcement would require a separate `api` build module with a named
import of the runtime. The current build does not use that structure.

### Inside `src/runtime/`

Separate files define published types, nfunction families or modules, or
contain platform-specific implementations. Other code belongs in the file
already imported by its callers. Functions have one name and are not
re-exported through a facade. The file layout determines the namespace: `get`
in `value/tables.zig` is called as `tables.get`.

| directory        | contents                                            |
| ---------------- | --------------------------------------------------- |
| `runtime/`       | subsystems with no subdirectory                     |
| `value/`         | a file per Wattle value type                        |
| `value/helpers/` | operations on any value                             |
| `vm/`            | `entry`, `lifecycle`, `state`                       |
| `gc/`            | `mark`, `sweep`                                     |
| `compiler/`      | `specials`, `emit`, `optimize`, `regalloc`          |
| `bytecode/`      | `verify`, `disasm`                                  |
| `os/`            | the host interface                                  |
| `os/fs/`         | the file-system interface                           |
| `ev/`            | `backend`, `stream`, `channel`, `dispatch`, `locks` |
| `net/`           | the host declarations                               |
| `ffi/`           | `types`, `classify`, `marshal`, `call`              |
| `pp/`            | `format`, `pretty`                                  |

Paths below `runtime/` in the table are relative to that directory.

Files directly in `runtime/` implement the parser, PEG engine, marshaller,
argument and arity layers, environment and pretty-printer entry point. The
directory also contains `no_compiler`, the allocator (`gc.zig`), `capi.zig`,
`crypto`, `edn`, `io`, `json`, `math`, `scan` and `signal`.

`value/` implements arrays, buffers, strings, symbols, tuples, tables, fibers,
functions, abstracts, integer types, vectors, maps, sets and transients.
`value/helpers/` contains `wrap`, `access` and `order`.

In `vm/`, `entry.zig` defines the interpreter entry points. `lifecycle.zig`
implements initialisation and teardown. `state.zig` defines `Vm`, its storage
and its accessor. Files in `os/` and `os/fs/` separate platform-specific code.
`os/abi.zig` and `net/abi.zig` declare the subsystems' host interfaces in Zig.

The Windows process CPU clock may read zero. If `GetProcessTimes` fails,
`os.gettime` returns null and `os.gettimeAbi` returns -1. The failed call's
output fields are not read.

### Call frames

Each call frame occupies four `Value` slots below its stack base. Its
`StackFrame` fields are the function, program counter, captured environment,
previous frame index and a 32-bit flag word. In that word bit 0 marks a tail
call, bit 1 marks an entrance, bits 2 to 7 store the argument count saturated
at 63, bits 8 to 30 are reserved, and bit 31 marks an environment in the
marshalled form. The last bit is clear in a live frame. The clause prologue's
`jump_if_not_arity` reads the stored count; its verifier limits the compared
count to 32. The unmarshaller rejects a non-saturated count outside the
function's arity range.

## Module graph

`build.zig` creates the following modules. Each module can import only its
listed dependencies, so the compiler enforces the dependency direction:

```
config  ->  repr  ->  abi, constants;  host  ->  cabi  ->  root;  lexicon  ->  root
```

- `config` defines build settings as comptime values. Native module builds use
  a second copy with `native_module` set.

- `repr` defines the value representation and imports only `config`.
  Dependencies on allocation, tables, `Vm` or the collector would fail to
  compile.

- `abi` defines the types shared by the runtime and separately compiled native
  modules: the abstract-type vtable, registration and method rows, abstract
  head and its recovery offset, signal numbers, build configuration and
  capabilities. It imports only `repr`. `build.zig`'s `wattleModule` supplies
  this module to native module packages so both compilations use the same types.

- `constants` imports `config` and uses `repr` for the tag.

- `host` defines host-dependent types from `std`: `FILE`, the descriptor
  and the thread handle. It is a separate module because `cabi` also uses these
  types and cannot import a file from `root`. Wattle aggregate types are
  declared beside their operations: `tables.Table`, `fibers.Fiber`,
  `functions.FuncDef` and `ev_stream.Stream`.

- `cabi` declares external functions. It imports `config`, `host`, `repr` and
  `constants`.

- `options` defines `Selection` as comptime booleans. Only `root.zig` reads it.

- `lexicon` defines the source lexical tables: whitespace and symbol bytes,
  escapes, hex digits and the UTF-8 check. It imports nothing. Both `root` and
  the line editor import it; the editor cannot import runtime code. A
  compilation containing both uses one `lexicon` module because each file can
  belong to only one module per compilation.

- `root` contains the remaining runtime files, including `api/raise.zig`,
  `runtime/corefn.zig`, `os/abi.zig` and `net/abi.zig`.

`build.zig` compiles this graph for the runtime, the host bootstrap
generator, `test/contracts.zig`, `test/fuzz.zig`, the module-error fixtures and
`wattle-runtime-test` rooted at `root.zig`. Cross builds also compile it
for `zig build res/examples/native-executable`. That compilation produces a
host client with the target's features to generate the image. All compilations
use the same modules, so test roots use the runtime's types and constants.

Imported declarations are analysed within the same compilation, whether
imported from a module or a file. A subsystem can therefore use
`raise.Error!Value` with the `Error` declaration from `raise`.

Separately compiled objects link through symbols. Calls between those objects
use the C calling convention, which does not support Zig error unions. The
runtime uses a single compilation so internal calls can return error unions.

## Raising

Raises propagate through Zig error unions using ordinary function returns
rather than jumps. Raising records the signal in `Vm.pending_signal` and
returns `error.Signal`.  To establish a protected scope, call `signal.tryInit`
before the protected call and `signal.restore` afterwards. `signal.tryInit`
points `return_reg` at the scope's payload so the caller can catch the raise.

Every event-loop entry runs under a protected scope or terminates the process
on a raise. The source environment and Windows cancellation drain use
unprotected entries. If their loop raises, they write a diagnostic to host
standard error and terminate. A caller with a protected scope receives the
original signal and payload.

The caller must establish a protected scope before calling `ev.loop1`.
`ev.loop1` returns `error.Signal` to that scope, or terminates the process if
no scope exists. An embedder running individual turns can establish a scope,
so a missing scope is reported as a caller error.

The diagnostic identifies the dispatch in progress when the loop raised.
Every callback event that may raise uses `ev/dispatch.zig`'s `dispatch`.
Before calling the callback, `dispatch` records its pointer, event and operation
serial. After a successful call, it restores the previous record. On a raise,
the innermost dispatch record remains available for the diagnostic.

Failures outside callbacks have no dispatch record. These include expired
timeouts, supervisor deliveries and `checkToClose` calls after a callback
returns. A fiber resume that ends on a raise clears the record, preventing a
caught dispatch failure from being reported for a later failure in the same
turn. Callbacks are identified by address because operations store function
pointers, including native module pointers, and the runtime has no name table.

A raising function returns `raise.Error!T`, which is `error{Signal}!T`.
Nfunctions use `raise.NFunction`, which takes `[]Value` and returns
`raise.Error!Value`. Access through `argv[n]` is bounds-checked.

The runtime stores and calls `abi.NFunction` pointers with `callconv(.c)`.
These functions take `argc` and `argv` and return `abi.NResult`, containing a
value and a `raised` flag. `raise.stored` generates the wrapper at compile
time. `raise.call` calls it and returns `error.Signal` if `raised` is set.
Registration and method rows store the result of `raise.stored`, exposed to
module authors as `wattle.nfunction`.

Slices and error unions have no stable layout across compilations, so calls
into native module nfunctions use the C calling convention. Runtime nfunctions
use the same wrappers, avoiding a VM check for the nfunction's origin. Casting
an nfunction pointer into a slot without `raise.stored` compiles but crashes
when called.

An abstract type's raising callbacks use the same wrapper mechanism:
`get`, `put`, `next`, `length`, `call`, `tostring`, `marshal` and `unmarshal`.
These callbacks use `*T` for the abstract value and error unions for raises.
`module.define` generates `callconv(.c)` wrappers that report raises through a
`bool` or an `abi.NResult`, `abi.OptResult`, `abi.SizeResult` or
`abi.PtrResult`. The runtime checks the flag with `raise.unwrap` at each call.

Callers that can propagate errors use `try`. Callers that cannot propagate
errors convert them to reports using the following forms:

| form                     | what it does                                         |
| ------------------------ | ---------------------------------------------------- |
| `raise.toAbi(result)`    | the result, or a determinate zero if it raised       |
| `raise.report(Error)`    | report without a result                              |
| `raise.reportToAbi`      | report without a result at a `callconv(.c)` boundary |
| `raise.panicking(f).abi` | wrap a raising function as a C-ABI function          |

`raise.total(result, site)` aborts through `fatal` if the result is an error.
Use it for an unexpected raise that would leave the runtime inconsistent.

An unconsumed report causes an abort at the next protected scope. The message
identifies neither the cause nor the caller. `res/check/swallowed.wattle`
lists every raising function that reaches a report through a C-ABI function,
and prints "no raising caller reaches a report" on a clean tree. Run it for
every change to raising code.

## Indexed arguments

`vec` converts a set to a vector in iteration order. A fiber is not an
indexed value. Passing one to `vec`, splicing it or using it as the final
argument of `apply` raises an error without advancing the fiber.

For a fiber `f`, `(seq [x :in f] x)` collects the remaining values in an
array. The values are available for repeated use through that array.

## Binding documentation

A binding's entry table stores documentation under `:doc` and `:sigs`. `:doc`
contains the docstring prose. `:sigs` contains function signatures, one per
line, such as `(f a)\n(f a b)`. It is absent for bindings without signatures.
`defn` sets both from its arity clauses and docstring. `corefn.reg` sets them
from its `usage` and `doc` arguments. `doc` and the line editor's hint print
`:sigs` before `:doc`. `-Ddocstrings=false` omits both keys.

Each supported arity is documented as a separate signature. For example,
`os/date` has `(os/date)`, `(os/date time)` and `(os/date time local)`.

`doc` highlights argument names and references to other bindings in the
docstring prose. It displays argument names in yellow, matching whole words
against the names in `:sigs`. Those names are the tokens after the function
name on each line, excluding `&`-words and keywords. A docstring author can
reference other bindings by prefixing the binding name with `^`. The name is
printed in cyan without the `^`. With colour disabled, both appear as ordinary
text, with the `^` omitted. The line editor's hint also omits the `^` and does
not colour arguments.

## Boundaries

Native module calls, external declarations and host structures have separate
boundary checks.

### The module table

`api/interface.zig` defines `Runtime`, an `extern struct` of `callconv(.c)`
function pointers. Both the runtime and native modules compile this file.
`runtime/capi.zig` defines the functions and initialises the struct in
`table`.

`runtime/env.zig` passes the table's address to `_wattle_init`. The shim in
`module.zig` stores it in `interface.rt`, which module API calls use. Each
_crossing_ is a field of the table specifying a runtime function callable by a
native module. Its signature is declared once, and the compiler checks the
initialising function against that field.

Each field's type matches its function definition. `nfuns_ext`, `def` and
`buffer_push_bytes` take `abi.Env` or `abi.Render` and cast the parameter on
their first line. The entry points in `runtime/marsh.zig` similarly take
`abi.Marshal`.

`api/fingerprint.zig` hashes a description of every declaration the two
compilations must agree on. `runtime/env.zig`'s `native` refuses a module whose
fingerprint differs from the runtime's.

The description includes `api/fingerprint.zig`'s manually maintained
`semantic_revision`. Increment it when native interface semantics change
incompatibly without a change to the described types. Ordinary bug fixes and
internal changes do not require an increment. The revision changes the
fingerprint without changing `abi.BuildConfig` or the loader's comparison.
A revision change requires recompiling native modules.

The only exports in `src/` are `module.zig`'s pair of loader shims, which are
compiled into dynamically loaded modules.

### External declarations

`host/cabi.zig` contains the runtime's `extern` declarations for libc and the
host.

### Host structures

`os/abi.zig` and `net/abi.zig` declare their subsystems' host structures,
constants and functions under their C names in a `sys` namespace. They use
`std` declarations where the platform's value or layout is available, and
local declarations otherwise, as described in [Overview](#overview). Each
file is used by a single subsystem; host types do not cross subsystem
boundaries.

## Configuration

`build.zig` derives configuration from the `-D` options. `resolveConfig()`
returns `Config`, read by source files as `config.<name>`. `zigSelection()`
derives `Selection` from `Config`. Its booleans determine which files
`root.zig` compiles, through `options.<name>`. Both use a single expression per
setting, preventing inconsistent inclusion under `Config` and `Selection`.

`*prefix*` specifies the root for these directories: `<prefix>/lib/wattle/apps`
for installed applications, `<prefix>/bin` for programs and `<prefix>/share/man`
for man pages. The runtime starts without a prefix. `WATTLE_PREFIX` and
`--prefix` each set a single root directory; neither accepts a list. The flag
and dynamic binding use the name `prefix`. The environment variable adds the
project name as `WATTLE_PREFIX`.

With no prefix, the `apps` commands raise. The `deps` commands do not read the
prefix and run without one. With an empty prefix, set by
`--prefix ""`, the first `apps` command raises. Both error messages name
`WATTLE_PREFIX` and `--prefix`.

`wattle/libpath`, `wattle/binpath`, `wattle/manpath` and `wattle/srcpath` take
no arguments and return these derived directories: `<prefix>/lib/wattle`,
`<prefix>/bin`, `<prefix>/share/man` and `<prefix>/share/wattle`. They raise if
the prefix is nil or empty. They are functions because `*prefix*` can change
during execution.

The image contains no prefix. A binding cannot set the prefix to nil: a nil
entry in a fiber's environment causes a lookup in the root environment. Only a
runtime started without a prefix has a nil prefix.

Comptime-false branches are not analysed or type-checked. A build without the
event loop can therefore include `if (has_ev) ev.x()`. Changes to an unselected
platform branch require a build for that platform:

```sh
zig build -Dtarget=x86_64-linux-musl --cache-dir /tmp/xc -p /tmp/out
```

Checks must use the same configuration conditions as the code they check.
`res/check/gates.wattle --check` builds configurations and compares
their symbol tables against `res/check/gated.txt`. Reading `root.zig` alone
does not establish which files are compiled. Its comptime block does not list
every file, and declarations in its `pub const` block are analysed only when
used.

This analysis rule also determines which `test` blocks run. Tests in files
listed in the comptime block are compiled into `wattle-runtime-test`. Tests
in files imported only through the `pub const` block or another file's
container-level `const` are not collected. `os/fs/stat.zig` is listed in the
comptime block solely to include its tests.

## Module path

`:modpath` is a dynamic binding that holds a vector of directories. A bare
`(import name)` searches them in order. A relative import does not use it.
The prefix has no shared module directory, so installing software does not make
a module importable by another program. No environment variable or flag sets
`:modpath`.

The command sets `:modpath` before it loads any program. `wattle run` looks for
`info.edn` in the directory of the script: `foo/bar/baz.wattle` uses
`foo/bar/info.edn`, and `foo.wattle` uses `./info.edn`. It does not search the
parent directories. `wattle check` uses the directory of its script in the same
way. `wattle test` and `wattle build` take no script and look in the working
directory. `wattle test` runs each test file in its own process and sets
`:modpath` in that process. `wattle run` with no script, and `wattle check`
with the script on standard input, set no `:modpath`.

`:modpath` has two entries for the root of that project: `.wattle/` and
`zig-out/lib`. `.wattle/` is the directory for material that is not committed.
It holds a `.gitignore` that excludes its contents. `zig-out/lib` is where
`wattle build lib` writes native modules, so a module built in development is
importable at once. The entries are absolute paths, and no directory need
exist. An installed application has the same two entries for its application
directory.

`deps/` is not on `:modpath`. Vendored source is part of the source tree and is
imported by a relative path, as in `(import ./deps/gum/args)`. A bare import
names a lib that `info.edn` declares in `:libs`.

A bare import of a native module also finds a file whose name begins with `lib`,
because Zig names a shared library that way on most platforms: `(import greet)`
loads `greet.so` or `libgreet.so`, and the file without the prefix is used first
in a directory. Only a native module is found this way.

With no `info.edn`, `:modpath` is unset and nothing is printed at start. An
import that fails while `:modpath` is unset reports that there is no `info.edn`
beside the script. A script with no project is not warned about.

A compiled executable uses no module path. `wattle build exe` stores the
program and everything it imported in the executable and links its native
modules.

## Cryptographic functions

The `crypto/` functions are registered in every configuration by `env.zig`. Their
digests, keyed digests and streaming state are those of `std.crypto`, and
`runtime/crypto.zig` contains no cryptographic code.

An algorithm is the keyword `:sha256`, `:sha512` or `:blake3`. `crypto/hash`
takes an algorithm and a string or buffer and returns the digest as a string of
raw bytes: 32 bytes for `:sha256` and `:blake3`, and 64 for `:sha512`. A digest
is not hex text, and `string/format` with `%02x` spells its bytes.
`crypto/hasher` returns a hasher for an algorithm, `crypto/update!` adds bytes
to it and returns it, and `crypto/digest` returns the digest of the bytes added
so far without changing the hasher. A hasher cannot be marshalled.

`crypto/hmac` takes an algorithm, a key and a string or buffer. It accepts
`:sha256` and `:sha512` and raises for `:blake3`, whose keyed mode has a fixed
key length and is not HMAC. `crypto/equal?` compares two strings or buffers in
time that depends on their lengths and not on where they differ, and returns
false for different lengths. An argument that is not a string or buffer, or an
algorithm that is not one of these keywords, raises.

`test/suite-crypto.wattle` checks the functions against digests produced outside
the runtime: the published SHA-2 vectors, the cases of RFC 4231 and the test
vectors of BLAKE3, with a reference implementation of BLAKE3 for the longer
inputs.

## Versions

A build's _version label_ is printed by `wattle/version`, `--version` and the
REPL banner. Releases use their release number, such as `0.1.0`. Other builds
use `DEVEL-` followed by the abbreviated commit hash. The suffix `-dirty` is
appended when tracked files differ from that commit. Untracked files, including
`AGENTS.md` and `.agents/`, do not affect the label. Development builds have no
release number because the next number is chosen at release time from the
changes listed in `CHANGELOG.md`.

`res/repo/version.wattle` sets `build.zig`'s `version` to a release number or
`DEVEL`. For `DEVEL`, `versionLabel` runs `git describe` in the build root.
Without `.git`, as in a fetched package or the copy installed under
`share/wattle`, the label is `DEVEL` alone. The label is a `Config` field, so
changing the commit or tracked files' dirty status rebuilds the runtime and
image.

Zig caches the configuration from `build.zig`. It reruns `build.zig` when a
file or directory declared as an input changes. `git describe --dirty` depends
on every tracked file, so `versionLabel` disables configuration caching when
the build root contains `.git`. Every build then reruns `build.zig`. Without
`.git`, caching remains enabled, and the build checks of `src/` and `test/`
declare their inputs.

Version labels are used only in messages. Native module compatibility requires
equal configuration bits, Zig versions and `api` fingerprints.
`abi.BuildConfig` includes the label so an incompatibility error identifies
both builds. `build.zig.zon` requires a semantic version; its `.version` is the
most recent release number. For a release, `res/repo/version.wattle` sets that
number along with the version label. Static and shared library file names have
no version suffix.

## Applications and dependencies

A _project_ is a directory that holds an `info.edn`. An _application_ is a
program that a user runs by name, installed under the prefix. A _dependency_ is
software that a project requires. A dependency is vendored: its source is
copied into the project, and nothing is installed for other projects to import.
`wattle apps` manages applications and `wattle deps` manages the dependencies of
the current project. Functions that the commands call have the prefixes `app/`,
`dep/` and `build/`.

### Declarations

`info.edn` declares what a project builds in three vectors: `:exes`, the
programs, `:libs`, the libraries, and `:docs`, the documentation. Each entry
is a map with a `:type`:

| key | `:type` | other keys |
| --- | --- | --- |
| `:exes` | `:native`, `:source`, `:web` | `:name`, `:entry`; `:files` for `:source` |
| `:libs` | `:native`, `:source`, `:remote` | `:name`, `:for`; `:root` for `:native` and `:source`, `:url`, `:hash` and optionally `:ref` for `:remote` |
| `:docs` | `:man`, `:web` | `:files`, `:for` |

`build/artifacts` checks the three vectors and raises on the first problem,
naming the entry and the key. A name holds letters, digits, `_` and `-` and is
unique within its key, so an exe and a lib may share one. A doc has no name.
`:files` holds relative paths that stay inside the project, and so does the
`:root` of a `:source` lib, which is one path to a file or a directory and
which replaces `:files` there: a `:source` lib with `:files` raises an error
that names `:root`. The file names of
a `:man` doc end in a period and a digit from 1 to 9, the section. `:for` is a
vector of the names of exes of the same project, and a lib may not name a
`:web` exe. `:artifacts`, `:man` and an exe's `:libs` raise an error that
names what replaces each.

A lib or a doc is part of each exe that its `:for` names. A `:native` exe is
built with the `:native` libs that name it linked in. `wattle build lib`
places every lib on `:modpath`: it copies the `:root` of a `:source` lib to
`.wattle/<name>.wattle` if it is a file and its contents to `.wattle/<name>/`
if it is a directory, so that the bare import is the `:name`, builds a
`:native` lib into `zig-out/lib`, and fetches a `:remote` lib. `wattle build
exe` first places, in the same way, the `:source` libs and the `:remote` libs
that name a `:native` exe it builds. `wattle run` places none.
`wattle build web` copies the `:files` of each doc for a `:web` exe into the
directory of its output.

A `:remote` lib is fetched from `:url` with the code that `apps install` uses.
`:hash` is required and pins the lib. For a Git repository it is the commit
hash, 40 hexadecimal digits, or 64 for a SHA-256 repository. The fetch first
fetches that commit alone at depth 1, which a server that allows a fetch by hash
permits. Otherwise it clones the default branch, or the branch or tag in the
optional `:ref`, and checks out the commit. An error is raised if it is not
found. Only the clone uses `:ref`, which is needed when the default branch does
not reach the commit and otherwise labels it. For
a tarball, a `:url` that ends in `.tar` or `.tar.gz`, `:hash` is the `sha256:`
tree hash of its files as `:rev` records it, and `:ref` raises an error. When
`:hash` is missing the error prints the hash of the source that was fetched.
The source is kept in `.wattle/.remote/<name>` with a record of its `:url`,
`:hash`, revision and form, and is fetched again only when the `:url` or the
`:hash` changes. The `info.edn` of the source must declare a
lib of the same name as `:native` or `:source`, and the lib takes that form. A
source with no `info.edn` is vendored instead.

### Installing applications

`wattle apps install [source [ref]]` installs an application. `wattle apps
upgrade [name]` installs the recorded source again, `wattle apps remove name`
removes an application and `wattle apps list` lists the installed
applications. The _source_ argument specifies the location of an application
and is interpreted in this order:

- An existing directory is installed from its current contents.
- A name ending in `.tar` or `.tar.gz` specifies a tarball. `curl` downloads it
  and `tar` unpacks it.
- Any other name specifies a Git repository, copied with `git clone --depth 1`.

Without `source`, the command installs the current directory.

The `info.edn` of an application has a `:group`, a string. By convention it is
a reverse domain, such as `net.inqk`. Installing an application with no `:group`
raises an error that says `info.edn` needs one. `:group` and `:name` are each
one directory name, so neither may be empty, contain a path separator or be
`.` or `..`. A `:name` is unique across groups. Installing an application whose
name is installed in any group raises an error, so `apps upgrade` and `apps
remove` take the name alone.

An application is installed in `<prefix>/lib/wattle/apps/<group>/<name>/`. That
directory holds the manifest, a copy of `info.edn`, the hook script (copied as
`hooks.wattle` or `hooks/`) and, for a `:source` exe, the copied files and its
libs. Executables are installed in
`<prefix>/bin` and man pages in `<prefix>/share/man`. `import` does not search
the application directory.

Applications use either an installation script or declarative metadata. If
`hooks.wattle` or `hooks/init.wattle` exists, installation runs only that
script's hooks: `clean`, `build`, `install` and `check`. Removal runs its
`remove` hook. Otherwise, `info.edn` must declare `:exes`.

Install installs each `:native` and `:source` exe, with the libs and docs whose
`:for` names it. A `:native` exe is built by `wattle build exe` in the project
root, using the default release mode, `safe`, after its `:source` libs are
copied to `.wattle` there. The resulting `zig-out/bin/<name>` is installed in
`bin`. Applications requiring another mode must use a script. Each file of a
`:man` doc is installed in `share/man`, in the section that ends its name:
`man/predoc.1` is installed in `man1`.

A `:web` exe is not installed. A lib or a doc whose `:for` names no installed
exe is not installed, and a `:web` doc whose `:for` names one causes an error.
A `:remote` lib is fetched into the project with its tarball or clone under
`<prefix>/lib/wattle/.fetch`, and the manifest records the `:name`, `:url` and
`:rev` of each under `:libs`. An application without a script or `:exes` is
not installed.

`ref` specifies a Git branch or tag. It is accepted only for Git repositories;
using it with a directory or tarball raises an error. The source name is read
literally. A trailing `?query` is part of the name, so a URL ending in a query
is interpreted as a Git repository.

Downloaded sources are unpacked into a temporary directory under
`<prefix>/lib/wattle`. The directory is removed after installation, including
on failure. If the unpacked tree has a single top-level directory, that
directory becomes the project root. The manifest records the source, the `ref`
and the revision under `:rev`, but not the temporary path. `apps upgrade`
downloads the recorded source again, or installs from the recorded directory for
local sources, and records the revision of what it installed.

The revision is the commit hash that `git rev-parse HEAD` gives in the clone,
for a Git repository. For a tarball or a directory it is `sha256:` followed by
the SHA-256 of the files of the root in the byte order of their paths. For each
file the hash takes its path relative to the root, written with `/`, a zero byte
and the 32 byte SHA-256 digest of its contents. Permissions and times are not
part of it, and neither is an entry named `.git`, `zig-out`, `.zig-cache` or
`.wattle`, with everything under it. A symbolic link, or any entry that is
neither a file nor a directory, raises an error.

`curl`, `tar` and `git` are located through `PATH`. If a required tool is
missing, `apps install` names it in the error. A non-zero exit status also
raises an error. The message includes the tool's name and status, followed on
the next line by its standard error output.

Executable builds do not capture output, allowing immediate display and Zig's
terminal progress reporting. Their error messages identify `wattle build exe`
and its exit status. Application scripts run with the caller's privileges.
Application sources are not verified.

### Scripts

A `:source` exe is a program installed as source. It has a `:name`, an
`:entry`, the Wattle file that defines `main`, and `:files`, a required vector
of paths relative to the project root, which may not be absolute or contain
`..`. `wattle apps install` copies each path, recursively, into the application
directory. A directory is copied without any entry named `zig-out`,
`.zig-cache`, `.wattle` or `.git`. Install raises an error if the `:entry` is
not among the files, or if a path does not exist.

A `:source` lib for the exe is placed in `.wattle` in the application
directory by its `:root`, as `wattle build lib` places it. A `:native` lib for the exe is built with `wattle build lib` in the
project, and its shared library is copied to `zig-out/lib` in the application
directory, so its `:root` need not be among the `:files`. Install raises an
error if Zig is not on the `PATH`. `apps upgrade` builds the lib again, because
the loader refuses a module built with different configuration bits, a
different Zig version or a different `api` fingerprint.

`wattle run` finds the project beside the script, so in development the entry
file is at the project root. An installed script has no such limit.

For a `:source` exe, install writes `<prefix>/bin/<name>`, the binscript. It
begins with the line `#!/usr/bin/env wattle` and makes one call to `app/run`
with the group, the name and the entry path. `app/run` finds the application
directory from the `prefix` binding, sets `:modpath` to the two entries for
that directory, loads the entry file into an environment that holds the
arguments of the call, and calls `main` as `wattle run` does. `main` receives
the path of the binscript followed by the arguments. It raises an error that names
`WATTLE_PREFIX` if the prefix is not set. The binscript does not read
`info.edn`.

Running an installed script needs `wattle` on the `PATH` and the prefix set. A
`:native` exe contains the runtime, the program and its imports, and needs
neither. Windows has no shebang lines, so installing a `:source` exe on Windows
raises an error.

### Vendoring dependencies

`wattle deps vendor` reads `info.edn` in the current directory and copies each
entry of `:vendored` into the project. An entry is fetched by the same code as
`apps install`, so `:url` is a directory, a tarball or a Git repository and
`:ref` follows the rule for `ref`. `:prefix` and `:paths` are checked for every
entry before the first fetch, and a path that is absolute or has a `..`
component raises an error. An existing file at a destination is replaced.

The command needs no prefix and installs nothing. A tarball is unpacked and a
Git repository is cloned in `.wattle/fetch` in the project, which is removed
afterwards together with `.wattle` if that is then empty.

The command writes no record of the revision it copied, because the copy belongs
to the project and may be edited. Two entries may not have the same `:name`.
`info.edn` has no `:dependencies`, and the manifest of an installed application
records none.

### Image inputs

`wattle build exe` and `wattle build web` make each program's image with
`wattle build img --depfile`. The image is made again when a file read during
its compilation changes. These files are the source, each module that `import`
or `require` loaded, and each file that code run at compile time opened for
reading.

`build img --depfile path` sets `*files-read*` in the root environment to an
empty table while it loads the libraries and the source. Each module
environment has the root environment as its prototype, so the binding is
visible in every module. When `*files-read*` is bound to a table,
`file/open` puts in it the path of each file that it opens with a mode
beginning with `r`. After the image is written, `build img` writes `path` as a
Makefile rule. The image is the target, and each path in the table that is
still a file is a prerequisite, written as an absolute path. Zig reads the rule
after the step runs and runs the step again when a prerequisite changes.

A Zig dependency file lists files and not directories. A file added to a
directory that the compilation listed does not cause the image to be made
again.

The image is made again only when one of these files or the version label below
changes. An environment variable read at compile time is not an input of the
image, and a change to one does not cause the image to be made again.

### Program versions

The optional `:version` of `info.edn` is a string. `wattle build exe` and
`wattle build web` exit with an error if it is not, and otherwise derive a
version label from it in the form of the runtime's own label:

- With no `:version`, there is no label.
- A `:version` other than `DEVEL` is the label.
- For `DEVEL`, the commands run `git describe --always --dirty --abbrev=7
  --match=NONE` in the project directory. The label is `DEVEL-` followed by
  the output, such as `DEVEL-1a2b3c4-dirty`. Untracked files do not affect
  it. Without Git, or outside a repository, the label is `DEVEL`.

The commands pass the label to `wattle build img --build-version label`.
`build img` sets `*build-version*` in the root environment to the label while
it loads the libraries and the source, as it sets `*files-read*`. Code run at
compile time reads the label with `(dyn *build-version*)`. Without the option,
the binding is nil. The label is an argument of the image step, so Zig makes
the image again when the label changes.

## Build steps

Run a step with `zig build <step>`. The default step is `install`, so
`zig build` builds and installs the static and shared libraries and client.
No header is installed.

| step            | what it runs                                         |
| --------------- | ---------------------------------------------------- |
| `install`       | libraries, client, man page                          |
| `fuzz`          | each fuzz target once over its corpus                |
| `image`         | core image generation as `<prefix>/wattle-image.bin` |
| `run`           | the client                                           |
| `module-errors` | compilation failures for invalid native modules      |

The `test` step runs all steps under `test/`:

| step              | what it runs                               |
| ----------------- | ------------------------------------------ |
| `test`            | the full test run described below          |
| `test/contracts`  | contracts in a second runtime compilation  |
| `test/subsystems` | an alias of `test/contracts`               |
| `test/runtime`    | in-file `test` blocks rooted at `root.zig` |
| `test/lineedit`   | the line editor's in-file `test` blocks    |

Example build steps are under `res/examples/`:

| step                             | what it builds                                                       |
| -------------------------------- | -------------------------------------------------------------------- |
| `examples`                       | all examples below                                                   |
| `res/examples/native-executable` | `res/examples/native-executable` as `<prefix>/bin/native-executable` |
| `res/examples/native-consumer`   | `res/examples/native-consumer`, a consumer outside the tree          |
| `res/examples/web-repl`          | `res/examples/web-repl`, a WASI reactor, as `<prefix>/web-repl/`     |

`zig build test` runs the contracts, both sets of in-file `test` blocks, fuzz
corpora, module-error fixtures, CLI checks and suites. Native builds also
run `native-executable`.

`test/runtime` and `test/lineedit` each print `All N tests passed.` Add
`--fuzz` to `zig build fuzz` for a fuzzing campaign. `native-executable` builds
`res/examples/native-executable/main.wattle` with `res/examples/native-events`
linked in.

`-Dinstall-tests=true` installs the contract driver on every target except wasm,
where the installed driver could not be run. The driver accepts a contract name
or no argument to run all contracts in a single process. The no-argument run
checks repeated runtime initialisation and teardown. It also checks for failures
in contracts outside the intended scope of a change. Run it without arguments
before accepting a change.

`build.zig` rejects these source conditions: an unlisted `test/*.zig` file and
an unused file-scope `const`. Test files must be listed in `test/contracts.zig`
or exempted in `checkContractsListed`'s `exempt` list.

## Extensions

Adding a subsystem, contract or native module crossing requires the following
source and build changes.

### Subsystems

Write `src/runtime/<name>.zig`, or add a file to the subsystem family's existing
directory. Add a `Selection` field and set it in `zigSelection` using the
required feature flags. List the file in `root.zig`'s comptime block under that
condition.

A subsystem used only by another subsystem is imported by that subsystem and
omitted from the root. If the new subsystem has `test` blocks, list it in the
root as well, as described in [Configuration](#configuration). Native module
crossings are declared in `runtime/capi.zig` and `api/interface.zig` only.

### Contracts

Write `test/<name>.zig` with `pub fn run() void`. List it in
`test/contracts.zig` under the same `options` condition used by `build.zig` for
the code under test. Both must be compiled under the same configurations.
The build fails until the contract is listed.

Derive the contract's expected results independently of the implementation.
Testing new code only against results derived from that code cannot establish
correctness. For numeric operations or large input spaces, add a differential
corpus.

### Crossings

Append a field with the exact signature to `api/interface.zig`'s `Runtime`.
Do not insert it among existing fields. Initialise it in `runtime/capi.zig`'s
`table` with an entry point from that file or a subsystem's C-ABI shim. The
compiler checks that the field and function types match. Add the module API
wrapper to `module.zig`.

## Reduced builds

`zig build test` passes with each of these feature flags disabled individually:
`-Dint-types=false`, `-Dassembler=false`, `-Dpeg=false`, `-Dnet=false`,
`-Dev=false`, `-Dprocesses=false`, `-Dffi=false`, `-Ddocstrings=false`,
`-Dsourcemaps=false`, `-Dumask=false`, `-Drealpath=false`, `-Dcryptorand=false`
and `-Ddynamic-modules=false`.

Suites must distinguish omitted bindings from bindings that raise when called.
Using the wrong guard can leave tests unexecuted without reporting an error.

An omitted binding causes a compile error at its use site. It does not resolve
to nil at run time, so `(when-let [x maybe/missing] ...)` cannot guard it.
Use `compwhen`, which resolves at compile time.

A binding that remains defined but raises when called requires a runtime
`when`. `os/realpath`, `os/cryptorand` and `ffi/native` are registered under all
build configurations; only their implementations fail. An expression such as
`compwhen (dyn 'os/realpath)` finds the binding and compiles the guarded code
even when the operation is unavailable.

Guard the regions that require a feature. Skipping a suite reports `0 of 0`,
which appears to be a pass. `suite-ev.wattle` guards network and subprocess
regions separately, allowing channel, fiber and deadline tests to run in both
reduced configurations.

If every test requires the feature, exit immediately after `start-suite`:

```wattle
(compwhen (not (dyn 'some/binding)) (end-suite) (os/exit 0))
```

Wattle compiles and runs each top-level form before compiling the next, so this
exit prevents compilation of the remaining forms.

`-Dreduced-os=true` registers only `os/exit`, `os/which`, `os/arch` and
`os/compiler`. A suite that requires other `os/` bindings throughout is marked
`needs_os` in `build.zig` and is not scheduled in that configuration. A suite
that requires an `os/` binding in a single region uses `compwhen` around that
region. `suite-pp.wattle`, for example, guards `os/setenv` this way.

## Image-only builds

`src/client/web.zig` is the web reactor's root. `src/client/web/wasi.js`
provides its WASI implementation in JavaScript. Both are under `src/` so
packages depending on Wattle can use them.

The public build entry point, `wattleWeb` in `build.zig`, takes a dependency
instantiated for the build machine, a name and a source file. It builds the
reactor for wasm32-wasi using the image-only configuration below. The
dependency's `wattle` client generates the image.

`wattleWeb` then runs `client/web/pack.zig` on the build machine. The packer
copies the runtime, image and `wasi.js` into a directory. Their file names use
a shared hash of their contents. It also writes a loader module referencing
those files. `wattleWeb` returns the directory as a `Web`.

The reactor's `wattle_web_run_image` takes arguments in a buffer of
NUL-terminated strings. `wasi.js` provides standard input. Before each call,
`web.zig` clears the C stream's end-of-file state and buffered input so an
existing instance can read new input.

`wattle build web` generates a `build.zig` that calls `wattleWeb` for each
`:web` artifact in `info.edn`. It disables `docstrings` and `sourcemaps` in the
host dependency to omit both from the program's image.

`-Dwasm-image=true` applies only to `zig build res/examples/web-repl`. It
excludes `runtime/compiler.zig`, `runtime/compiler/` and `runtime/parser.zig`
from the web reactor, and sets `-Ddocstrings=false` and `-Dsourcemaps=false`.
The reactor exports `wattle_web_run_image` in place of `wattle_web_eval`. Like
`wattle -i`, it unmarshals an image produced by `make-image` and calls the
image's `main`. The step installs the binary and `wasi.js`. It omits the page
because the page submits source for evaluation.

The image generator includes the compiler to compile `boot.wattle`.
`bootConfig` enables `Config.compiler`, so the core image includes every
binding, including compiler-dependent bindings. The image-only runtime has no
implementation of `compile` or the `parser/` functions.
`runtime/no_compiler.zig` registers stubs for those names, allowing the image
to unmarshal. Calling a stub raises an error. Functions built on those
bindings, including `eval`, `run-context` and `parse`, remain in the image and
raise when called. `env.zig`'s `dobytesImpl` prints the same error message and
returns the compile-error flag.

The contract driver and suites compile and run source. They cannot run with
`Config.compiler` disabled.

## Cross-platform constraints

Builds for the development host alone do not check the following constraints.

- The runtime object must be position independent. Both static and shared
  libraries link it, and ELF shared objects require PIC. `makeRuntimeGraph`
  sets `.pic = true`. Mach-O is always position independent, so omitting the
  setting fails only on Linux. It produces tens of thousands of relocation
  errors without identifying the missing setting.

- The bootstrap uses a baseline CPU. `boot_host` preserves the host's
  architecture, OS and ABI but sets `cpu_model = .baseline`. Native CPU
  detection would make image generation depend on the build machine. An
  emulated or unusual host can report a model rejected by the code generator.
  The image generator must run on the build machine, including during cross
  builds.

- `-Dinstall-tests=true` installs the contract and fuzz drivers, runtime-test
  executable, line-editor tools, native-module fixtures and module-load
  fixtures under `<prefix>/test`. These installed programs are used to test
  cross builds. `zig build test` runs the programs it builds and cannot run
  binaries for another target.

- On Windows, `os/execute` and `os/spawn` pass child processes a copy of a
  stream handle from `os/open`. `os/open` uses `FILE_FLAG_OVERLAPPED`, but a
  child's C runtime writes to standard streams without an `OVERLAPPED`
  structure. Such writes fail on character devices such as `NUL`.
  `spawnWindows` reopens character devices without the flag and duplicates
  other handles. It makes the copy inheritable and closes it after
  `CreateProcessA`. The original stream handle is unchanged. `core/file`
  handles and pipes created by `:pipe` are passed directly.

- On Windows, `os/execute` and `os/spawn` join their arguments into one command
  line, which the child splits again. An empty argument is written as `""`, so
  the child receives it as it does on other systems.

A musl build links dynamically by default and can load native modules on a
machine with the musl loader. CI uses `-Dlinkage=static` for musl, whose static
`dlopen` always fails. The musl CI jobs therefore omit the native-module test.

Emulated x86-64 cannot run NaN-boxed builds. The representation packs pointers
into doubles and depends on an address-space assumption that QEMU does not
honour. Use `-Dnanbox=false` under emulation.
