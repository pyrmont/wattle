# native-pkg

A project whose native library imports a module from a Zig package. It has
no `build.zig`: `wattle build` writes one from `info.edn`.

    zig build res/examples/native-pkg       # from the repository root
    wattle build exe                        # from this directory

`info.edn` declares the package `shout` under `:pkgs`, by `:path`, with
`:args {:exclaim true}`. The `:native` lib `loud` imports its module `shout`
with `:imports`. A package fetched from a URL has `:url` and `:hash` in place
of `:path`. A build of a package with a `:url` and no `:hash` prints the hash
of the fetched package and fails.

`shout/` is the package: a `build.zig` that exposes the module `shout` and
takes the build option `exclaim`, and `shout.zig`, whose greeting ends in `!`
when that option is true. `loud.zig` defines `(loud/greet)`, which returns
that greeting. `main.wattle` is the program inside the executable `shouter`
and prints it. `load.wattle` imports the library that `wattle build lib`
places in `zig-out/lib` and prints the same greeting.

The step at the repository root builds the library with `wattle build lib`
and runs `load.wattle`, builds `shouter` with `wattle build exe` and runs it, and then
builds `shouter` for a musl target other than the host, which compiles the
package for both machines and links it statically. Each run prints `hello!`.
