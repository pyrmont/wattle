//! The module of the `shout` package.

const options = @import("options");

/// Returns `hello!` when the package is built with `-Dexclaim=true` and
/// `hello` otherwise.
pub fn greeting() []const u8 {
    return if (options.exclaim) "hello!" else "hello";
}
