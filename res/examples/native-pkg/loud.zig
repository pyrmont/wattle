//! A native module that imports a module from a Zig package.
//!
//! `info.edn` declares the package `shout`, a directory beside this file, and
//! the import of its module. `wattle build lib` builds this file as a shared
//! library and `wattle build exe` links it into `shouter`.

const wattle = @import("wattle");
const shout = @import("shout");

/// Returns the greeting of `shout`. Implements `(loud/greet)`.
///
/// `argv` is empty, because this nfunction takes no arguments.
///
/// This function raises if the arity is wrong.
fn greet(argv: []wattle.Value) wattle.Error!wattle.Value {
    try wattle.fixarity(argv, 0);
    return wattle.string(shout.greeting());
}

/// Defines the module's one nfunction.
///
/// This function cannot raise.
fn defs(env: *wattle.Env) wattle.Error!void {
    wattle.nfuns(env, "loud", &.{
        wattle.reg("greet", &greet, "(loud/greet)", "Returns the greeting of the shout package."),
    });
}

comptime {
    wattle.entry(defs);
}
