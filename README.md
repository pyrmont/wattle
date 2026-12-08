# Wattle

[![Latest Release][release-icon]][release-page]
[![Test Status][icon]][status]

[release-icon]: https://img.shields.io/github/v/release/pyrmont/wattle
[release-page]: https://github.com/pyrmont/wattle/releases/latest
[icon]: https://github.com/pyrmont/wattle/actions/workflows/test.yml/badge.svg
[status]: https://github.com/pyrmont/wattle/actions?query=workflow%3ATest

**Wattle** is a Lisp-like programming language. It reimplements in [Zig][] the
virtual machine, compiler and core library from [Janet][] with a syntax
inspired by [Clojure][].

> [!WARNING]
> Wattle is experimental. It was written primarily using LLM-based coding
> agents.

Wattle is intended to be used for the easy distribution of programs. Standalone
executables, wasm files or custom builds are simple to create with Wattle.

## Language features

- Core library of functions and macros
- Parsing expression grammar (PEG) engine
- Macros and compile-time computation
- First-class closures
- Built-in socket networking, threading, subprocesses and file system functions
- Per-thread event loop for efficient IO (epoll/IOCP/kqueue)
- First-class green threads (continuations) as well as OS threads
- Erlang-style supervision trees that integrate with the event loop
- Mutable and immutable indexed sequences (array/vector)
- Mutable and immutable key-value sequences (table/map)
- Mutable and immutable byte sequences (buffer/string)
- Garbage collection
- Tail recursion
- Native modules written in Zig and loaded dynamically
- Built-in C FFI for calling C ABI-compatible shared libraries
- REPL development with debugger and inspectable runtime

## Syntax

Wattle has a syntax inspired by Clojure's:

| source      | value                   | source        | value                |
| ----------- | ----------------------- | ------------- | -------------------- |
| `(f x)`     | tuple, the call form    | `#{a b}`      | set                  |
| `[a b]`     | vector                  | `![a b]`      | array                |
| `{:a 1}`    | map                     | `!{:a 1}`     | table                |
| `"ab"`      | string                  | `!"ab"`       | buffer               |
| `"""ab"""`  | string, raw             | `!"""ab"""`   | buffer, raw          |
| `'x`        | quote                   | `~x`          | unquote              |
| `` `x ``    | quasiquote              | `\|x`         | splice               |
| `:ab`       | keyword                 | `#(+ $ 1)`    | short function       |
| `;`         | comment                 |               |                      |

## Example

```clojure
(def langs [{:name "Janet" :host "C"}
            {:name "Clojure" :host "Java"}])

(defn describe [{name :name host :host}]
  (string name " is implemented in " host))

; conj returns a new vector and leaves langs unchanged
(def more (conj langs {:name "Wattle" :host "Zig"}))

(each lang more
  (print (describe lang)))
```

```
Janet is implemented in C
Clojure is implemented in Java
Wattle is implemented in Zig
```

The [`res/examples/`](res/examples/) directory has more programs, including a
[Game of Life](res/examples/life.wattle), a
[TCP server](res/examples/tcpserver.wattle) and
[calls through the FFI](res/examples/ffi/).

## Installing

### Pre-built releases

Each [release][releases] has an archive for macOS on aarch64, Linux on x86-64
and aarch64, and Windows on x86-64. An archive is an installation prefix, with
the `wattle` executable under `bin/`. [CHANGELOG.md](CHANGELOG.md) lists the
changes in each release.

### Building from source

Wattle is built with [Zig][]. The version is pinned in `.zigversion` and is
currently **0.17.1**.

```sh
git clone https://github.com/pyrmont/wattle
cd wattle
zig build              # the executable and the libraries
zig build test         # the contracts and the test suites
zig build run          # a REPL
```

Artifacts are installed under `zig-out`: the executable in `zig-out/bin` and
the static and shared libraries in `zig-out/lib`. **No header is installed** —
see "Extending" below. To try out the language, run `zig-out/bin/wattle` where
it is.

A build from the repository between releases reports its version as `DEVEL`
and the abbreviated hash of its commit, such as `DEVEL-3c31337`, with `-dirty`
appended when a tracked file has uncommitted changes.

#### Supported platforms

| platform         | state                                                          |
| ---------------- | -------------------------------------------------------------- |
| macOS arm64      | built and fully tested                                         |
| macOS x86-64     | compiles only; not executed since the Intel runner was dropped |
| Linux, musl      | built and fully tested; dynamic by default, needs musl loader  |
| Linux, glibc     | built and fully tested                                         |
| Windows          | built and fully tested                                         |
| wasm32-wasi      | built and fully tested under wasmtime, without the event loop  |
| 32-bit (riscv32) | built and tested under QEMU, without the FFI                   |

#### Compilation options

Use `zig build --help` to see full list of feature flags. To give you a sense,
the Wattle runtime can be built without the event loop, networking, the PEG
engine, the assembler, the FFI, integer types, dynamic modules or docstrings.

```sh
zig build -Doptimize=ReleaseFast          # an optimized build
zig build -Dtarget=aarch64-linux-musl     # cross-compile
zig build -Dtarget=wasm32-wasi            # a WASI command-line build
```

Cross-compilation needs no extra toolchain: Zig ships the C headers and linkers
for every supported target.

#### musl builds

A [musl][] build is dynamically linked and loads native modules, and needs the
musl loader (`/lib/ld-musl-<arch>.so.1`, standard on Alpine and installed on
Debian and Ubuntu by the `musl` package) on the machine that runs it.
`-Dlinkage=static` builds a self-contained executable instead. A static musl
executable loads no native module at run time, so that build turns dynamic
modules off, and `-Ddynamic-modules=true` with it is a build error. A native is
then linked in at build time with `wattleExecutable`; see "Custom builds" below.

#### WASI builds

The WASI build needs no other flag: the target turns off the event loop, the
FFI, networking, processes and dynamic modules, and builds single-threaded.
Run it under any WASI host:

```sh
wasmtime run --dir . zig-out/bin/wattle.wasm
```

A WASI program sees only the directories which are mapped in, so a script and
everything it reads have to be in this tree. A plain build has no default
`prefix`. A script imports vendored modules by a relative path, and
`wattle run` finds the libs of a project through the `info.edn` beside the
script, so neither needs a prefix:

```sh
wasmtime run --dir . zig-out/bin/wattle.wasm script.wattle
```

## Using

Running `wattle -h` outputs the following:

```
The Wattle programming language.

Options:

 -c, --color            Enable ANSI color output.
 -C, --no-color         Disable ANSI color output.
 -p, --prefix <path>    Set the prefix, the root that lib/wattle, bin and share/man derive from.
 -v, --version          Print the version string and exit.
 -h, --help             Print this usage summary and exit.

Subcommands:

 a, apps     Manage installed applications.
 b, build    Build an artifact from source.
 c, check    Compile a script without running it and report every error.
 d, deps     Manage the dependencies of the current project.
 g, gum      Copy Gum modules into a project, or list them.
 r, run      Run a script, evaluate code or start the REPL.
 t, test     Run the test files in ./test, each in its own process.

Without a subcommand, 'run' is assumed.
```

A REPL is launched when the binary is invoked with no arguments.

```
$ wattle
Wattle 0.5.1 macos/aarch64/zig - '(doc)' for help
repl:1:> (+ 1 2 3)
6
repl:2:> (print "Hello, World!")
Hello, World!
nil
repl:3:> (os/exit)
$
```

Individual scripts can be run with `wattle program.wattle`.

## Extending

Wattle can be extended with _native modules_ written in Zig. `src/module.zig`
describes the interface and
[`res/examples/native-abstract/`](res/examples/native-abstract/) is a worked
example.

A module records the interface it was built against as a fingerprint, and the
loader refuses a module if its fingerprint does not match the runtime's. The
fingerprint is independent of Wattle's version, so a module built against one
release loads into another if the interface is the same.

## Distributing

A central use case of Wattle is the easy distribution of programs. Powerful
programs can be built using `wattle build` and an `info.edn`. The
`wattle-build.1` man page has the details.

### Standalone executables

`wattle build exe` builds and links the Wattle runtime, the program and the
native modules declared for it into a standalone executable:

```clojure
{:name "hello"
 :url "https://example.org/hello"
 :exes [{:type :native :name "hello" :entry "main.wattle"}]
 :libs [{:type :native :name "greet" :root "greet.zig" :for ["hello"]}]}
```

```sh
wattle build exe --release small
```

[`res/examples/native-consumer/`](res/examples/native-consumer/) is a worked
example. A standalone executable can be cross-compiled by the Zig compiler for
other architectures.

### Wasm binaries

`wattle build web` builds a program for a browser. It writes the runtime as a
`.wasm` file, the program as an image and a JavaScript module that exports
`load`, which returns an object with a `run({ args, stdin })` method:

```clojure
{:exes [{:type :web :name "hello" :entry "main.wattle"}]}
```

[`res/examples/web-greeter/`](res/examples/web-greeter/),
[`res/examples/web-counter/`](res/examples/web-counter/) and
[`res/examples/web-errors/`](res/examples/web-errors/) are worked examples.

`zig build res/examples/web-repl` builds
[`res/examples/web-repl/`](res/examples/web-repl/), Wattle in a web page: the
runtime as a WASI reactor, with the page and its JavaScript host, into
`zig-out/web-repl`.

### Custom builds

A project that needs other Zig packages or its own build options can write a
`build.zig` that calls the `wattleExecutable` function of the `wattle`
dependency, or `wattleWeb` for a web program.
[`res/examples/native-consumer/build.zig`](res/examples/native-consumer/build.zig)
is a worked example, and `zig build res/examples/native-executable` builds
[`res/examples/native-executable/`](res/examples/native-executable/), which
links in [`res/examples/native-events/`](res/examples/native-events/).

## Documentation

Each Wattle release includes a binary, `wattle`, that can be used to run
programs written in Wattle as well as build compiled programs.

The documentation for the latest release is on the [Wattle website][website].
It covers the `wattle` command, each of its subcommands and an overview of the
language.

The same content is in the man pages included with each release. `wattle` is
documented in the `wattle.1` man page, and each subcommand is documented with a
page of its own (e.g. `wattle-build.1`). The overview of the language is in the
`wattle.7` man page. All man pages are generated from [Predoc][] files that are
included in `man/man1/` and `man/man7/`. The files are installed to
`<prefix>/share/man`.

Documentation about bindings is available in the REPL. Use the `(doc
symbol-name)` macro to get API documentation for symbols in the core library.

At the REPL

```clojure
(doc apply)
```

shows documentation for the `apply` function.

To get a list of all bindings in the default environment, use the
`(all-bindings)` function. You can also use the `(doc)` macro with no arguments
if you are in the REPL to show bound symbols.

## Miscellaney

### Gum

Gum is a collection of optional Wattle source modules that is included in the
`src/gum/` directory. `zig build` copies them to
`<prefix>/share/wattle/src/gum/`. A project copies the modules it uses into its
own source tree and imports them by relative path. `wattle gum` with no
arguments lists the modules. See [`src/gum/README.md`](src/gum/README.md) for
each module's origin and use.

### Editors

`res/editor/` holds support for reading and writing `.wattle` source. `zig
build` does not build it.

- [`res/editor/tree-sitter/`](res/editor/tree-sitter/README.md) is a
  Tree-sitter grammar with highlight and fold queries. An editor that loads
  Tree-sitter grammars can use it.
- [`res/editor/nvim/`](res/editor/nvim/README.md) is a Neovim runtime path. It
  sets the filetype, the comment string and Lisp indenting, and starts
  Tree-sitter with the grammar above. It also has the settings that vim-sexp
  needs to move by Wattle's delimiters.
- [`res/editor/textmate/`](res/editor/textmate/README.md) is a TextMate
  grammar with the scope name `source.wattle`. An editor or highlighter that
  loads TextMate grammars can use it.

Where there is no Wattle support, a Clojure mode is the closest fit for
`.wattle` source. Any editor with Zig support will do for runtime development.

## License

Wattle is licensed under the MIT License. See [LICENSE](LICENSE) for more
details.

[Clojure]: https://clojure.org
[Janet]: https://janet-lang.org
[musl]: https://musl.libc.org
[Predoc]: https://pyrmont.github.io/predoc
[releases]: https://github.com/pyrmont/wattle/releases
[website]: https://pyrmont.github.io/wattle
[Zig]: https://ziglang.org
