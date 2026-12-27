const std = @import("std");

/// Wattle's version: the number of a release, or `DEVEL` between releases.
///
/// `res/repo/version.wattle` sets this line. `versionLabel` derives the label a
/// build reports from it, and `Config.version` is that label: `env.zig`
/// publishes it as `wattle/version` and `fingerprint.zig` reports it to a
/// module loader.
const version = "DEVEL";
const build_name = "zig";

/// The Janet suites, and the configuration each one needs.
///
/// **A suite whose subject or whose fixtures a configuration does not compile
/// is not scheduled**, which is `test/contracts.zig`'s rule for contracts
/// applied to the other half of the test surface. A Janet file resolves its
/// bindings at *compile* time, so a suite naming a binding the build did not
/// register does not skip a case -- it refuses to load, and the whole suite is
/// lost with it.
///
/// `-Dreduced-os=true` registers four `os` bindings and no more. Ten suites
/// reach past them: `suite-os` tests the OS library, and the other nine use
/// the filesystem, the environment or a subprocess. The other 36 suites run
/// under this configuration. `needs_processes` marks a suite that also needs
/// the process subsystem: `suite-gum-copy`, `suite-serve` and `suite-test`.
///
/// `pty` is not a condition. It passes the suite the path of `wattle-pty`,
/// the pseudo-terminal harness, as its argument, where the target has the
/// harness and the client has the line editor. The suite guards the cases
/// that need the harness on the argument.
const Suite = struct {
    path: []const u8,
    needs_os: bool = false,
    needs_processes: bool = false,
    pty: bool = false,
};

const test_suites = &[_]Suite{
    .{ .path = "test/suite-array.wattle" },
    .{ .path = "test/suite-artifacts.wattle" },
    .{ .path = "test/suite-asm.wattle" },
    .{ .path = "test/suite-base64.wattle" },
    .{ .path = "test/suite-boot.wattle" },
    .{ .path = "test/suite-buffer.wattle" },
    .{ .path = "test/suite-apps.wattle", .needs_os = true },
    .{ .path = "test/suite-capi.wattle" },
    .{ .path = "test/suite-nfuns.wattle" },
    .{ .path = "test/suite-compile.wattle" },
    .{ .path = "test/suite-corelib.wattle" },
    .{ .path = "test/suite-crypto.wattle" },
    .{ .path = "test/suite-debug.wattle" },
    .{ .path = "test/suite-edn.wattle" },
    .{ .path = "test/suite-ev.wattle", .needs_os = true },
    .{ .path = "test/suite-ev2.wattle", .needs_os = true },
    .{ .path = "test/suite-ffi.wattle" },
    .{ .path = "test/suite-gum.wattle" },
    .{ .path = "test/suite-gum-copy.wattle", .needs_os = true, .needs_processes = true },
    .{ .path = "test/suite-gumtest.wattle" },
    .{ .path = "test/suite-inttypes.wattle" },
    .{ .path = "test/suite-io.wattle", .needs_os = true },
    .{ .path = "test/suite-json.wattle" },
    .{ .path = "test/suite-lineedit.wattle", .needs_os = true, .pty = true },
    .{ .path = "test/suite-map.wattle" },
    .{ .path = "test/suite-map-literal.wattle" },
    .{ .path = "test/suite-marsh.wattle" },
    .{ .path = "test/suite-math.wattle" },
    .{ .path = "test/suite-net.wattle", .needs_os = true },
    .{ .path = "test/suite-os.wattle", .needs_os = true },
    .{ .path = "test/suite-parse.wattle" },
    .{ .path = "test/suite-peg.wattle" },
    .{ .path = "test/suite-pp.wattle" },
    .{ .path = "test/suite-serve.wattle", .needs_os = true, .needs_processes = true },
    .{ .path = "test/suite-snip.wattle" },
    .{ .path = "test/suite-specials.wattle" },
    .{ .path = "test/suite-string.wattle" },
    .{ .path = "test/suite-strtod.wattle" },
    .{ .path = "test/suite-symcache.wattle" },
    .{ .path = "test/suite-table.wattle" },
    .{ .path = "test/suite-test.wattle", .needs_os = true, .needs_processes = true },
    .{ .path = "test/suite-tuple.wattle" },
    .{ .path = "test/suite-unknown.wattle" },
    .{ .path = "test/suite-value.wattle" },
    .{ .path = "test/suite-vector.wattle" },
    .{ .path = "test/suite-vm.wattle" },
    .{ .path = "test/suite-zig-interop.wattle" },
    .{ .path = "test/regalloc-bytecode.wattle" },
};

// **This file compiles no C and holds no C flags.** Neither `src/` nor `test/`
// contains a `.c` or a `.h`. What remains of C is libc itself, which is
// deliberate: "no C in the tree" and "no libc" are different claims, and only
// the first is a goal.

const BuildOptions = struct {
    install_tests: bool,
    sanitize_thread: bool,
    single_threaded: bool,
    omit_frame_pointer: ?bool,
    /// Whether the client executable omits debug information and the static
    /// symbol table. The dynamic symbol table stays, so a native module still
    /// resolves into the client.
    strip: bool,
    nanbox: ?bool,
    nanbox_pointer_shift: ?i32,
    /// Null takes `staticExecutable`'s answer: off for a static executable,
    /// on otherwise.
    dynamic_modules: ?bool,
    /// Null is dynamic. `executableLinkage` resolves it per target.
    linkage: ?std.lang.LinkMode,
    docstrings: bool,
    sourcemaps: bool,
    /// Whether the runtime has the parser and the compiler. No `-D` flag sets
    /// it: `-Dwasm-image` clears it for the `res/examples/web-repl` build
    /// alone.
    compiler: bool = true,
    /// `-Dwasm-image`: build `res/examples/web-repl` as a runtime that loads an
    /// image and has no parser, compiler, docstrings or source maps.
    wasm_image: bool,
    reduced_os: bool,
    assembler: bool,
    peg: bool,
    int_types: bool,
    prf: bool,
    net: bool,
    ipv6: bool,
    ev: bool,
    processes: bool,
    umask: bool,
    realpath: bool,
    fiber_stack_shuffle: bool,
    epoll: bool,
    kqueue: bool,
    interpreter_interrupt: bool,
    ffi: bool,
    ffi_jit: bool,
    cryptorand: bool,
    lineedit: bool,
    recursion_guard: ?i32,
    max_proto_depth: i32,
    max_macro_expand: i32,
    stack_max: i32,
    os_name: ?[]const u8 = null,
    arch_name: ?[]const u8 = null,
    /// The label `versionLabel` derives. No `-D` flag sets it.
    version: []const u8,
};

/// Which subsystems this configuration answers in Zig.
///
/// One bool per subsystem, computed once by `zigSelection` and read **once**, by
/// `src/root.zig`, which imports the file each one selects.
///
/// One reader is the point. With two -- an import here and a guard there --
/// they are two separate lists, and a subsystem can be compiled without being
/// guarded off.
const Selection = struct {
    scratch_vector: bool,
    utilities: bool,
    registry: bool,
    regalloc: bool,
    verify: bool,
    emit_core: bool,
    disasm: bool,
    bytecode: bool,
    compiler_primitives: bool,
    parser: bool,
    specials_core: bool,
    optimize: bool,
    scan: bool,
    math_core: bool,
    int_types_core: bool,
    /// Selects environment operations within `os.zig`, without a separate
    /// `root.zig` import. `os_time` likewise selects operations in that file.
    os_environ: bool,
    os_fs: bool,
    os_time: bool,
    io: bool,
    os_process: bool,
    os: bool,
    ev: bool,
    net: bool,
    ffi_zig: bool,
    args: bool,
    gc_alloc: bool,
    gc_mark: bool,
    gc_sweep: bool,
    arrays: bool,
    buffers: bool,
    strings: bool,
    symbols: bool,
    tuples: bool,
    tables: bool,
    order: bool,
    access: bool,
    abstracts: bool,
    functions: bool,
    wrap: bool,
    pp: bool,
    marsh: bool,
    peg_engine: bool,
    env: bool,
    fibers: bool,
    signal: bool,
    debug: bool,
    vm: bool,
    vm_entry: bool,
    lifecycle: bool,

    /// Whether any subsystem at all is answered by Zig, computed by reflection
    /// over the fields rather than from a list.
    ///
    /// `src/runtime/fatal.zig` provides `outOfMemory` and `fatal`, which
    /// subsystems throughout the tree reach by import; the `wattle_*` names
    /// the module table points at are `capi.zig`'s. This condition used to name
    /// the subsystems that called one of the two, and such a list goes stale
    /// the moment something adds another: ten of them were missing once,
    /// which nothing noticed because the default build turns every subsystem on
    /// and one of the named few was always among
    /// them. Only a build selecting a single unnamed subsystem failed to link,
    /// which is exactly what a differential test does.
    fn any(self: Selection) bool {
        inline for (@typeInfo(Selection).@"struct".field_names) |name| {
            if (@field(self, name)) return true;
        }
        return false;
    }
};

/// The `wattle` module, for a build that is not this one.
///
/// **This is the whole public build surface, and it exists because the example
/// did not prove what it looked like it proved.**
/// `res/examples/native-abstract` imports one module, which is the intended
/// source experience -- but the module it imports is constructed inside
/// `build()` from `RuntimeGraph`, the generated configuration and the private
/// `abi`, `raise`, `constants` and `abstract_type` modules. None of that is
/// reachable from another package, so "an author writes `@import("wattle")`"
/// was demonstrated only for authors building inside this repository.
///
/// A dependent's `build.zig` calls this instead:
///
/// ```zig
/// const wattle = @import("wattle");
/// const mod = b.createModule(.{ .root_source_file = b.path("mymodule.zig"), ... });
/// mod.addImport("wattle", wattle.wattleModule(b.dependency("wattle", .{
///     .target = target,
///     .optimize = optimize,
/// }), target, optimize));
/// ```
///
/// **Two things have to match and neither is checked here.** The dependent must
/// use the same Zig version as the runtime it loads into -- a module is a
/// source dependency and Zig makes no ABI promise across versions -- and it
/// must be built with the same value representation and feature options as that
/// runtime, because `config` determines `Value`'s layout. Loading a
/// `-Dnanbox=false` module into a NaN-boxed runtime is not a link error; it is
/// wrong values. `res/examples/native-consumer` is the worked instance and
/// `zig build res/examples/native-consumer` builds it the way an outside author
/// would.
pub fn wattleModule(
    dep: *std.Build.Dependency,
    target: std.Build.ResolvedTarget,
    optimize: std.lang.Optimize,
) *std.Build.Module {
    const b = dep.builder;
    // **`b.option` may be declared only once per builder.** A dependent
    // reaches this after `b.dependency` has already run this package's
    // `build()`, which declared every one of them, so re-reading panics with
    // "Option ... declared twice". The fallback covers a caller that arrives
    // before `build()` ran.
    const opts = if (builtFor(b)) |built| built.options else readOptions(b);
    const cfg = resolveConfig(opts, target);

    const config_module = makeConfigModule(b, blk: {
        var module_cfg = cfg;
        module_cfg.native_module = true;
        break :blk module_cfg;
    });
    applyFramePointer(config_module, opts, optimize);
    const repr_module = b.createModule(.{
        .root_source_file = b.path("src/api/repr.zig"),
        .target = target,
        .optimize = optimize,
    });
    applyFramePointer(repr_module, opts, optimize);
    repr_module.addImport("config", config_module);
    // **`abi` rather than `types`, which is the whole of what this package
    // publishes as a layout.** `src/api/abi.zig` holds what a separately
    // compiled module and the runtime must agree on -- the abstract-type
    // vtable, the registration and method rows, the abstract head and the
    // subtraction that recovers it, the signal numbering, the build config --
    // and nothing else. Handing out the whole type catalogue instead puts
    // fifty-odd declarations an author's compilation never names into the
    // author's `.so`, because they shared a file.
    const abi_module = b.createModule(.{
        .root_source_file = b.path("src/api/abi.zig"),
        .target = target,
        .optimize = optimize,
    });
    applyFramePointer(abi_module, opts, optimize);
    abi_module.addImport("repr", repr_module);
    const constants_module = b.createModule(.{
        .root_source_file = b.path("src/api/constants.zig"),
        .target = target,
        .optimize = optimize,
    });
    applyFramePointer(constants_module, opts, optimize);
    constants_module.addImport("config", config_module);
    constants_module.addImport("repr", repr_module);
    // **No `cabi`.** Nothing in the author package -- `module.zig`,
    // `raise.zig`, `abstract_type.zig`, `interface.zig` -- declares an extern
    // function at all: an author's calls go through `interface.rt`, and libc
    // is the runtime's business. Offering it here would put 163 declarations
    // a module's source cannot resolve into the author's `.so`, which is a
    // trap rather than a service.
    const wattle_module = b.createModule(.{
        .root_source_file = b.path("src/module.zig"),
        .target = target,
        .optimize = optimize,
    });
    configureCModule(wattle_module, target, opts, cfg);
    wattle_module.addImport("abi", abi_module);
    wattle_module.addImport("repr", repr_module);
    wattle_module.addImport("constants", constants_module);
    wattle_module.addImport("config", config_module);
    return wattle_module;
}

/// A native module linked into a self-contained executable.
pub const ExecutableNative = struct {
    /// The name `(import <name>)` finds the module under and the prefix its
    /// bindings carry in the image. Letters, digits, `_` and `-` only: it is
    /// spliced into two symbol names and a Janet string.
    name: []const u8,
    /// The module's Zig root. It imports `wattle` and calls `wattle.entry`.
    root: std.Build.LazyPath,
    /// C files compiled into the module, both the host shared library and the
    /// target object.
    c_sources: []const std.Build.LazyPath = &.{},
    /// Directories searched by `#include` in `c_sources`.
    c_includes: []const std.Build.LazyPath = &.{},
    /// Flags for the C compiler, applied to every file of `c_sources`.
    c_flags: []const []const u8 = &.{},
    /// Zig modules the module's source imports, from packages of the
    /// consumer's build.zig.zon.
    imports: []const NativeImport = &.{},
};

/// A Zig module that a native module's source imports by `name`.
///
/// `module` is called with `owner` once for each compilation of the native:
/// the host shared library and the target object of `wattleExecutable`. A
/// cross build therefore has one instance of the package for each target.
/// `owner` is normally the consumer's builder, whose build.zig.zon declares
/// the package:
///
/// ```zig
/// fn vt(b: *std.Build, target: std.Build.ResolvedTarget, optimize: std.lang.Optimize) *std.Build.Module {
///     return b.dependency("ghostty", .{ .target = target, .optimize = optimize }).module("ghostty-vt");
/// }
/// // ...
/// .imports = &.{.{ .name = "ghostty-vt", .owner = b, .module = &vt }},
/// ```
pub const NativeImport = struct {
    /// The name the module's source passes to `@import`. It cannot be
    /// `wattle`.
    name: []const u8,
    /// The builder `module` is called with.
    owner: *std.Build,
    /// Returns the module for a target and optimize mode.
    module: *const fn (
        owner: *std.Build,
        target: std.Build.ResolvedTarget,
        optimize: std.lang.Optimize,
    ) *std.Build.Module,
};

/// What `wattleExecutable` builds.
pub const ExecutableOptions = struct {
    /// The executable's name.
    name: []const u8,
    /// The program: a Janet file that defines `main`.
    source: std.Build.LazyPath,
    /// The native modules the program imports.
    natives: []const ExecutableNative = &.{},
    /// The target and mode `dep` was instantiated with.
    target: std.Build.ResolvedTarget,
    optimize: std.lang.Optimize,
    /// Whether debug information and the static symbol table are left out.
    /// The natives are linked in as objects, so nothing resolves against the
    /// executable's symbols when it runs.
    strip: bool = false,
    /// The program's version label, which `*build-version*` is bound to
    /// while the image is compiled. The binding is nil when this is null.
    build_version: ?[]const u8 = null,
};

/// A Janet program, its native modules and the runtime, as one executable.
///
/// `dep` is this package instantiated for the executable's target and mode,
/// and `host` is this package instantiated for the build machine:
///
/// ```zig
/// const exe = wattle.wattleExecutable(
///     b.dependency("wattle", .{ .target = target, .optimize = optimize }),
///     b.dependency("wattle", .{ .target = b.graph.host, .optimize = .debug }),
///     .{ .name = "hello", .source = b.path("main.wattle"), .target = target, .optimize = optimize,
///        .natives = &.{.{ .name = "greet", .root = b.path("greet.zig") }} },
/// );
/// b.installArtifact(exe);
/// ```
///
/// `host`'s `wattle` client makes the image: each native is built for the host
/// as a shared library, loaded and passed to `module/add-native`, and then
/// `wattle -c` compiles `source`. Each native is also built for the target as
/// an object whose entry symbols carry its name, and `src/client/executable.zig`
/// adds the same modules under the same names before it loads the image, so
/// every nfunction and abstract value the image names resolves.
///
/// The executable is returned uninstalled.
pub fn wattleExecutable(
    dep: *std.Build.Dependency,
    host: *std.Build.Dependency,
    opts: ExecutableOptions,
) *std.Build.Step.Compile {
    const target_side = builtFor(dep.builder) orelse
        @panic("wattleExecutable: the target dependency has not run build()");
    const host_side = builtFor(host.builder) orelse
        @panic("wattleExecutable: the host dependency has not run build()");
    if (target_side.graph == null or host_side.graph == null)
        @panic("wattleExecutable: a configuration that selects no subsystem has no runtime to link");
    if (!host_side.config.dynamic_modules)
        @panic("wattleExecutable: the host dependency has dynamic modules off, and its client opens each native to make the image");
    if (opts.optimize != target_side.optimize or
        !std.mem.eql(u8, triple(dep.builder, opts.target), triple(dep.builder, target_side.target)))
    {
        @panic("wattleExecutable: `target` and `optimize` must be the ones `dep` was instantiated with");
    }
    return buildExecutable(target_side, host_side, opts);
}

/// What `wattleWeb` builds.
pub const WebOptions = struct {
    /// The program's name. It names the files and the directory they install
    /// into, so it holds letters, digits, `_` and `-` only.
    name: []const u8,
    /// The program: a Wattle file that defines `main`.
    source: std.Build.LazyPath,
    /// The mode the runtime is built in.
    optimize: std.lang.Optimize = .small,
    /// The program's version label, which `*build-version*` is bound to
    /// while the image is compiled. The binding is nil when this is null.
    build_version: ?[]const u8 = null,
};

/// What a page needs to run a Wattle program, from `wattleWeb`.
pub const Web = struct {
    /// The program's name.
    name: []const u8,
    /// The runtime, a wasm32-wasi reactor that has no parser or compiler and
    /// loads an image. Its file in `files` is named by its contents.
    runtime: *std.Build.Step.Compile,
    /// The program as an image, under the name `<name>.wimage`.
    image: std.Build.LazyPath,
    /// A directory holding the files a page serves: `wattle-<hash>.wasm`,
    /// `<name>-<hash>.wimage`, `wasi-<hash>.js` and `<name>.js`. The first
    /// three share one hash of their contents. The loader is an ES module that
    /// exports `run`, which fetches the first two.
    files: std.Build.LazyPath,

    /// Makes the install step install `files` under `web/<name>` in the install
    /// prefix.
    pub fn install(self: Web, b: *std.Build) void {
        b.getInstallStep().dependOn(&b.addInstallDirectory(.{
            .source_dir = self.files,
            .install_dir = .{ .custom = "web" },
            .install_subdir = self.name,
        }).step);
    }
};

/// A Wattle program as an image and the runtime and JavaScript that load it in
/// a browser.
///
/// `host` is this package instantiated for the build machine, as `wattleExecutable`'s
/// is, because its `wattle` client makes the image:
///
/// ```zig
/// const web = wattle.wattleWeb(
///     b.dependency("wattle", .{ .target = b.graph.host, .optimize = .debug, .docstrings = false, .sourcemaps = false }),
///     .{ .name = "hello", .source = b.path("main.wattle") },
/// );
/// web.install(b);
/// ```
///
/// The runtime is built for wasm32-wasi whatever target `host` names. It has no
/// parser or compiler, no docstrings and no source maps, so the program cannot
/// call `eval` or `parse` and the core image has no documentation. `host`'s own
/// `docstrings` and `sourcemaps` options decide whether the program's image has
/// them.
///
/// A packer, built for the build machine, copies the runtime, the image and
/// `wasi.js` into one directory under names that include one hash of their
/// contents, and writes `<name>.js` to refer to them. The files are returned
/// uninstalled. This function panics if `host` has not
/// run `build()` or if `name` has a character outside the set above.
pub fn wattleWeb(host: *std.Build.Dependency, opts: WebOptions) Web {
    const host_side = builtFor(host.builder) orelse
        @panic("wattleWeb: the host dependency has not run build()");
    const b = host_side.b;
    for (opts.name) |ch| switch (ch) {
        'a'...'z', 'A'...'Z', '0'...'9', '_', '-' => {},
        else => std.debug.panic("wattleWeb: name '{s}' may hold only letters, digits, '_' and '-'", .{opts.name}),
    };
    const runtime = webRuntime(b, host_side.options, opts.optimize, bootHost(b), true) orelse
        @panic("wattleWeb: a configuration that selects no subsystem has no runtime to build");

    const make_image = b.addRunArtifact(host_side.client);
    make_image.setName(b.fmt("make image ({s})", .{opts.name}));
    // The dependency file lists each file read during the compilation, so an
    // edit to an imported module makes the image again.
    make_image.addArgs(&.{ "build", "img", "--depfile" });
    _ = make_image.addDepFileOutputArg2(b.fmt("{s}.d", .{opts.name}), .{});
    // The label is an argument, so a new label makes the image again.
    if (opts.build_version) |label| make_image.addArgs(&.{ "--build-version", label });
    make_image.addFileArg2(opts.source, .{});
    const image = make_image.addOutputFileArg2(b.fmt("{s}.wimage", .{opts.name}), .{});

    const pack_module = b.createModule(.{
        .root_source_file = b.path("src/client/web/pack.zig"),
        .target = b.graph.host,
        .optimize = .debug,
    });
    const pack = b.addExecutable(.{ .name = "wattle-web-pack", .root_module = pack_module });
    const run_pack = b.addRunArtifact(pack);
    run_pack.setName(b.fmt("pack ({s})", .{opts.name}));
    run_pack.addArg(opts.name);
    run_pack.addFileArg2(runtime.getEmittedBin(), .{});
    run_pack.addFileArg2(image, .{});
    run_pack.addFileArg2(b.path(web_support), .{});
    const files = run_pack.addOutputDirectoryArg2("web", .{});
    return .{
        .name = b.dupe(opts.name),
        .runtime = runtime,
        .image = image,
        .files = files,
    };
}

/// The JavaScript the reactor's page and `wattleWeb` both ship.
const web_support = "src/client/web/wasi.js";

/// The machine the image generator runs on, with the CPU model pinned.
///
/// Starting from the host's own query keeps the OS version and pins the CPU
/// model.
fn bootHost(b: *std.Build) std.Build.ResolvedTarget {
    var query = b.graph.host.query;
    query.cpu_model = .baseline;
    return b.resolveTargetQuery(query);
}

/// The web reactor: `src/client/web.zig` built as a wasm32-wasi reactor, with
/// its own core image and runtime graph.
///
/// A reactor has `_initialize` and exported functions and no `_start`, so the
/// page calls into the runtime rather than the runtime reading a terminal,
/// which a page cannot supply. It is built for wasm32-wasi whatever the build's
/// `-Dtarget` names.
///
/// **The stack ceiling is 1000000 slots rather than the command's
/// 0x7fffffff.** At the default, unbounded recursion exhausts wasm32's heap
/// before the ceiling is reached, and the out-of-memory path ends in a trap. A
/// trap leaves the instance unusable, so the page loses every definition made
/// in it. At 1000000 slots the same recursion raises `stack overflow`, an
/// ordinary error after which the instance keeps its state. `-Dstack-max`
/// overrides it. The NaN-box pointer shift is cleared because its range
/// depends on the target, and wasm32 allows only 0.
///
/// `image_only` selects a runtime that has no parser, compiler, docstrings or
/// source maps. The image generator still compiles `boot.wattle`, because
/// `bootConfig` sets `compiler`, so the image holds every binding and the
/// runtime registers a stub under the name of each one it lacks.
///
/// The result is null when the configuration selects no subsystem.
fn webRuntime(
    b: *std.Build,
    options: BuildOptions,
    optimize: std.lang.Optimize,
    boot_host: std.Build.ResolvedTarget,
    image_only: bool,
) ?*std.Build.Step.Compile {
    const web_target = b.resolveTargetQuery(.{ .cpu_arch = .wasm32, .os_tag = .wasi });
    var web_options = options;
    if (!b.user_input_options.contains("stack-max")) web_options.stack_max = 1000000;
    web_options.nanbox_pointer_shift = null;
    if (image_only) {
        web_options.compiler = false;
        web_options.docstrings = false;
        web_options.sourcemaps = false;
    }
    const web_config = resolveConfig(web_options, web_target);
    const web_image = coreImage(b, web_options, web_target, boot_host);
    const g = makeRuntimeGraph(b, web_target, optimize, web_options, web_config, web_image) orelse return null;
    const web_module = b.createModule(.{
        .root_source_file = b.path("src/client/web.zig"),
        .target = web_target,
        .optimize = optimize,
    });
    configureCModule(web_module, web_target, web_options, web_config);
    web_module.addImport("subsystems", g.subsystems);
    web_module.addImport("config", g.config);
    web_module.addImport("abi", g.abi);
    web_module.addImport("repr", g.repr);
    const web = b.addExecutable(.{ .name = "wattle-web", .root_module = web_module });
    web.wasi_exec_model = .reactor;
    // `_initialize` is wasi-libc's `crt1-reactor.o`, and the root has no `main`
    // for the standard library to wrap in an entry point.
    web.entry = .disabled;
    // Exports the root's `export fn` declarations. The runtime declares no
    // other.
    web.rdynamic = true;
    return web;
}

/// What `build()` made for one builder, which `wattleModule` and `wattleExecutable`
/// read back.
///
/// Keyed by builder rather than held in one global, because a dependent that
/// instantiates this package twice -- `wattleExecutable`'s target and host -- runs
/// `build()` twice in one process, and the two runs resolve different options,
/// configurations and graphs.
const Built = struct {
    b: *std.Build,
    options: BuildOptions,
    config: Config,
    target: std.Build.ResolvedTarget,
    optimize: std.lang.Optimize,
    graph: ?RuntimeGraph,
    /// The `wattle` client, which makes an executable's image on the host.
    client: *std.Build.Step.Compile,
};

/// One entry per builder that has run `build()`. Eight is more instances of
/// this package than a build graph has had.
var built_by_builder: [8]?Built = @splat(null);

fn builtFor(b: *std.Build) ?Built {
    for (built_by_builder) |entry| {
        if (entry) |e| if (e.b == b) return e;
    }
    return null;
}

fn recordBuilt(built: Built) void {
    for (&built_by_builder) |*slot| {
        if (slot.* == null) {
            slot.* = built;
            return;
        }
    }
    @panic("build.zig: more than eight instances of the wattle package");
}

/// Returns the bytes that a program run by the build writes for each newline on
/// its standard output and standard error. They are `\r\n` when the build runs
/// on Windows, where the C library opens the standard streams in text mode, and
/// `\n` elsewhere.
///
/// This function cannot raise.
fn streamEol(b: *std.Build) []const u8 {
    return if (b.graph.host.result.os.tag == .windows) "\r\n" else "\n";
}

fn triple(b: *std.Build, target: std.Build.ResolvedTarget) []const u8 {
    return target.result.zigTriple(b.allocator) catch @panic("OOM");
}

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const options = readOptions(b);
    if (options.dynamic_modules == true and staticExecutable(options, target)) std.debug.panic(
        "-Ddynamic-modules=true: the {t}-{t}-{t} executables are static under -Dlinkage=static, " ++
            "and a static musl executable cannot load a native module. Drop " ++
            "-Dlinkage=static to link dynamically, or drop -Ddynamic-modules=true and " ++
            "link natives in at build time with wattleExecutable.",
        .{ target.result.cpu.arch, target.result.os.tag, target.result.abi },
    );
    const config = resolveConfig(options, target);
    // A wasm target has no dynamic loader, so the build makes no shared library
    // and keeps no export table there: `wasm-ld` rejects the shared library
    // without PIC, and nothing would load it.
    const wasm = target.result.cpu.arch.isWasm();

    // The runtime object is built below rather than here, because it
    // *contains* the core image: `core_env.zig` reaches the generated bytes
    // with `@embedFile` rather than through a linked-in object. So the
    // generator has
    // to be described first.

    // Bootstrap tools must execute on the build host even during a cross build.
    // Keep the host's architecture, OS, and ABI, but pin a baseline CPU instead
    // of the detected model. The bootstrap runs once to generate the image and
    // gains nothing from host-specific instructions, while native CPU detection
    // is a portability hazard: an emulated or unusual host can report a model
    // the code generator rejects, which fails the build before any Janet source
    // is compiled. Pinning it also keeps image generation reproducible across
    // machines of the same architecture.
    //
    // Running the generator on the host is viable because the image is
    // architecture-neutral -- a marshalled byte stream rather than anything
    // laid out for a particular machine -- and that is what makes cross
    // compiling work at all. It is evidenced rather than proved: a
    // host-generated image runs on aarch64 under the container recipe in
    // `test/README.md`, and has never been run on a 32-bit target, whose
    // binaries are deliberately not executed.
    //
    // The OS version is the host's own, which starting from the host's query
    // keeps.
    const boot_host = bootHost(b);
    const image_source = coreImage(b, options, target, boot_host);

    // The image on its own, so that a build can be asked for the generator's
    // output rather than for something linked against it. It is what a
    // reproducibility claim compares: the bytes, rather than the C an earlier
    // emitter wrapped around them.
    const image_step = b.step("image", "Generate the core image and write it to <prefix>/wattle-image.bin");
    image_step.dependOn(&b.addInstallFile(image_source, "wattle-image.bin").step);

    // Now the runtime object, which embeds what the generator just produced.
    const runtime_graph = makeRuntimeGraph(b, target, optimize, options, config, image_source);
    const zig_runtime = if (runtime_graph) |g|
        b.addObject(.{ .name = "wattle-runtime", .root_module = g.subsystems })
    else
        null;

    const static_module = makeRuntimeModule(b, target, optimize, options, config, zig_runtime);
    const static_library = b.addLibrary(.{
        .name = "wattle",
        .linkage = .static,
        .root_module = static_module,
    });
    // **No header is installed, and the gap is deliberate.** What a native
    // module reaches is `api/interface.zig`'s `Runtime`, whose field types are
    // the signatures and which the compiler checks `capi.zig`'s initializer
    // against. A hand-written
    // header would declare the same surface with nothing comparing a
    // declaration to its definition, which is a weaker promise than the tree
    // keeps.
    b.installArtifact(static_library);

    const shared_module = makeRuntimeModule(b, target, optimize, options, config, zig_runtime);
    const shared_library = b.addLibrary(.{
        .name = "wattle",
        .linkage = .dynamic,
        .root_module = shared_module,
    });
    // A ThreadSanitizer build produces test binaries, not distributable
    // artifacts, and it cannot produce this one: TSan gives its thread-locals
    // the initial-exec model, and `ld.lld` rejects the resulting
    // R_AARCH64_TLSLE_ADD_TPREL_HI12 against `debug.panic_stage` with "cannot
    // be used with -shared". Clearing the flag on this module alone does not
    // help, because the subsystem objects are shared with the static library
    // and are compiled once. Nothing that TSan exists to run needs the shared
    // object -- every contract links the static library.
    if (!options.sanitize_thread and !wasm) b.installArtifact(shared_library);

    // Import the runtime so the client can propagate errors and use
    // `raise.NFunction` directly across calls.
    const client_module = b.createModule(.{
        .root_source_file = b.path("src/client/cli.zig"),
        .target = target,
        .optimize = optimize,
    });
    configureCModule(client_module, target, options, config);
    const client_lexicon = if (runtime_graph) |g| g.lexicon else lexiconModule(b, target, optimize);
    client_module.addImport("lexicon", client_lexicon);
    client_module.addImport("lineedit", lineeditModule(b, target, optimize, client_lexicon));
    if (runtime_graph) |g| {
        client_module.addImport("subsystems", g.subsystems);
        client_module.addImport("cabi", g.cabi);
        client_module.addImport("host", g.host);
        client_module.addImport("abi", g.abi);
        client_module.addImport("repr", g.repr);
        client_module.addImport("constants", g.constants);
        client_module.addImport("config", g.config);
    }
    if (options.strip) client_module.strip = true;
    const client = b.addExecutable(.{ .name = "wattle", .root_module = client_module });
    applyLinkage(client, options, target);
    if (target.result.os.tag != .windows and !wasm) client.rdynamic = true;
    // **A native module resolves into the client, and the client must keep the
    // symbols it publishes.**
    //
    // `rdynamic` puts the export table in the binary, and the linker's
    // dead-strip then removes every symbol the client itself never calls.
    // Measured at `HEAD` — the Debug client exports **691** and the
    // `ReleaseSafe` client **92**, with `nfuns_ext` and `abstract`
    // among the six hundred that go. So a module has only ever been able to
    // reach whatever the interpreter happened to reference, and the old
    // `test/zig-native.wattle` fixture passed because its four names were in
    // that accidental set. The shared library is unaffected — 690 in every
    // mode — because nothing dead-strips an exported symbol there.
    //
    // So the client keeps what `capi.zig` says it publishes rather than what
    // the optimizer can prove it uses.
    //
    // Not on wasm, which loads no module and so publishes nothing to one:
    // `rdynamic` is off there already, and keeping the dead sections as well
    // would be size spent on symbols nothing can reach.
    if (!wasm) client.link_gc_sections = false;
    b.installArtifact(client);
    if (!wasm) {
        for ([_][]const u8{ "wattle.1", "wattle-apps.1", "wattle-build.1", "wattle-check.1", "wattle-deps.1", "wattle-gum.1", "wattle-run.1", "wattle-serve.1", "wattle-test.1", "wattle-applications.7", "wattle-dependencies.7", "wattle-peg.7", "wattle-projects.7", "wattle.7" }) |page| {
            const dir = if (std.mem.endsWith(u8, page, ".7")) "man7" else "man1";
            b.getInstallStep().dependOn(&b.addInstallFileWithDir(b.path(b.fmt("man/{s}/{s}", .{ dir, page })), .{ .custom = b.fmt("share/man/{s}", .{dir}) }, page).step);
        }
    }
    // The package's own files, as `build.zig.zon` lists them, so that a
    // `wattleExecutable` build can name `<prefix>/share/wattle` as its `wattle`
    // dependency by path where no URL and hash are wanted. The copy has the
    // layout of the source tree, `src/gum/` included, because the image
    // generator reads `src/gum/args.wattle`.
    const source_dir: std.Build.InstallDir = .{ .custom = "share/wattle" };
    for ([_][]const u8{ "build.zig", "build.zig.zon", "LICENSE", "README.md" }) |name| {
        b.getInstallStep().dependOn(&b.addInstallFileWithDir(b.path(name), source_dir, name).step);
    }
    installSource(b, source_dir);

    const built: Built = .{
        .b = b,
        .options = options,
        .config = config,
        .target = target,
        .optimize = optimize,
        .graph = runtime_graph,
        .client = client,
    };
    recordBuilt(built);

    // The wasm test binaries, which the import check below reads once they all
    // exist. The client is checked on its own, because a plain build makes it
    // and does not make these.
    var wasm_binaries: std.ArrayList(*std.Build.Step.Compile) = .empty;

    // `wattle`, the module a native module imports -- and the *only* one it
    // imports. `src/module.zig` has the argument; what it costs the build
    // is this function, which any module in the tree asks for by name.
    const nativeModule = struct {
        fn make(
            bb: *std.Build,
            g: ?RuntimeGraph,
            t: std.Build.ResolvedTarget,
            o: std.lang.Optimize,
            opts: BuildOptions,
            cfg: Config,
            root: []const u8,
            name: []const u8,
        ) *std.Build.Step.Compile {
            return nativeCompile(bb, g, t, o, opts, cfg, bb.path(root), name, null, .{});
        }
    }.make;

    const native_module = nativeModule(
        b,
        runtime_graph,
        target,
        optimize,
        options,
        config,
        "src/runtime/native_module.zig",
        "wattle-native",
    );
    // Dynamic module loading is platform-specific, so ship this alongside the
    // test executables for cross-platform runs.
    installModuleTest(b, options, config, native_module);

    // `res/examples/native-abstract`, the sample an author reads: the worked
    // example of an abstract type, which `zig build test` loads and runs.
    const numarray_module = nativeModule(
        b,
        runtime_graph,
        target,
        optimize,
        options,
        config,
        "res/examples/native-abstract/numarray.zig",
        "numarray",
    );
    installModuleTest(b, options, config, numarray_module);

    // `res/examples/native-function`, the worked example of the built-in types:
    // a module that owns nothing, reads every shape an argument can be --
    // bytes, elements, entries and a range -- and returns a string.
    const url_module = nativeModule(
        b,
        runtime_graph,
        target,
        optimize,
        options,
        config,
        "res/examples/native-function/url.zig",
        "url",
    );
    installModuleTest(b, options, config, url_module);

    // `res/examples/native-events`, the worked example of scheduling work
    // through the event loop: one nfunction that hashes on a thread of its own,
    // so the loop is never blocked.
    const digest_module = nativeModule(
        b,
        runtime_graph,
        target,
        optimize,
        options,
        config,
        "res/examples/native-events/digest.zig",
        "digest",
    );
    installModuleTest(b, options, config, digest_module);

    // `res/examples/native-executable`, the worked example of
    // `wattleExecutable`: `main.wattle` with `res/examples/native-events`
    // linked into one executable. The image is made by `client` on a native
    // build with dynamic modules, and otherwise by a host client built from the
    // target's configuration with dynamic modules on.
    const executable_step = b.step(
        "res/examples/native-executable",
        "Build res/examples/native-executable, with res/examples/native-events linked in, into <prefix>/bin/native-executable",
    );
    const executable_exe = if (runtime_graph != null) buildExecutable(
        built,
        if (target.query.isNative() and config.dynamic_modules) built else hostBuilt(b, options, target, boot_host, image_source),
        .{
            .name = "native-executable",
            .source = b.path("res/examples/native-executable/main.wattle"),
            .natives = &.{.{ .name = "digest", .root = b.path("res/examples/native-events/digest.zig") }},
            .target = target,
            .optimize = optimize,
        },
    ) else null;
    if (executable_exe) |exe| executable_step.dependOn(&b.addInstallArtifact(exe, .{}).step);

    // The three load refusals: one shared object per field the loader
    // compares. Each exports `_wattle_mod_config` and `_wattle_init` by hand,
    // so that it reports a configuration it was not built with, which is what
    // a module built through `module.entry` cannot do. Its import list is the
    // boundary's layouts, the version and the configuration bits and nothing
    // else, because that is all a report needs.
    const refusalModule = struct {
        fn make(
            bb: *std.Build,
            g: ?RuntimeGraph,
            t: std.Build.ResolvedTarget,
            o: std.lang.Optimize,
            opts: BuildOptions,
            root: []const u8,
            name: []const u8,
        ) *std.Build.Step.Compile {
            const mod = bb.createModule(.{
                .root_source_file = bb.path(root),
                .target = t,
                .optimize = o,
            });
            applyFramePointer(mod, opts, o);
            if (g) |graph| {
                mod.addImport("abi", graph.abi);
                mod.addImport("config", graph.config);
                mod.addImport("constants", graph.constants);
            }
            const lib = bb.addLibrary(.{
                .name = name,
                .linkage = .dynamic,
                .root_module = mod,
            });
            lib.linker_allow_shlib_undefined = true;
            return lib;
        }
    }.make;

    const wrong_bits_module = refusalModule(
        b,
        runtime_graph,
        target,
        optimize,
        options,
        "test/module-load/wrong_bits.zig",
        "module-load-wrong-bits",
    );
    installModuleTest(b, options, config, wrong_bits_module);
    const wrong_zig_module = refusalModule(
        b,
        runtime_graph,
        target,
        optimize,
        options,
        "test/module-load/wrong_zig.zig",
        "module-load-wrong-zig",
    );
    installModuleTest(b, options, config, wrong_zig_module);
    const wrong_api_module = refusalModule(
        b,
        runtime_graph,
        target,
        optimize,
        options,
        "test/module-load/wrong_api.zig",
        "module-load-wrong-api",
    );
    installModuleTest(b, options, config, wrong_api_module);

    const run_step = b.step("run", "Run Wattle");
    const run_client = b.addRunArtifact(client);
    run_client.setCwd(b.path("."));
    run_client.addPassthruArgs();
    run_step.dependOn(&run_client.step);

    // An alias of `test/contracts`, kept because documents cite the name.
    const subsystem_step = b.step("test/subsystems", "Run the contracts (alias of test/contracts)");

    // Both read `test/`, which the package and an installed copy do not carry.
    if (hasTests(b)) {
        checkContractsListed(b);
        checkAliasesUsed(b);
    }

    // The Zig contracts, in the runtime's own compilation.
    //
    // A contract that linked `libwattle.a` would cross the C ABI on every call,
    // and a raise would reach it only as an out-of-band report -- because a
    // symbol table is what joins two compilations, a symbol has a calling
    // convention, and Zig will not put an error union on a C-ABI function. This
    // binary puts the contract on the near side instead: `makeRuntimeGraph`
    // again, with `test/contracts.zig` as the root and the subsystems as an
    // import. A contract calls its subject by `@import` and writes `try`.
    //
    // What that costs is one more compilation of the runtime, and what it buys
    // is that a contract calls its subject the way a subsystem calls its
    // neighbour -- by import, with `try` -- so no face, no adapter pool, and no
    // flag stand between the two.
    const zig_contracts_step = b.step(
        "test/contracts",
        "Run the contracts that live in the runtime's compilation",
    );
    if (makeRuntimeGraph(b, target, optimize, options, config, image_source)) |graph| {
        const module = b.createModule(.{
            .root_source_file = b.path("test/contracts.zig"),
            .target = target,
            .optimize = optimize,
        });
        configureCModule(module, target, options, config);
        module.addImport("cabi", graph.cabi);
        module.addImport("config", graph.config);
        module.addImport("options", graph.selection);
        module.addImport("host", graph.host);
        module.addImport("abi", graph.abi);
        module.addImport("repr", graph.repr);
        module.addImport("constants", graph.constants);
        module.addImport("subsystems", graph.subsystems);
        module.addImport("lexicon", graph.lexicon);
        module.addImport("lineedit", lineeditModule(b, target, optimize, graph.lexicon));
        const exe = b.addExecutable(.{ .name = "wattle-contract-test", .root_module = module });
        applyLinkage(exe, options, target);
        // A contract may load the native-module fixture, and a contract that
        // registers an nfunction the runtime later names needs its own symbols
        // visible for the same reason the client does.
        if (target.result.os.tag != .windows and !wasm) exe.rdynamic = true;
        if (wasm) wasm_binaries.append(b.allocator, exe) catch @panic("OOM");
        // Installed under `-Dinstall-tests`, because the narrow loop is a
        // first-class instrument here. `res/testing/contract.sh` runs one
        // contract by name, and for a Zig contract that is this binary with an
        // argument rather than a `zig cc` of its own -- there is no source for
        // a shallow link to compile, and no link either, because the runtime
        // it tests is inside.
        //
        // Not on wasm, where none of the four readers of it --
        // `contract.sh`, `leaks.sh`, `mutate.wattle` and `matrix.wattle` --
        // can run the file they would find: it needs a wasm host, and each of
        // them executes `<prefix>/test/wattle-contract-test` directly.
        if (!wasm) installTest(b, options, exe);
        const run = b.addRunArtifact(exe);
        run.setCwd(b.path("."));
        zig_contracts_step.dependOn(&run.step);
    }
    subsystem_step.dependOn(zig_contracts_step);

    // ------------------------------------------------ the module-error suite
    //
    // `abstract_type.define` exists to turn a wrong callback into a compile
    // error that names the contract rather than two
    // function types, and "the message is useful" is a claim like any other:
    // it needs an instrument that fails when the message stops being made.
    //
    // Each fixture under `test/module-errors/` is a module an author might
    // plausibly write wrongly, compiled with `expect_errors` naming the phrase
    // the diagnosis turns on. A build that *succeeds* fails the step, so
    // deleting a check in `define` is caught here rather than by a native
    // module author reading a type diff.
    const module_errors_step = b.step(
        "module-errors",
        "Prove a wrong native module fails at its own definition",
    );
    //
    // `expect_errors = .{ .contains = ... }` matches a whole *line* by suffix,
    // so each phrase below is the message's complete tail. That is stricter
    // than a keyword and deliberately so: the thing under test is the
    // sentence, and a sentence that changes should change here too.
    const module_error_cases = [_]struct { file: []const u8, phrase: []const u8 }{
        .{
            .file = "test/module-errors/wrong_payload.zig",
            .phrase = "abstract type 'module-errors/wrong-payload', callback 'gc': the first " ++
                "parameter must be `*wrong_payload.Right`, the payload type given to " ++
                "`define`. The type given is `*wrong_payload.Wrong`. `define` generates the " ++
                "cast from the runtime's erased pointer.",
        },
        .{
            .file = "test/module-errors/raising_gc.zig",
            .phrase = "abstract type 'module-errors/raising-gc', callback 'gc': this callback " ++
                "cannot raise. `gc` and `gcmark` run inside a collection. `compare`, `hash`, " ++
                "`bytes` and `gcperthread` run inside an operation that must produce a " ++
                "result. `chunk` hands out storage a reader holds while it reads. None of " ++
                "the seven has a return type to report a raise through.",
        },
        .{
            .file = "test/module-errors/unknown_slot.zig",
            .phrase = "abstract type 'module-errors/unknown-slot' has no callback named " ++
                "'finalizer'. The callbacks are: gc, gcmark, gcperthread, get, put, next, " ++
                "length, call, compare, hash, tostring, bytes, marshal, unmarshal, chunk",
        },
        .{
            .file = "test/module-errors/chunk_without_length.zig",
            .phrase = "abstract type 'module-errors/chunk-without-length', callback 'chunk': " ++
                "a type with `chunk` must also have `length`. The length bounds the index " ++
                "`chunk` is called with.",
        },
        .{
            .file = "test/module-errors/chunk_without_contents.zig",
            .phrase = "abstract type 'module-errors/chunk-without-contents', callback 'chunk': " ++
                "a type with `chunk` must say what its runs hold. Set `contents` to " ++
                "`.elements` or `.pairs`.",
        },
        .{
            .file = "test/module-errors/contents_without_chunk.zig",
            .phrase = "abstract type 'module-errors/contents-without-chunk', field 'contents': " ++
                "a type whose contents are not `.none` must have `chunk`, which is how its " ++
                "contents are read.",
        },
        .{
            .file = "test/module-errors/wrong_nfunction.zig",
            .phrase = "nfunction 'identity': it takes its arguments as one `[]Value` slice, " ++
                "not a count and a pointer. It must be `fn (argv: []Value) Error!Value`",
        },
        .{
            .file = "test/module-errors/broad_error_set.zig",
            // The tail only: the anonymous-union suffix Zig gives `Value`
            // changes per compilation, so a phrase containing the given type
            // would be a check on the compiler's numbering.
            .phrase = "An nfunction returns a `Value` or raises, so the type is exactly " ++
                "`Error!Value`: a wider error set is reinterpreted at the call rather " ++
                "than diagnosed here.",
        },
        .{
            .file = "test/module-errors/overaligned_payload.zig",
            .phrase = "alloc(overaligned_payload.Wide): this type's alignment is 128. The " ++
                "runtime's allocator is malloc-backed, so its guaranteed alignment is " ++
                "`max_align_t`. A payload needing more must align its own storage inside " ++
                "an allocation from `alloc`.",
        },
        .{
            .file = "test/module-errors/isunsafe_wrong_type.zig",
            .phrase = "isUnsafe takes the `*Marshal` a `marshal` callback receives or the " ++
                "`*Unmarshal` an `unmarshal` callback receives. The type given is " ++
                "`*isunsafe_wrong_type.Payload`.",
        },
        .{
            // **Zig's own message, not one of this project's.** The other
            // fixtures turn on a `@compileError` written here, because the
            // mistake is in the `define` literal where a check can see it.
            // This one is inside the callback body, and the diagnosis required
            // is exactly the type mismatch: it names both capabilities, and
            // its notes point at the two `opaque` declarations and at the
            // parameter in `module.zig` that will not take the other one.
            .file = "test/module-errors/pull_on_marshal.zig",
            .phrase = "expected type '*abi.Unmarshal', found '*abi.Marshal'",
        },
        .{
            .file = "test/module-errors/nonraising_get.zig",
            .phrase = "abstract type 'module-errors/nonraising-get', callback 'get': this " ++
                "callback may raise, so write `raise.Error!?Value` as its return type. The " ++
                "slot runs inside an interpreter frame with a scope above it.",
        },
    };
    // **A fixture must not import `subsystems`, and the matrix is what says
    // so.** The first version of this step called `makeRuntimeGraph` inside
    // the loop and each fixture reached `define` through the runtime root, so
    // every `full` entry analysed the whole runtime four extra times. The
    // acceptance matrix went from **264s to 1,400s** with no verdict changing
    // -- and it read as the "disturbed machine" this file warns about, which
    // is exactly the wrong diagnosis. A fixture compiles the author package
    // and its leaves and nothing else.
    if (makeRuntimeGraph(b, target, optimize, options, config, image_source)) |graph| {
        const wattle_module = b.createModule(.{
            .root_source_file = b.path("src/module.zig"),
            .target = target,
            .optimize = optimize,
        });
        configureCModule(wattle_module, target, options, config);
        wattle_module.addImport("abi", graph.abi);
        wattle_module.addImport("repr", graph.repr);
        wattle_module.addImport("cabi", graph.cabi);
        wattle_module.addImport("config", graph.module_config);
        wattle_module.addImport("constants", graph.constants);
        for (module_error_cases) |case| {
            const module = b.createModule(.{
                .root_source_file = b.path(case.file),
                .target = target,
                .optimize = optimize,
            });
            applyFramePointer(module, options, optimize);
            module.addImport("wattle", wattle_module);
            module.addImport("host", graph.host);
            module.addImport("repr", graph.repr);
            const obj = b.addObject(.{ .name = "module-errors", .root_module = module });
            obj.expect_errors = .{ .contains = case.phrase };
            module_errors_step.dependOn(&obj.step);
        }
    }

    // **The native consumer, built the way an outside author builds one.**
    //
    // `res/examples/native-abstract` is compiled here, with `RuntimeGraph` and
    // the private modules in hand, so it proves the *source* experience and
    // cannot notice if the published build surface rots. This step runs
    // `zig build test` inside `res/examples/native-consumer`, which depends on
    // this package by path and reaches it only through `wattleModule` and
    // `wattleExecutable` -- so a change that breaks a real consumer fails here
    // rather than in somebody else's repository. `test` there runs the
    // executable `wattleExecutable` built, so the step proves the program runs
    // rather than only that it links.
    //
    // It is a step of its own rather than part of `zig build test` because it
    // compiles the runtime's modules a second time in a second cache. The
    // acceptance matrix carries it, which is where a per-phase cost belongs.
    const consumer_step = b.step(
        "res/examples/native-consumer",
        "Build the example that consumes this package from outside",
    );
    const consumer = b.addSystemCommand(&.{ b.graph.zig_exe, "build", "test" });
    consumer.setCwd(b.path("res/examples/native-consumer"));
    consumer.setName("zig build test (res/examples/native-consumer)");
    // Its output is its own; nothing here reads it, so the step's verdict is
    // the exit status.
    consumer.expectExitCode(0);
    // **It must actually run.** Without this the build graph has no idea what
    // this command reads -- the sub-package's sources and this file's public
    // helper are not declared inputs -- so it is hashed on its argv alone,
    // reports `cached`, and passes forever. Breaking `wattleModule` on purpose
    // is what showed it: the sub-build failed when run by hand and the step
    // stayed green. An instrument that cannot fail is the thing this whole
    // package of checks exists to avoid. The inner `zig build` does its own
    // caching, so a no-change run is cheap.
    consumer.has_side_effects = true;
    consumer_step.dependOn(&consumer.step);

    // **`wattle build exe`, on the same example with no `build.zig`.**
    //
    // `res/examples/native-consumer/info.edn` declares the native module and
    // the executable that links it. This step runs the installed `wattle` with
    // the install prefix as `--prefix`, so that `build exe` finds the package
    // under `<prefix>/share/wattle`, and then runs the executable it wrote. It
    // is a step of its own for the reason the one above is, and it is not
    // registered for a cross build or for wasm, where the client cannot run.
    if (!wasm and target.query.isNative()) {
        const build_exe_step = b.step(
            "res/examples/build-exe",
            "Build res/examples/native-consumer with `wattle build exe` from its info.edn and run it",
        );
        const build_exe = b.addRunArtifact(client);
        build_exe.addArg("-p");
        build_exe.addDirectoryArg2(b.graph.path(.install_prefix, ""), .{});
        build_exe.addArgs(&.{ "build", "exe" });
        build_exe.setCwd(b.path("res/examples/native-consumer"));
        build_exe.setName("wattle build exe (res/examples/native-consumer)");
        build_exe.expectExitCode(0);
        // Its inputs are the sources of the sub-build, which the graph does not
        // see, so it must run every time.
        build_exe.has_side_effects = true;
        build_exe.step.dependOn(b.getInstallStep());

        const exe_name = if (target.result.os.tag == .windows) "hello-info.exe" else "hello-info";
        const run_built = b.addSystemCommand(&.{b.pathJoin(&.{ b.root.root_dir.path orelse ".", "res/examples/native-consumer/zig-out/bin", exe_name })});
        run_built.expectStdOutEqual(b.fmt("consumer/greeting{s}", .{streamEol(b)}));
        run_built.expectExitCode(0);
        run_built.has_side_effects = true;
        run_built.step.dependOn(&build_exe.step);
        build_exe_step.dependOn(&run_built.step);

        // **A native lib that imports a module from a Zig package.**
        //
        // `res/examples/native-pkg/info.edn` declares the package `shout` by
        // path, with one build option, and a lib that imports its module.
        // The steps run in order, because each writes the example's
        // `zig-out`: `build lib` and loading the library, `build exe` and
        // running the executable, and then `build exe` for a musl target that
        // is not this machine, which compiles the package for the host and the
        // target and links it statically.
        const pkg_step = b.step(
            "res/examples/native-pkg",
            "Build res/examples/native-pkg with `wattle build lib` and `wattle build exe`, natively and for a musl target",
        );
        const pkg_dir = "res/examples/native-pkg";
        const pkg_expected = b.fmt("hello!{s}", .{streamEol(b)});
        const pkgRun = struct {
            fn make(bb: *std.Build, cli: *std.Build.Step.Compile, name: []const u8, args: []const []const u8) *std.Build.Step.Run {
                const run = bb.addRunArtifact(cli);
                run.addArg("-p");
                run.addDirectoryArg2(bb.graph.path(.install_prefix, ""), .{});
                run.addArgs(args);
                run.setCwd(bb.path(pkg_dir));
                run.setName(name);
                run.expectExitCode(0);
                run.has_side_effects = true;
                run.step.dependOn(bb.getInstallStep());
                return run;
            }
        }.make;

        const pkg_lib = pkgRun(b, client, "wattle build lib (res/examples/native-pkg)", &.{ "build", "lib" });
        const pkg_load = pkgRun(b, client, "load loud (res/examples/native-pkg)", &.{"load.wattle"});
        pkg_load.expectStdOutEqual(pkg_expected);
        pkg_load.step.dependOn(&pkg_lib.step);

        const pkg_exe = pkgRun(b, client, "wattle build exe (res/examples/native-pkg)", &.{ "build", "exe" });
        pkg_exe.step.dependOn(&pkg_load.step);
        const shouter = if (target.result.os.tag == .windows) "shouter.exe" else "shouter";
        const pkg_run = b.addSystemCommand(&.{b.pathJoin(&.{ b.root.root_dir.path orelse ".", pkg_dir, "zig-out/bin", shouter })});
        pkg_run.expectStdOutEqual(pkg_expected);
        pkg_run.expectExitCode(0);
        pkg_run.has_side_effects = true;
        pkg_run.step.dependOn(&pkg_exe.step);

        const cross_triple = if (target.result.cpu.arch == .x86_64) "aarch64-linux-musl" else "x86_64-linux-musl";
        const pkg_cross = pkgRun(b, client, b.fmt("wattle build exe -t {s} (res/examples/native-pkg)", .{cross_triple}), &.{ "build", "exe", "-t", cross_triple });
        pkg_cross.step.dependOn(&pkg_run.step);
        pkg_step.dependOn(&pkg_cross.step);
    }

    // The fuzz targets, in a third compilation of the runtime.
    //
    // They need their own artifact rather than a place in the contract driver
    // because
    // `std.testing.fuzz` resolves through `@import("root").fuzz`, which exists
    // only in a test root -- a `pub fn run() void` cannot be a fuzz target and
    // a fuzz target cannot be a contract.
    //
    // Hung off `test_step` deliberately. Without `--fuzz` each target runs
    // once over its (empty) corpus, which costs milliseconds and is a smoke
    // check; with it, `zig build fuzz --fuzz` runs the campaign. The four C
    // originals were named by no build system at all, which is how they came
    // to be four files rather than four instruments, and a step nothing
    // depends on would reproduce that.
    const fuzz_step = b.step("fuzz", "Run the fuzz targets (add --fuzz to campaign)");
    if (makeRuntimeGraph(b, target, optimize, options, config, image_source)) |graph| {
        const module = b.createModule(.{
            .root_source_file = b.path("test/fuzz.zig"),
            .target = target,
            .optimize = optimize,
        });
        configureCModule(module, target, options, config);
        module.addImport("cabi", graph.cabi);
        module.addImport("config", graph.config);
        module.addImport("options", graph.selection);
        module.addImport("host", graph.host);
        module.addImport("abi", graph.abi);
        module.addImport("repr", graph.repr);
        module.addImport("constants", graph.constants);
        module.addImport("subsystems", graph.subsystems);
        const exe = b.addTest(.{ .name = "wattle-fuzz-test", .root_module = module });
        applyLinkage(exe, options, target);
        if (target.result.os.tag != .windows and !wasm) exe.rdynamic = true;
        if (wasm) wasm_binaries.append(b.allocator, exe) catch @panic("OOM");
        // Beside the contract driver, and off on wasm for the same reason.
        if (!wasm) installTest(b, options, exe);
        const run = b.addRunArtifact(exe);
        run.setCwd(b.path("."));
        fuzz_step.dependOn(&run.step);
    }

    // The in-file `test "…"` blocks, in a fourth compilation of the runtime.
    //
    // A contract is `pub fn run() void` and is called by the driver; a `test`
    // block is called by nothing, so until this step existed the forty-odd of
    // them in `io.zig`, `ffi/` and `os/` were compiled by no
    // configuration at all and were free to rot. They root at `root.zig`, which
    // is the file that names every subsystem this configuration compiles, so
    // the set of tests that run is the set of files that build -- a `test` in a
    // subsystem the options exclude is not analysed, the same as its subject.
    //
    // Separate from the contract driver because the two are different
    // instruments and the difference is worth keeping: a contract asserts what
    // Janet observes, from outside the subsystem and against an independently
    // derived oracle, and runs against a live runtime the driver initialises
    // and tears down; a `test` block here asserts something interior --
    // classification tables, flag decoding, a parser for a host string -- and
    // has no runtime under it.
    const runtime_tests_step = b.step("test/runtime", "Run the in-file `test` blocks in the runtime");
    if (makeRuntimeGraph(b, target, optimize, options, config, image_source)) |graph| {
        const exe = b.addTest(.{ .name = "wattle-runtime-test", .root_module = graph.subsystems });
        applyLinkage(exe, options, target);
        if (target.result.os.tag != .windows and !wasm) exe.rdynamic = true;
        installTest(b, options, exe);
        if (wasm) wasm_binaries.append(b.allocator, exe) catch @panic("OOM");
        // Run as a plain command rather than through `addRunArtifact`, which
        // hands a test binary `--listen=-` and speaks the build runner's
        // protocol over it. That protocol reports the count only to
        // `--summary`, and a test set that has silently become empty then looks
        // exactly like one that passed -- the failure `test/README.md` names
        // for a suite reporting `0 of 0`. Run bare, the default test runner
        // prints "All N tests passed." on every `zig build test`.
        const run = std.Build.Step.Run.create(b, "run wattle-runtime-test");
        run.addArtifactArg2(exe, .{});
        run.setCwd(b.path("."));
        runtime_tests_step.dependOn(&run.step);
    }

    // The line editor's module, which imports nothing from the runtime. Its
    // `test` blocks run in a test binary of their own, and
    // `res/tools/layout.zig` is built against it. Neither is built for wasm,
    // where the client has no terminal to edit on.
    const lineedit_tests_step = b.step("test/lineedit", "Run the line editor's in-file `test` blocks");
    var pty_tool: ?*std.Build.Step.Compile = null;
    if (!wasm) {
        const lineedit_module = lineeditModule(b, target, optimize, lexiconModule(b, target, optimize));
        const lineedit_tests = b.addTest(.{ .name = "wattle-lineedit-test", .root_module = lineedit_module });
        installTest(b, options, lineedit_tests);
        // Run bare for the same reason as `wattle-runtime-test`: the default
        // runner then prints its count.
        const run = std.Build.Step.Run.create(b, "run wattle-lineedit-test");
        run.addArtifactArg2(lineedit_tests, .{});
        lineedit_tests_step.dependOn(&run.step);

        const layout_module = b.createModule(.{
            .root_source_file = b.path("res/tools/layout.zig"),
            .target = target,
            .optimize = optimize,
        });
        layout_module.addImport("lineedit", lineedit_module);
        const layout_tool = b.addExecutable(.{ .name = "wattle-layout", .root_module = layout_module });
        installTest(b, options, layout_tool);

        // The pseudo-terminal harness `test/suite-lineedit.wattle` drives the
        // client through. It opens a pty with `posix_openpt`, so it is not
        // built for Windows.
        if (target.result.os.tag != .windows) {
            const pty_module = b.createModule(.{
                .root_source_file = b.path("res/tools/pty.zig"),
                .target = target,
                .optimize = optimize,
                .link_libc = true,
            });
            const tool = b.addExecutable(.{ .name = "wattle-pty", .root_module = pty_module });
            installTest(b, options, tool);
            pty_tool = tool;
        }
    }

    const test_step = b.step("test", "Run Wattle's contracts and test suites");
    test_step.dependOn(subsystem_step);
    test_step.dependOn(fuzz_step);
    test_step.dependOn(runtime_tests_step);
    test_step.dependOn(lineedit_tests_step);
    test_step.dependOn(module_errors_step);
    addCliChecks(b, test_step, client, config.version, config.reduced_os, config.processes);

    // **A wasm binary that links can still be refused by its host.** Zig turns
    // an unresolved `extern fn` into an import from the module `env` rather
    // than into a link error, so a function wasi-libc declares and does not
    // define -- `tmpfile` and `mkstemp` are two -- survives the link, and
    // wasmtime then refuses the module at startup with "unknown import:
    // `env::tmpfile` has not been defined". Turning `rdynamic` off and setting
    // `link_z_defs` changes neither half of that.
    //
    // So the build reads each binary's import section itself, and fails the
    // build that produced it rather than the first run of it.
    //
    // The client is checked by the install step, which is what a plain build
    // runs, and the test binaries by the test step alone: checking those from
    // the install step would make a plain build compile three test
    // executables to read their imports. The `web` step below checks its own
    // binary on any `-Dtarget`, so the checker is described outside the `if`.
    const checker_module = b.createModule(.{
        .root_source_file = b.path("res/check/wasm_imports.zig"),
        .target = b.graph.host,
        .optimize = .debug,
    });
    applyFramePointer(checker_module, options, .debug);
    const checker = b.addExecutable(.{ .name = "wasm-imports", .root_module = checker_module });
    const checkImports = struct {
        fn add(bb: *std.Build, tool: *std.Build.Step.Compile, binary: *std.Build.Step.Compile) *std.Build.Step {
            const run_checker = bb.addRunArtifact(tool);
            run_checker.addFileArg2(binary.getEmittedBin(), .{});
            return &run_checker.step;
        }
    }.add;
    if (wasm) {
        const client_check = checkImports(b, checker, client);
        b.getInstallStep().dependOn(client_check);
        test_step.dependOn(client_check);
        for (wasm_binaries.items) |binary| test_step.dependOn(checkImports(b, checker, binary));
    }

    // `res/examples/web-repl`, Wattle in a web page. `webRuntime` builds the
    // reactor for wasm32-wasi whatever `-Dtarget` names, ReleaseSmall unless
    // `-Doptimize` or `--release` is given. `-Dwasm-image` builds the
    // image-only runtime and installs no page.
    const web_step = b.step("res/examples/web-repl", "Build res/examples/web-repl, Wattle as a wasm32-wasi reactor, with its page into <prefix>/web-repl");
    // The three example steps under one name. `zig build examples` builds
    // every example the build knows how to; each is also its own step.
    const examples_step = b.step("examples", "Build res/examples/native-executable, res/examples/native-consumer and res/examples/web-repl");
    examples_step.dependOn(executable_step);
    examples_step.dependOn(consumer_step);
    examples_step.dependOn(web_step);
    {
        const web_optimize: std.lang.Optimize =
            if (b.user_input_options.contains("optimize") or b.graph.release_mode != .off) optimize else .small;
        if (webRuntime(b, options, web_optimize, boot_host, options.wasm_image)) |web| {
            const web_dir: std.Build.InstallDir = .{ .custom = "web-repl" };
            const install_web = b.addInstallArtifact(web, .{ .dest_dir = .{ .override = web_dir } });
            install_web.step.dependOn(checkImports(b, checker, web));
            web_step.dependOn(&install_web.step);
            // Copied beside the binary, so that the installed directory is
            // servable on its own. The page submits source, which an
            // image-only runtime cannot run, so that build installs the
            // binary and `wasi.js` alone.
            web_step.dependOn(&b.addInstallFileWithDir(b.path(web_support), web_dir, "wasi.js").step);
            if (!options.wasm_image) {
                web_step.dependOn(&b.addInstallFileWithDir(b.path("res/examples/web-repl/index.html"), web_dir, "index.html").step);
            }
        }
    }

    // The runs that print are ordered in three phases: the two Zig-side runs
    // (the contracts and the in-file tests), then the native-module runs
    // below, then the Janet suites. Unordered, the blocks land in whatever
    // order their dependencies finish building; they never mix, because the
    // build runner locks stderr for the whole of each run that inherits it.
    // The fuzz targets and the module-error cases print nothing on success and
    // are left out, since waiting on them would only delay the later phases on
    // a cold build. A failure in one phase skips the phases after it.
    const zig_side = [_]*std.Build.Step{ zig_contracts_step, runtime_tests_step };
    // What the suites wait on: the native-module runs when they are built,
    // which themselves wait on `zig_side`, and `zig_side` otherwise.
    var module_side: [5]*std.Build.Step = undefined;
    var suites_after: []const *std.Build.Step = &zig_side;

    // The native-module fixture is a dynamic library and is skipped under TSan
    // for the same reason the shared library is; see there.
    if (config.dynamic_modules and target.result.os.tag != .windows and !options.sanitize_thread) {
        const run_native_test = b.addRunArtifact(client);
        run_native_test.setCwd(b.path("."));
        run_native_test.addArg("test/zig-native.wattle");
        run_native_test.addFileArg2(native_module.getEmittedBin(), .{});
        for (zig_side) |step| run_native_test.step.dependOn(step);
        test_step.dependOn(&run_native_test.step);

        // The sample module, loaded and exercised the way a user's would be.
        // "A sample out-of-tree native module compiles and loads using only the
        // published module interface" is a claim like any other, so it is a
        // step rather than a sentence.
        const run_numarray = b.addRunArtifact(client);
        run_numarray.setCwd(b.path("."));
        run_numarray.addArg("res/examples/native-abstract/test/numarray.wattle");
        run_numarray.addFileArg2(numarray_module.getEmittedBin(), .{});
        for (zig_side) |step| run_numarray.step.dependOn(step);
        test_step.dependOn(&run_numarray.step);

        // The views' worked example, loaded the same way.
        const run_url = b.addRunArtifact(client);
        run_url.setCwd(b.path("."));
        run_url.addArg("res/examples/native-function/test/url.wattle");
        run_url.addFileArg2(url_module.getEmittedBin(), .{});
        for (zig_side) |step| run_url.step.dependOn(step);
        test_step.dependOn(&run_url.step);

        // The event loop's worked example. Its test file skips its own body in
        // a build with no loop, exactly as `test/zig-native.wattle` does, so it
        // is scheduled on the same condition as the other two.
        const run_digest = b.addRunArtifact(client);
        run_digest.setCwd(b.path("."));
        run_digest.addArg("res/examples/native-events/test/digest.wattle");
        run_digest.addFileArg2(digest_module.getEmittedBin(), .{});
        for (zig_side) |step| run_digest.step.dependOn(step);
        test_step.dependOn(&run_digest.step);

        // The three refusals, in the order the loader compares the fields.
        const run_refused = b.addRunArtifact(client);
        run_refused.setCwd(b.path("."));
        run_refused.addArg("test/zig-native-refused.wattle");
        run_refused.addFileArg2(wrong_bits_module.getEmittedBin(), .{});
        run_refused.addFileArg2(wrong_zig_module.getEmittedBin(), .{});
        run_refused.addFileArg2(wrong_api_module.getEmittedBin(), .{});
        for (zig_side) |step| run_refused.step.dependOn(step);
        test_step.dependOn(&run_refused.step);

        // The single-file executable, run with no file beside it. `digest`
        // needs the event loop, and a cross build only builds it.
        if (executable_exe != null and config.ev and target.query.isNative()) {
            const run_executable = b.addRunArtifact(executable_exe.?);
            run_executable.expectStdOutEqual(
                b.fmt("ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad{s}", .{streamEol(b)}),
            );
            for (zig_side) |step| run_executable.step.dependOn(step);
            test_step.dependOn(&run_executable.step);
        }

        module_side = .{
            &run_native_test.step,
            &run_numarray.step,
            &run_url.step,
            &run_digest.step,
            &run_refused.step,
        };
        suites_after = &module_side;
    }

    inline for (test_suites) |suite| {
        if ((!suite.needs_os or !config.reduced_os) and
            (!suite.needs_processes or config.processes))
        {
            const run_suite = b.addRunArtifact(client);
            run_suite.setCwd(b.path("."));
            run_suite.addArg(suite.path);
            if (suite.pty and config.lineedit) {
                if (pty_tool) |tool| run_suite.addArtifactArg2(tool, .{});
            }
            for (suites_after) |step| run_suite.step.dependOn(step);
            test_step.dependOn(&run_suite.step);
        }
    }
}

/// The line editor's module, rooted at `src/client/lineedit.zig`.
///
/// It imports nothing from the runtime, so it is the same module whatever the
/// configuration. The client imports it on every target, and a client built
/// with `lineedit` false references none of it. `lexicon` is the `lexicon`
/// module of the runtime graph it is compiled with, or one of its own where
/// there is no graph.
fn lineeditModule(b: *std.Build, target: std.Build.ResolvedTarget, optimize: std.lang.Optimize, lexicon: *std.Build.Module) *std.Build.Module {
    const module = b.createModule(.{
        .root_source_file = b.path("src/client/lineedit.zig"),
        .target = target,
        .optimize = optimize,
    });
    module.addImport("lexicon", lexicon);
    return module;
}

/// The lexical tables of source, rooted at `src/lexicon.zig`.
fn lexiconModule(b: *std.Build, target: std.Build.ResolvedTarget, optimize: std.lang.Optimize) *std.Build.Module {
    return b.createModule(.{
        .root_source_file = b.path("src/lexicon.zig"),
        .target = target,
        .optimize = optimize,
        .pic = true,
    });
}

/// The C that a native module compiles in and the Zig modules it imports,
/// from `ExecutableNative`.
const NativeC = struct {
    sources: []const std.Build.LazyPath = &.{},
    includes: []const std.Build.LazyPath = &.{},
    flags: []const []const u8 = &.{},
    imports: []const NativeImport = &.{},
};

/// A native module compiled against `graph`: a shared library the loader
/// opens when `static_name` is null, and otherwise an object whose entry
/// symbols carry `static_name`, for linking into a self-contained executable.
/// `c` is compiled into either, and each of its imports is resolved for
/// `target` and `optimize`.
fn nativeCompile(
    b: *std.Build,
    graph: ?RuntimeGraph,
    target: std.Build.ResolvedTarget,
    optimize: std.lang.Optimize,
    options: BuildOptions,
    cfg: Config,
    root: std.Build.LazyPath,
    name: []const u8,
    static_name: ?[]const u8,
    c: NativeC,
) *std.Build.Step.Compile {
    const wattle_module = b.createModule(.{
        .root_source_file = b.path("src/module.zig"),
        .target = target,
        .optimize = optimize,
    });
    configureCModule(wattle_module, target, options, cfg);
    const mod = b.createModule(.{
        .root_source_file = root,
        .target = target,
        .optimize = optimize,
    });
    configureCModule(mod, target, options, cfg);
    for (c.includes) |path| mod.addIncludePath(path);
    for (c.sources) |file| mod.addCSourceFile(.{ .file = file, .flags = c.flags });
    for (c.imports) |import| mod.addImport(import.name, import.module(import.owner, target, optimize));
    if (graph) |g| {
        wattle_module.addImport("abi", g.abi);
        wattle_module.addImport("repr", g.repr);
        wattle_module.addImport("cabi", g.cabi);
        wattle_module.addImport("constants", g.constants);
        if (static_name) |_| {
            const config_module = makeConfigModule(b, blk: {
                var module_cfg = cfg;
                module_cfg.native_module = true;
                module_cfg.static_name = static_name;
                break :blk module_cfg;
            });
            applyFramePointer(config_module, options, optimize);
            wattle_module.addImport("config", config_module);
        } else {
            wattle_module.addImport("config", g.module_config);
        }
        mod.addImport("wattle", wattle_module);
    }
    if (static_name) |_| return b.addObject(.{ .name = name, .root_module = mod });
    const lib = b.addLibrary(.{
        .name = name,
        .linkage = .dynamic,
        .root_module = mod,
    });
    lib.linker_allow_shlib_undefined = true;
    return lib;
}

/// The core image for `target`, made by running a generator built for
/// `boot_host` under `bootConfig`.
fn coreImage(
    b: *std.Build,
    options: BuildOptions,
    target: std.Build.ResolvedTarget,
    boot_host: std.Build.ResolvedTarget,
) std.Build.LazyPath {
    const boot_config = bootConfig(options, target, boot_host);
    const boot_module = b.createModule(.{
        .root_source_file = b.path("src/boot/boot.zig"),
        .target = boot_host,
        .optimize = .debug,
    });
    configureCModule(boot_module, boot_host, options, boot_config);
    // The bootstrap compiler is a build-time tool that runs on the host, not a
    // thing under test, and it is built for the host even when -Dtarget names
    // something else. ThreadSanitizer is dropped from it for that reason and
    // for a practical one: Zig's bundled libtsan needs macOS SDK headers it
    // cannot see, so leaving it on makes -Dsanitize-thread fail on this
    // development machine no matter which target was asked for.
    boot_module.sanitize_thread = null;
    // The generator gets the same subsystems as the runtime, built a second
    // time because they must run on the host -- see `boot_host` in `build` -- and
    // with `bootstrap` set. `src/runtime/corefn.zig` is what reads it: a core
    // nfunction carries its docstring in the generator and not in the runtime,
    // and defines a binding where the runtime only puts a value. `bootConfig`
    // says which fields come from the target and which from the host.
    //
    // The generator could not be anything but Zig: it registers the whole core
    // environment, so it needs every nfunction there is, and an nfunction is a
    // Zig function.
    //
    // It gets its own instance of the graph, built for `boot_host` and carrying
    // `bootstrap = true`, because `corefn.zig` reads that to select which
    // registration shape to emit and the two halves of one build must not
    // disagree about it.
    const boot_graph = makeRuntimeGraph(b, boot_host, .debug, options, boot_config, null);
    if (boot_graph) |g| {
        boot_module.addImport("subsystems", g.subsystems);
        boot_module.addImport("config", g.config);
        boot_module.addImport("host", g.host);
        boot_module.addImport("repr", g.repr);
        boot_module.addImport("constants", g.constants);
    }
    const boot = b.addExecutable(.{ .name = "wattle-boot", .root_module = boot_module });

    // The generator writes the image to a path it is handed rather than to
    // stdout. The output is a marshalled byte stream, and a byte stream through
    // a captured stdout is one text-mode host away from a translated 0x0A.
    const generate_image = b.addRunArtifact(boot);
    generate_image.setCwd(b.path("."));
    generate_image.addArg(".");
    generate_image.addArg("image-out");
    const image = generate_image.addOutputFileArg2("wattle-image.bin", .{});
    generate_image.addFileInput(b.path("src/boot/boot.wattle"));
    generate_image.addFileInput(b.path("src/gum/args.wattle"));
    return image;
}

/// The host side of an in-repository `wattleExecutable` on a cross build: a runtime
/// and a `wattle` client for `host`, compiled under the target's features.
///
/// The configuration is `bootConfig`'s, the one `image_source` was generated
/// under, with `bootstrap` cleared so that the result is a runtime rather
/// than a generator, and with dynamic modules on, because the client loads
/// each native as a shared library to make the image.
fn hostBuilt(
    b: *std.Build,
    options: BuildOptions,
    target: std.Build.ResolvedTarget,
    host: std.Build.ResolvedTarget,
    image_source: std.Build.LazyPath,
) Built {
    var cfg = bootConfig(options, target, host);
    cfg.bootstrap = false;
    cfg.dynamic_modules = true;
    const graph = makeRuntimeGraph(b, host, .debug, options, cfg, image_source) orelse
        @panic("wattleExecutable: a configuration that selects no subsystem has no runtime to link");
    const module = b.createModule(.{
        .root_source_file = b.path("src/client/cli.zig"),
        .target = host,
        .optimize = .debug,
    });
    configureCModule(module, host, options, cfg);
    module.addImport("subsystems", graph.subsystems);
    module.addImport("host", graph.host);
    module.addImport("abi", graph.abi);
    module.addImport("repr", graph.repr);
    module.addImport("constants", graph.constants);
    module.addImport("config", graph.config);
    module.addImport("cabi", graph.cabi);
    module.addImport("lexicon", graph.lexicon);
    module.addImport("lineedit", lineeditModule(b, host, .debug, graph.lexicon));
    const client = b.addExecutable(.{ .name = "wattle-host", .root_module = module });
    // The two settings `build()` gives the client, for the reason given there:
    // a native module resolves into the client's symbol table.
    client.rdynamic = true;
    client.link_gc_sections = false;
    // This client must `dlopen`, whatever `-Dlinkage` says of the target.
    if (host.result.isMuslLibC()) client.linkage = .dynamic;
    return .{
        .b = b,
        .options = options,
        .config = cfg,
        .target = host,
        .optimize = .debug,
        .graph = graph,
        .client = client,
    };
}

/// `wattleExecutable`, over what `build()` recorded for the target and the host.
fn buildExecutable(
    target_side: Built,
    host_side: Built,
    opts: ExecutableOptions,
) *std.Build.Step.Compile {
    const b = target_side.b;
    const hb = host_side.b;

    const module = b.createModule(.{
        .root_source_file = b.path("src/client/executable.zig"),
        .target = target_side.target,
        .optimize = target_side.optimize,
    });
    configureCModule(module, target_side.target, target_side.options, target_side.config);
    const graph = target_side.graph.?;
    module.addImport("subsystems", graph.subsystems);
    module.addImport("host", graph.host);
    module.addImport("abi", graph.abi);
    module.addImport("repr", graph.repr);
    module.addImport("constants", graph.constants);
    module.addImport("config", graph.config);
    module.addImport("lexicon", graph.lexicon);
    module.addImport("lineedit", lineeditModule(b, target_side.target, target_side.optimize, graph.lexicon));
    module.addImport("cabi", graph.cabi);
    if (opts.strip) module.strip = true;

    // `preload.wattle` sits beside a copy of each host library, so it finds
    // them from its own path.
    const preload_files = hb.addWriteFiles();
    var preload: std.ArrayList(u8) = .empty;
    var table: std.ArrayList(u8) = .empty;
    const gpa = b.allocator;
    preload.appendSlice(gpa,
        \\(def dir
        \\  (let [path (dyn *current-file*)]
        \\    (string/slice path 0 (- (length path) (length "preload.wattle")))))
        \\
    ) catch @panic("OOM");
    table.appendSlice(gpa,
        \\pub const Native = struct {
        \\    name: [:0]const u8,
        \\    init: *const fn (*anyopaque, *const anyopaque) callconv(.c) void,
        \\    config: *const fn (*anyopaque, usize) callconv(.c) usize,
        \\};
        \\
        \\pub const natives = [_]Native{
        \\
    ) catch @panic("OOM");
    for (opts.natives) |native| {
        for (native.name) |ch| switch (ch) {
            'a'...'z', 'A'...'Z', '0'...'9', '_', '-' => {},
            else => std.debug.panic("wattleExecutable: native name '{s}' may hold only letters, digits, '_' and '-'", .{native.name}),
        };
        for (native.imports, 0..) |import, i| {
            if (std.mem.eql(u8, import.name, "wattle"))
                std.debug.panic("wattleExecutable: native '{s}' imports a module named 'wattle', which is the name of the module interface", .{native.name});
            for (native.imports[0..i]) |earlier| if (std.mem.eql(u8, import.name, earlier.name))
                std.debug.panic("wattleExecutable: native '{s}' imports '{s}' twice", .{ native.name, import.name });
        }
        const c: NativeC = .{
            .sources = native.c_sources,
            .includes = native.c_includes,
            .flags = native.c_flags,
            .imports = native.imports,
        };
        const library = nativeCompile(
            hb,
            host_side.graph,
            host_side.target,
            host_side.optimize,
            host_side.options,
            host_side.config,
            native.root,
            native.name,
            null,
            c,
        );
        _ = preload_files.addCopyFile(library.getEmittedBin(), b.fmt("{s}.so", .{native.name}));
        preload.appendSlice(gpa, b.fmt(
            "(module/add-native \"{0s}\" (native (string dir \"{0s}.so\")))\n",
            .{native.name},
        )) catch @panic("OOM");

        const object = nativeCompile(
            b,
            graph,
            target_side.target,
            target_side.optimize,
            target_side.options,
            target_side.config,
            native.root,
            native.name,
            native.name,
            c,
        );
        module.addObject(object);
        table.appendSlice(gpa, b.fmt(
            \\    .{{
            \\        .name = "{0s}",
            \\        .init = @extern(*const fn (*anyopaque, *const anyopaque) callconv(.c) void, .{{ .name = "_wattle_init_{0s}" }}),
            \\        .config = @extern(*const fn (*anyopaque, usize) callconv(.c) usize, .{{ .name = "_wattle_mod_config_{0s}" }}),
            \\    }},
            \\
        , .{native.name})) catch @panic("OOM");
    }
    table.appendSlice(gpa, "};\n") catch @panic("OOM");

    // `-l` rather than `-e`, because a generated path is a file argument and
    // cannot be spliced into an expression; `build img` imports the library
    // before it compiles the program, so the natives are added first. The
    // dependency file lists each file read during the compilation, so an edit
    // to an imported module makes the image again.
    const make_image = hb.addRunArtifact(host_side.client);
    make_image.setName(b.fmt("make image ({s})", .{opts.name}));
    make_image.addArgs(&.{ "build", "img", "--depfile" });
    _ = make_image.addDepFileOutputArg2(b.fmt("{s}.d", .{opts.name}), .{});
    // The label is an argument, so a new label makes the image again.
    if (opts.build_version) |label| make_image.addArgs(&.{ "--build-version", label });
    make_image.addArg("-l");
    make_image.addFileArg2(preload_files.add("preload.wattle", preload.items), .{});
    make_image.addFileArg2(opts.source, .{});
    const image = make_image.addOutputFileArg2(b.fmt("{s}.wimage", .{opts.name}), .{});

    module.addAnonymousImport("executable_image", .{ .root_source_file = image });
    module.addAnonymousImport("executable_natives", .{
        .root_source_file = b.addWriteFiles().add("natives.zig", table.items),
    });
    const exe = b.addExecutable(.{ .name = opts.name, .root_module = module });
    applyLinkage(exe, target_side.options, target_side.target);
    return exe;
}

/// Installs every entry of `src/` under `<dir>/src`.
fn installSource(b: *std.Build, dir: std.Build.InstallDir) void {
    const io = b.graph.io;
    // The configure cache reruns this function only when `src/` gains, loses
    // or renames an entry.
    b.dependOnDirectoryContents(b.path("src"));
    var src = b.root.root_dir.handle.openDir(io, "src", .{ .iterate = true }) catch |err| {
        std.debug.panic("build.zig: cannot open src/: {t}", .{err});
    };
    defer src.close(io);

    var it = src.iterate();
    while (it.next(io) catch null) |entry| {
        const path = b.pathJoin(&.{ "src", entry.name });
        switch (entry.kind) {
            .directory => b.installDirectory(.{ .source_dir = b.path(path), .install_dir = dir, .install_subdir = path }),
            .file => b.getInstallStep().dependOn(&b.addInstallFileWithDir(b.path(path), dir, path).step),
            else => {},
        }
    }
}

/// Whether the build root is the repository, which has `test/`, rather than the
/// package a consumer fetches or the copy installed under `share/wattle`, which
/// do not.
fn hasTests(b: *std.Build) bool {
    b.dependOnDirectoryContents(b.path("."));
    b.root.root_dir.handle.access(b.graph.io, "test", .{}) catch return false;
    return true;
}

/// Every file-scope alias is used by the file that declares it.
///
/// Zig rejects an unused *local*; a container-level declaration is never
/// checked, so `const io = @import("io.zig");` outlives the last call that
/// needed it and nothing says so.
///
/// The rule is deliberately narrow. It looks only at a non-`pub` `const` whose
/// entire right-hand side is one token -- an `@import`, a dotted path, or a
/// literal -- and asks whether its name appears anywhere else in its own file,
/// **comments and string literals blanked first**. Widening it past one token
/// would start reading expressions, and an expression can have an effect worth
/// keeping.
///
/// It is not only about imports: `const chunk_bits = 32;` in
/// `compiler/regalloc.zig` is the shape no sweep for an `@import` would find.
fn checkAliasesUsed(b: *std.Build) void {
    for ([_][]const u8{ "src", "test" }) |root| checkAliasesIn(b, root);
}

fn checkAliasesIn(b: *std.Build, path: []const u8) void {
    const io = b.graph.io;
    // The directory and each file read below are configure dependencies, so a
    // new, removed or edited file reruns the check.
    b.dependOnDirectoryContents(b.path(path));
    var dir = b.root.root_dir.handle.openDir(io, path, .{ .iterate = true }) catch |err| {
        std.debug.panic("build.zig: cannot open {s}/: {t}", .{ path, err });
    };
    defer dir.close(io);

    var it = dir.iterate();
    while (it.next(io) catch null) |entry| {
        const child = b.pathJoin(&.{ path, entry.name });
        switch (entry.kind) {
            .directory => checkAliasesIn(b, child),
            .file => if (std.mem.endsWith(u8, entry.name, ".zig")) checkAliasesInFile(b, child),
            else => {},
        }
    }
}

fn checkAliasesInFile(b: *std.Build, path: []const u8) void {
    b.dependOnFileContents(b.path(path));
    const text = b.root.root_dir.handle.readFileAlloc(
        b.graph.io,
        path,
        b.allocator,
        std.Io.Limit.limited(4 << 20),
    ) catch |err| std.debug.panic("build.zig: cannot read {s}: {t}", .{ path, err });

    // Comments are stripped before counting. A one-letter alias otherwise finds
    // itself everywhere -- `test/vm_state.zig`'s unused `const c = @import(
    // "cabi")` was held alive by the `c` inside a `[*c]Vm` written in a comment,
    // which is exactly the reader-facing prose this check exists to stop
    // standing in for a real dependency.
    const code = stripLineComments(b, text);

    var lines = std.mem.splitScalar(u8, text, '\n');
    while (lines.next()) |line| {
        const name = aliasDeclared(line) orelse continue;
        if (countIdentifier(code, name) > 1) continue;
        std.debug.panic(
            "build.zig: {s} declares `{s}` and never uses it. A file-scope alias " ++
                "is not checked by the compiler, so delete it rather than leaving it " ++
                "to name a dependency the file no longer has.",
            .{ path, name },
        );
    }
}

/// The name a line declares as a plain alias, or null if it is anything else.
/// `text` with every `//` comment **and every string literal's contents**
/// blanked. Zig has no block comments, so a line scanner is the whole of it.
///
/// The string contents go for the same reason the comments do: they are not
/// code, and counting them made the check miss what it exists to find.
/// `const options = @import("options");` used to count *two* occurrences of
/// `options` -- the declaration and the name inside its own import -- so a
/// file that never read `options.anything` still passed, and nine of those had
/// accumulated by the time the string blanking landed.
fn stripLineComments(b: *std.Build, text: []const u8) []const u8 {
    const out = b.allocator.dupe(u8, text) catch @panic("OOM");
    var i: usize = 0;
    var in_string = false;
    while (i < out.len) : (i += 1) {
        switch (out[i]) {
            '\n' => in_string = false,
            '\\' => if (in_string) {
                out[i] = ' ';
                if (i + 1 < out.len) {
                    i += 1;
                    out[i] = ' ';
                }
            },
            '"' => in_string = !in_string,
            '/' => if (!in_string and i + 1 < out.len and out[i + 1] == '/') {
                while (i < out.len and out[i] != '\n') : (i += 1) out[i] = ' ';
            },
            else => if (in_string) {
                out[i] = ' ';
            },
        }
    }
    return out;
}

fn aliasDeclared(line: []const u8) ?[]const u8 {
    if (!std.mem.startsWith(u8, line, "const ")) return null;
    if (!std.mem.endsWith(u8, line, ";")) return null;
    const eq = std.mem.indexOf(u8, line, " = ") orelse return null;
    const name = line["const ".len..eq];
    for (name) |ch| if (!isIdentifierChar(ch)) return null;
    if (name.len == 0) return null;

    const rhs = line[eq + " = ".len .. line.len - 1];
    if (std.mem.startsWith(u8, rhs, "@import(")) {
        // `@import("x.zig")` and `@import("x.zig").Member` alike; anything with
        // a call or an operator after it is an expression, not an alias.
        const rest = rhs["@import(".len..];
        const close = std.mem.indexOfScalar(u8, rest, ')') orelse return null;
        for (rest[close + 1 ..]) |ch| if (!isIdentifierChar(ch) and ch != '.') return null;
        return name;
    }
    for (rhs) |ch| if (!isIdentifierChar(ch) and ch != '.') return null;
    return if (rhs.len == 0) null else name;
}

fn isIdentifierChar(ch: u8) bool {
    return ch == '_' or std.ascii.isAlphanumeric(ch);
}

/// How many times `name` appears in `text` as a whole identifier, **not
/// counting a member reference**.
///
/// A file-scope alias is used as `name.field`, `name(...)` or bare; it is never
/// reached as `.name`, so an occurrence preceded by a dot is somebody else's
/// field, enum literal or method. That distinction is what the check was
/// missing for `const c = @import("cabi")`: every `callconv(.c)` in the file
/// counted as a use of `c`, so a file that had stopped calling libc entirely
/// still passed, and four of those had accumulated.
fn countIdentifier(text: []const u8, name: []const u8) usize {
    var count: usize = 0;
    var i: usize = 0;
    while (std.mem.indexOfPos(u8, text, i, name)) |at| {
        i = at + name.len;
        // A `.` before the name means a member reference -- unless it is the
        // second dot of a range, where `arr[0..c.strlen(s)]` really is a use of
        // `c`. That case cost one false positive on the first run of this
        // check, which is the whole reason the condition is not just `!= '.'`.
        const dotted = text[at - 1] == '.' and !(at >= 2 and text[at - 2] == '.');
        const before_ok = at == 0 or (!isIdentifierChar(text[at - 1]) and !dotted);
        const after_ok = i == text.len or !isIdentifierChar(text[i]);
        if (before_ok and after_ok) count += 1;
    }
    return count;
}

/// Every `test/*.zig` that is a contract must be named in `test/contracts.zig`.
///
/// Forget the line and **the tree is green with a contract that never runs**.
/// Nothing else would say so: the driver never heard of it, and a file nobody
/// compiles produces no diagnostic. A check that runs before the first build is
/// worth more than a paragraph that runs before the first mistake, and it costs
/// one directory read.
///
/// Deliberately crude, in the way `checkJumpTransparency` was: a substring
/// search for the file's name in the driver's source. It cannot tell a live
/// entry from one inside a comment, and it does not need to — what it is
/// looking for is a file nobody has mentioned at all.
fn checkContractsListed(b: *std.Build) void {
    // Not contracts: the driver itself and the shared helpers.
    const exempt = [_][]const u8{ "contracts.zig", "harness.zig", "fuzz.zig", "expect.zig" };

    const io = b.graph.io;
    // The driver's text and the entries of `test/` are configure dependencies,
    // so adding a contract or editing the driver reruns the check.
    b.dependOnFileContents(b.path("test/contracts.zig"));
    b.dependOnDirectoryContents(b.path("test"));
    const driver = b.root.root_dir.handle.readFileAlloc(
        io,
        "test/contracts.zig",
        b.allocator,
        std.Io.Limit.limited(1 << 20),
    ) catch |err| std.debug.panic("build.zig: cannot read test/contracts.zig: {t}", .{err});

    var dir = b.root.root_dir.handle.openDir(io, "test", .{ .iterate = true }) catch |err| {
        std.debug.panic("build.zig: cannot open test/: {t}", .{err});
    };
    defer dir.close(io);

    var it = dir.iterate();
    while (it.next(io) catch null) |entry| {
        if (entry.kind != .file) continue;
        if (!std.mem.endsWith(u8, entry.name, ".zig")) continue;
        for (exempt) |name| {
            if (std.mem.eql(u8, entry.name, name)) break;
        } else {
            if (std.mem.indexOf(u8, driver, entry.name) == null) {
                std.debug.panic(
                    "build.zig: test/{s} is a contract that test/contracts.zig does not list, " ++
                        "so nothing runs it. Add it there, or to `exempt` in checkContractsListed " ++
                        "if it is not a contract.",
                    .{entry.name},
                );
            }
        }
    }
}

/// Install a test artifact under `<prefix>/test` when -Dinstall-tests is set.
///
/// `zig build test` runs what it builds, which is impossible when the target is
/// not the host. Installing the artifacts lets a cross-compiled build be
/// carried to the target machine and run there. Without the option an install
/// carries `wattle`, the libraries and the two man pages, and nothing else.
fn installTest(b: *std.Build, options: BuildOptions, exe: *std.Build.Step.Compile) void {
    if (!options.install_tests) return;
    const install = b.addInstallArtifact(exe, .{
        .dest_dir = .{ .override = .{ .custom = "test" } },
    });
    b.getInstallStep().dependOn(&install.step);
}

/// Install a native-module or module-load fixture under `<prefix>/test` when
/// -Dinstall-tests is set and the runtime loads dynamic modules.
///
/// A runtime built without `dynamic_modules` loads no fixture, and a WASI
/// build, which never has it, cannot link a fixture as a shared library.
fn installModuleTest(b: *std.Build, options: BuildOptions, config: Config, lib: *std.Build.Step.Compile) void {
    if (!config.dynamic_modules) return;
    installTest(b, options, lib);
}

fn addCliChecks(
    b: *std.Build,
    test_step: *std.Build.Step,
    zig_client: *std.Build.Step.Compile,
    label: []const u8,
    reduced_os: bool,
    processes: bool,
) void {
    const clients = [_]*std.Build.Step.Compile{zig_client};
    for (clients) |client| {
        const eval = b.addRunArtifact(client);
        eval.addArgs(&.{ "-e", "(prin (+ 20 22))" });
        eval.expectStdOutEqual("42");
        test_step.dependOn(&eval.step);

        const file = b.addRunArtifact(client);
        file.setCwd(b.path("."));
        file.addArg("test/zig-cli-input.wattle");
        file.expectStdOutEqual("file-ok");
        test_step.dependOn(&file.step);

        const script_args = b.addRunArtifact(client);
        script_args.setCwd(b.path("."));
        script_args.addArgs(&.{ "test/zig-cli-args.wattle", "-q", "--name=x", "--", "y" });
        script_args.expectStdOutEqual("test/zig-cli-args.wattle -q --name=x -- y");
        test_step.dependOn(&script_args.step);

        const evals = b.addRunArtifact(client);
        evals.addArgs(&.{ "-e", "(prin 1)", "--eval=(prin 2)" });
        evals.expectStdOutEqual("12");
        test_step.dependOn(&evals.step);

        const run_sub = b.addRunArtifact(client);
        run_sub.addArgs(&.{ "run", "-e", "(prin 3)" });
        run_sub.expectStdOutEqual("3");
        test_step.dependOn(&run_sub.step);

        const version_flag = b.addRunArtifact(client);
        version_flag.addArg("--version");
        version_flag.expectStdOutMatch(label);
        test_step.dependOn(&version_flag.step);

        const check_ok = b.addRunArtifact(client);
        check_ok.setCwd(b.path("."));
        check_ok.addArgs(&.{ "check", "test/zig-cli-input.wattle" });
        check_ok.expectStdOutEqual("");
        test_step.dependOn(&check_ok.step);

        // A script that does not exist is reported as one line, whichever
        // subcommand reads it. `check` follows its own rule for the status.
        const missing_file = b.fmt("error: could not find file no-such-script.wattle{s}", .{streamEol(b)});
        const run_nofile = b.addRunArtifact(client);
        run_nofile.addArgs(&.{ "run", "no-such-script.wattle" });
        run_nofile.expectExitCode(1);
        run_nofile.expectStdErrEqual(missing_file);
        test_step.dependOn(&run_nofile.step);

        const implicit_nofile = b.addRunArtifact(client);
        implicit_nofile.addArgs(&.{"no-such-script.wattle"});
        implicit_nofile.expectExitCode(1);
        implicit_nofile.expectStdErrEqual(missing_file);
        test_step.dependOn(&implicit_nofile.step);

        const build_nofile = b.addRunArtifact(client);
        build_nofile.addArgs(&.{ "build", "img", "no-such-script.wattle" });
        build_nofile.expectExitCode(1);
        build_nofile.expectStdErrEqual(missing_file);
        test_step.dependOn(&build_nofile.step);

        const check_nofile = b.addRunArtifact(client);
        check_nofile.addArgs(&.{ "check", "no-such-script.wattle" });
        check_nofile.expectExitCode(0);
        check_nofile.expectStdErrEqual(missing_file);
        test_step.dependOn(&check_nofile.step);

        const check_bail_nofile = b.addRunArtifact(client);
        check_bail_nofile.addArgs(&.{ "check", "--bail", "no-such-script.wattle" });
        check_bail_nofile.expectExitCode(1);
        check_bail_nofile.expectStdErrEqual(missing_file);
        test_step.dependOn(&check_bail_nofile.step);

        const build_missing = b.addRunArtifact(client);
        build_missing.addArgs(&.{ "build", "img" });
        build_missing.expectExitCode(1);
        build_missing.expectStdErrMatch("source is required");
        test_step.dependOn(&build_missing.step);

        const apps_missing = b.addRunArtifact(client);
        // The prefix is given because the environment of a run may set none, and
        // the check for a prefix comes before the check for an application script.
        // A reduced-OS build refuses every `apps` command before either check.
        apps_missing.addArgs(&.{ "-p", "no-such-prefix", "apps", "install" });
        apps_missing.expectExitCode(1);
        apps_missing.expectStdErrMatch(if (reduced_os)
            "apps install is not supported with reduced os"
        else
            "application must contain hooks.wattle, hooks/init.wattle or an info.edn");
        test_step.dependOn(&apps_missing.step);

        // A build without `os/spawn` refuses the two commands that run a
        // process, and the message names what the build lacks: reduced OS,
        // which has no `os/stat` either, or processes alone.
        if (reduced_os or !processes) {
            const lacks = if (reduced_os) "with reduced os" else "without processes";
            const test_refused = b.addRunArtifact(client);
            test_refused.addArgs(&.{"test"});
            test_refused.expectExitCode(1);
            test_refused.expectStdErrEqual(b.fmt("test is not supported {s}{s}", .{ lacks, streamEol(b) }));
            test_step.dependOn(&test_refused.step);

            const build_refused = b.addRunArtifact(client);
            build_refused.addArgs(&.{ "build", "exe" });
            build_refused.expectExitCode(1);
            build_refused.expectStdErrEqual(b.fmt("build exe is not supported {s}{s}", .{ lacks, streamEol(b) }));
            test_step.dependOn(&build_refused.step);
        }

        const apps_help = b.addRunArtifact(client);
        apps_help.addArgs(&.{ "help", "apps", "remove" });
        apps_help.expectStdOutMatch("Remove an application by name.");
        test_step.dependOn(&apps_help.step);

        const help_nested = b.addRunArtifact(client);
        help_nested.addArgs(&.{ "help", "build", "img" });
        help_nested.expectStdOutMatch("Compile a source file into an image.");
        test_step.dependOn(&help_nested.step);

        const unknown = b.addRunArtifact(client);
        unknown.addArg("--nope");
        unknown.expectExitCode(1);
        unknown.expectStdErrMatch("unrecognized option '--nope'");
        test_step.dependOn(&unknown.step);

        const help = b.addRunArtifact(client);
        help.addArg("--help");
        help.expectStdOutMatch("Options:");
        test_step.dependOn(&help.step);

        const failure = b.addRunArtifact(client);
        failure.addArgs(&.{ "-e", "(error \"cli-error\")" });
        failure.expectExitCode(1);
        failure.expectStdErrMatch("cli-error");
        test_step.dependOn(&failure.step);
    }

    const repl = b.addRunArtifact(zig_client);
    repl.setStdIn(.{ .bytes = "(+ 1 2)\n" });
    repl.expectStdOutMatch("3");
    repl.expectStdOutMatch(b.fmt("Wattle {s} ", .{label}));
    repl.expectStdErrMatch("repl:1:>");
    test_step.dependOn(&repl.step);
}

fn readOptions(b: *std.Build) BuildOptions {
    // The range depends on the target, so `resolveConfig` checks it.
    const pointer_shift = b.option(i32, "nanbox-pointer-shift", "Override the NaN-box pointer shift (0 through 2 on aarch64, 0 elsewhere)");

    const options: BuildOptions = .{
        .install_tests = b.option(bool, "install-tests", "Also install the contract and fuzz drivers, the runtime-test executable, the line-editor tools and the native-module and module-load fixtures under <prefix>/test, so a cross-compiled build can be run on another machine") orelse false,
        .sanitize_thread = b.option(bool, "sanitize-thread", "Build with ThreadSanitizer, for the threaded-abstract and event-loop paths") orelse false,
        .single_threaded = b.option(bool, "single-threaded", "Build without thread-local VM state") orelse false,
        .omit_frame_pointer = b.option(bool, "omit-frame-pointer", "Omit the frame pointer: unset omits it in ReleaseFast and keeps it in Debug, ReleaseSafe and ReleaseSmall, true omits it in every mode, false keeps it in every mode"),
        .strip = b.option(bool, "strip", "Strip debug information and the static symbol table from the wattle executable. The symbols a native module resolves against stay") orelse false,
        .nanbox = b.option(bool, "nanbox", "Use the NaN-boxed value representation: unset takes the target's default, true forces NaN boxing on any target, false selects the tagged layout"),
        .nanbox_pointer_shift = pointer_shift,
        .dynamic_modules = b.option(bool, "dynamic-modules", "Enable dynamic native modules: unset enables them except on WASI and under -Dlinkage=static on a musl target"),
        .linkage = b.option(std.lang.LinkMode, "linkage", "Link the executables dynamically (the default) or statically. A dynamic musl executable needs /lib/ld-musl-<arch>.so.1 at run time; a static one loads no native module"),
        .docstrings = b.option(bool, "docstrings", "Include documentation strings") orelse true,
        .sourcemaps = b.option(bool, "sourcemaps", "Include source maps") orelse true,
        .wasm_image = b.option(bool, "wasm-image", "Build res/examples/web-repl as a runtime that loads an image: no parser, compiler, docstrings or source maps, and an entry point that runs an image") orelse false,
        .reduced_os = b.option(bool, "reduced-os", "Build the reduced OS library") orelse false,
        .assembler = b.option(bool, "assembler", "Enable the assembler") orelse true,
        .peg = b.option(bool, "peg", "Enable PEG support") orelse true,
        .int_types = b.option(bool, "int-types", "Enable integer abstract types") orelse true,
        .prf = b.option(bool, "prf", "Hash strings and symbols with the keyed half-SipHash") orelse false,
        .net = b.option(bool, "net", "Enable networking") orelse true,
        .ipv6 = b.option(bool, "ipv6", "Enable IPv6") orelse true,
        .ev = b.option(bool, "ev", "Enable the event loop") orelse true,
        .processes = b.option(bool, "processes", "Enable process APIs") orelse true,
        .umask = b.option(bool, "umask", "Enable umask support") orelse true,
        .realpath = b.option(bool, "realpath", "Enable realpath support") orelse true,
        .epoll = b.option(bool, "epoll", "Enable the epoll backend") orelse true,
        .kqueue = b.option(bool, "kqueue", "Enable the kqueue backend") orelse true,
        .interpreter_interrupt = b.option(bool, "interpreter-interrupt", "Enable interpreter interrupts") orelse true,
        .ffi = b.option(bool, "ffi", "Enable FFI") orelse true,
        .ffi_jit = b.option(bool, "ffi-jit", "Enable the FFI JIT") orelse true,
        .cryptorand = b.option(bool, "cryptorand", "Enable cryptographic random bytes") orelse true,
        .lineedit = b.option(bool, "lineedit", "Enable the REPL's line editor: off selects the plain line reader") orelse true,
        .recursion_guard = b.option(i32, "recursion-guard", "Native recursion guard (default 1024, or 512 on wasm)"),
        .max_proto_depth = b.option(i32, "max-proto-depth", "Maximum prototype lookup depth") orelse 200,
        .max_macro_expand = b.option(i32, "max-macro-expand", "Maximum macro expansion depth") orelse 200,
        .stack_max = b.option(i32, "stack-max", "Maximum Wattle stack size") orelse 0x7fffffff,
        // `os/which` and `os/arch` overrides. A build option rather than a
        // macro, because no header is installed for a user to edit.
        .fiber_stack_shuffle = b.option(bool, "fiber-stack-shuffle", "Move every fiber's stack on every frame push, so a pointer kept across one is a use-after-free the allocator can see") orelse false,
        .os_name = b.option([]const u8, "os-name", "Override the keyword os/which reports"),
        .arch_name = b.option([]const u8, "arch-name", "Override the keyword os/arch reports"),
        .version = versionLabel(b),
    };

    if (options.recursion_guard) |guard| {
        if (guard < 10 or guard > 8000) @panic("-Drecursion-guard must be between 10 and 8000");
    }
    if (options.max_proto_depth < 10 or options.max_proto_depth > 8000)
        @panic("-Dmax-proto-depth must be between 10 and 8000");
    if (options.max_macro_expand < 1 or options.max_macro_expand > 8000)
        @panic("-Dmax-macro-expand must be between 1 and 8000");
    if (options.stack_max < 8096)
        @panic("-Dstack-max must be at least 8096");

    return options;
}

/// Returns the version label: `version` for a release, and `DEVEL-` and the
/// commit's abbreviated hash otherwise.
///
/// `git describe --dirty` appends `-dirty` where a tracked file differs from
/// the commit, and `--match=NONE` excludes every tag, so a tagged commit still
/// gives a hash. A build root without `.git`, or a `git` that fails, gives
/// `DEVEL` alone.
///
/// In a build root with `.git`, this function poisons the configure cache, so
/// every build reruns `build.zig`. The output of `git describe --dirty` depends
/// on every tracked file, which the cache cannot track.
fn versionLabel(b: *std.Build) []const u8 {
    if (!std.mem.eql(u8, version, "DEVEL")) return version;
    b.dependOnDirectoryContents(b.path("."));
    b.root.root_dir.handle.access(b.graph.io, ".git", .{}) catch return version;
    b.graph.poisonCache();
    var code: u8 = undefined;
    const argv = [_][]const u8{
        "git",
        "-C",
        b.root.root_dir.path orelse ".",
        "describe",
        "--always",
        "--dirty",
        "--abbrev=7",
        "--match=NONE",
    };
    const out = b.runAllowFail(&argv, &code, .ignore) catch return version;
    const hash = std.mem.trim(u8, out, " \r\n");
    if (hash.len == 0) return version;
    return b.fmt("DEVEL-{s}", .{hash});
}

/// Which of the three value representations this build compiles.
///
/// `resolveConfig` picks one from `-Dnanbox` and the target; no build option
/// names a representation directly.
const ValueRepr = enum { nanbox_64, nanbox_32, tagged };

/// What the build set, as comptime facts for `@import("config")`.
///
/// This struct is where configuration is *resolved*. A file reads
/// `config.<name>`; nothing asks a translation what it was compiled with.
///
/// **The fields are positives, and the build options they come from are a
/// mixture.** A `-D` flag names the feature (`-Dpeg`, `-Dev`), but the clause
/// that determines whether the subsystem exists also folds in the target and
/// the other options -- the event loop is off on a single-threaded build and
/// under Emscripten, epoll exists only on Linux, kqueue only on the BSDs. Each
/// such clause is written out below beside the field it sets, because the
/// derivation is what a reader needs and `options.<name>` alone is not it.
///
/// Target endianness and operating system come from `builtin` at call sites.
const Config = struct {
    /// Whether this compilation is the image generator rather than the
    /// runtime. `bootConfig` sets it. A core nfunction table carries docstrings
    /// in the generator and not in the runtime, and `src/runtime/corefn.zig`
    /// reads it to select.
    bootstrap: bool,
    /// Whether this compilation is a native module rather than the runtime.
    ///
    /// `raise.zig` and `abstract_type.zig` are compiled into both, and the
    /// difference is not a feature: inside the runtime a raise reaches
    /// `signal.zig` by import, and inside a module the same call goes through
    /// `interface.rt`, because the runtime is on the other side of a `dlopen`.
    /// `raise.zig` carries both arms and picks on this.
    native_module: bool,
    /// The name a native module linked into an executable is registered
    /// under, or null for a module the loader opens.
    ///
    /// `module.entry` appends it to the two symbols it exports, so that the
    /// natives `wattleExecutable` links into one binary do not collide.
    static_name: ?[]const u8 = null,
    docstrings: bool,
    sourcemaps: bool,
    /// Whether the runtime compiles the parser and the compiler. The image
    /// generator always does, because it compiles `boot.wattle`; `bootConfig`
    /// sets it.
    compiler: bool,
    dynamic_modules: bool,
    assembler: bool,
    peg: bool,
    int_types: bool,
    prf: bool,
    ev: bool,
    net: bool,
    ffi: bool,
    ffi_jit: bool,
    cryptorand: bool,
    reduced_os: bool,
    processes: bool,
    realpath: bool,
    umask: bool,
    ev_epoll: bool,
    ev_kqueue: bool,
    ev_poll: bool,
    ipv6: bool,

    /// Whether the client edits a line on the terminal. `-Dlineedit` sets it,
    /// and a wasm target turns it off, because the client there has no
    /// terminal to edit on. Independent of `ev`: without the loop the editor
    /// reads with a blocking read.
    lineedit: bool,

    /// Two facts a dozen files read. They are fields for the same reason the
    /// rest are: configuration is resolved here, so a file that needs to know
    /// whether this build has threads asks `config`, not the preprocessor and
    /// not a translated constant.
    single_threaded: bool,
    interpreter_interrupt: bool,

    /// Wattle's version label, the build name and the four limits, which the
    /// runtime reads as `config` fields: `env.zig` publishes `wattle/version`
    /// and `wattle/build`, and the limits are read at nineteen, eleven, one
    /// and two sites.
    version: []const u8,
    build_name: []const u8,
    recursion_guard: i32,
    max_proto_depth: i32,
    max_macro_expand: i32,
    stack_max: i32,

    /// Whether the target is 64-bit. A field rather than `@sizeOf(usize)` at
    /// the call site because `test/ffi_layout.zig` says
    /// why: a contract needs "the same input the subject reads, rather than
    /// the subject's answer, and rather than `@sizeOf(usize)`, which is a
    /// different question that happens to agree here".
    bits64: bool,
    value_repr: ValueRepr,
    nanbox_pointer_shift: i32,
    os_name: ?[]const u8,
    arch_name: ?[]const u8,

    /// Features enabled in every build, with no corresponding `-D` options.
    spawn: bool = true,
    symlinks: bool = true,
    locales: bool = true,

    /// Move every fiber's stack on every frame push, so that a pointer kept
    /// across one becomes a use-after-free the allocator can see.
    ///
    /// **It is an option rather than a pinned constant because a comptime-false
    /// constant is code nothing type-checks**, and this one was not: the arm
    /// held a slice of an optional many-pointer with no `.?`, which no
    /// configuration could compile. `-Dfiber-stack-shuffle=true` is in the
    /// acceptance matrix as a build entry for that reason.
    ///
    /// Not wired to `builtin.mode == .debug`: that would reallocate the fiber
    /// stack on every frame push in every Debug build, which is not what a
    /// Debug build is for.
    debug: bool = false,
};

/// The one derivation: what the `-D` options and the target together determine.
///
/// Every comptime fact a file reads as `config.<name>` is answered here and
/// nowhere else, so a file cannot be compiled under one answer and guarded
/// under another.
fn resolveConfig(options: BuildOptions, target: std.Build.ResolvedTarget) Config {
    const os = target.result.os.tag;
    const emscripten = os == .emscripten;
    const linux = os == .linux;
    const bsd = switch (os) {
        .freebsd, .openbsd, .netbsd, .dragonfly => true,
        else => false,
    };
    const apple = switch (os) {
        .macos, .ios, .tvos, .watchos, .visionos => true,
        else => false,
    };
    const windows = os == .windows;
    // A wasm32-wasi program is a command-line tool with one thread, and cannot
    // load a library, start a process or set a file-creation mask. The target
    // turns those features off, together with the event loop, FFI and
    // networking as Emscripten does, so `-Dtarget=wasm32-wasi` needs no other
    // flag.
    const wasi = os == .wasi;
    // Every wasm target, not only WASI: the call-stack limit the guard below
    // is sized for is the host's, and every wasm host has one.
    const wasm_target = target.result.cpu.arch.isWasm();
    const single_threaded = options.single_threaded or wasi;

    // The event loop needs threads and needs a host that has them, so
    // `-Dev=true` is necessary and not sufficient: a single-threaded build, an
    // Emscripten target and a WASI target each turn it off on their own.
    const ev = options.ev and !single_threaded and !emscripten and !wasi;
    // FFI is unavailable on Emscripten and WASI.
    const ffi = options.ffi and !emscripten and !wasi;
    // Epoll is a Linux backend.
    const ev_epoll = linux and options.epoll;
    // Kqueue is a BSD and Apple backend.
    const ev_kqueue = (bsd or apple) and options.kqueue;

    // NaN boxing defaults to every 32-bit target and three 64-bit architectures
    // whose user-space addresses fit in 47 bits. A NaN-boxed 64-bit value keeps
    // a pointer in the low 47 bits of a double's payload, and the tag is ORed
    // over what sits above them by `nanbox64.fromPointer` in
    // `src/api/repr.zig`, so an architecture that uses those bits loses them
    // with no diagnostic: nothing checks a pointer's high bits, and
    // `registry.checkPointerAlign` checks only the low ones. Every other
    // 64-bit architecture therefore takes the tagged layout, and
    // `-Dnanbox=true` is what overrides that.
    const bits64 = target.result.ptrBitWidth() == 64;
    const nanbox = options.nanbox orelse (!bits64 or switch (target.result.cpu.arch) {
        .x86_64, .aarch64, .riscv64 => true,
        else => false,
    });

    // The shift discards the low bits of a wrapped pointer, and an nfunction's
    // address is wrapped, so the shift cannot exceed the alignment every
    // function address has. A64 instructions are 4 bytes, so on aarch64 that
    // is two bits. No other target is given a nonzero ceiling.
    const aarch64 = target.result.cpu.arch == .aarch64;
    const shift_ceiling: i32 = if (aarch64) 2 else 0;
    if (options.nanbox_pointer_shift) |shift| {
        if (shift < 0) @panic("-Dnanbox-pointer-shift cannot be negative");
        if (shift > shift_ceiling) std.debug.panic(
            "-Dnanbox-pointer-shift={d} is above {d}, the ceiling for {s}. The shift " ++
                "discards the low bits of an nfunction's address, so it cannot exceed " ++
                "the alignment of every function address: A64 instructions are 4 " ++
                "bytes, so the ceiling is 2 on aarch64 and 0 on every other target.",
            .{ shift, shift_ceiling, @tagName(target.result.cpu.arch) },
        );
    }

    return .{
        .bootstrap = false,
        .native_module = false,
        .debug = options.fiber_stack_shuffle,
        .docstrings = options.docstrings,
        .sourcemaps = options.sourcemaps,
        .compiler = options.compiler,
        .dynamic_modules = !wasi and (options.dynamic_modules orelse !staticExecutable(options, target)),
        .assembler = options.assembler,
        .peg = options.peg,
        .int_types = options.int_types,
        .prf = options.prf,
        .ev = ev,
        // Every socket operation suspends on the loop, so the socket layer
        // needs it.
        .net = ev and options.net and !emscripten and !wasi,
        .ffi = ffi,
        // The FFI JIT requires FFI support.
        .ffi_jit = ffi and options.ffi_jit,
        .cryptorand = options.cryptorand,
        .lineedit = options.lineedit and !wasm_target,
        .reduced_os = options.reduced_os,
        .processes = options.processes and !wasi,
        .realpath = options.realpath,
        .umask = options.umask and !wasi,
        .ev_epoll = ev_epoll,
        .ev_kqueue = ev_kqueue,
        // Poll is the fallback: everything that is not Windows and has
        // neither epoll nor kqueue.
        .ev_poll = !windows and !ev_epoll and !ev_kqueue,
        .ipv6 = options.ipv6,
        .bits64 = bits64,
        // A target that does not NaN-box gets the tagged struct; otherwise the
        // pointer width picks between the two NaN-boxed unions.
        .value_repr = if (!nanbox)
            .tagged
        else if (bits64)
            .nanbox_64
        else
            .nanbox_32,
        // aarch64 that is **not** Apple, because aarch64 macOS uses the same
        // 47-bit userland address space as amd64 and so needs no shift. The
        // option overrides it within `shift_ceiling`. Carried as a number
        // rather than a predicate because `registry.zig` compares it to zero.
        //
        // **This clause was once written inverted** — `apple and aarch64` — and
        // `registry.checkPointerAlign` guarded on this field while masking with
        // the shift itself. On aarch64 Linux the guard returned early and the
        // alignment check was off on the only targets that shift; on aarch64
        // macOS it ran with a zero mask and checked nothing. One derivation is
        // what closes that.
        .nanbox_pointer_shift = options.nanbox_pointer_shift orelse
            if (!apple and aarch64) 2 else 0,
        .os_name = options.os_name,
        .arch_name = options.arch_name,
        .single_threaded = single_threaded,
        .interpreter_interrupt = options.interpreter_interrupt,
        .version = options.version,
        .build_name = build_name,
        // The budget the native recursions spend, one unit per level: the
        // printer, the marshaller, the compiler and the PEG engine all start
        // from it, and it is what turns a deep structure into a Janet error
        // rather than a fault.
        //
        // **512 on wasm, because a wasm host's call stack is smaller than a
        // native thread's and the guard is only a guard if it fires first.**
        // Measured 2026-09-12 under wasmtime's default stack, printing nested
        // tables as source, which spends two native frames per level: a
        // ReleaseSmall build exhausted the stack at 777 levels, where the
        // Debug build reached the 1024th and raised. A guard of 512 fires
        // below both.
        .recursion_guard = options.recursion_guard orelse (if (wasm_target) 512 else 1024),
        .max_proto_depth = options.max_proto_depth,
        .max_macro_expand = options.max_macro_expand,
        .stack_max = options.stack_max,
    };
}

/// The link mode for the executables on `target`, or null for Zig's default.
/// Zig links musl statically unless told otherwise, so musl gets `.dynamic`.
fn executableLinkage(options: BuildOptions, target: std.Build.ResolvedTarget) ?std.lang.LinkMode {
    if (target.result.cpu.arch.isWasm()) return null;
    if (options.linkage) |mode| return mode;
    return if (target.result.isMuslLibC()) .dynamic else null;
}

/// Whether the executables for `target` have no working `dlopen`: a musl
/// target under `-Dlinkage=static`, where `dlopen` is a stub.
fn staticExecutable(options: BuildOptions, target: std.Build.ResolvedTarget) bool {
    return target.result.isMuslLibC() and executableLinkage(options, target) == .static;
}

/// Applied to every executable built under the target's `config`, so each
/// has the link mode `config.dynamic_modules` was derived from.
fn applyLinkage(exe: *std.Build.Step.Compile, options: BuildOptions, target: std.Build.ResolvedTarget) void {
    if (executableLinkage(options, target)) |mode| exe.linkage = mode;
}

/// The image generator's configuration: the target's features, on the host.
///
/// The generator evaluates `boot.wattle` and marshals the environment it
/// builds, so its features decide which bindings the image holds. Every
/// field therefore comes from `resolveConfig(options, target)`: a feature the
/// target turns off, such as the event loop, FFI and networking under
/// Emscripten, is off in the generator too, and `boot.wattle`'s `compwhen`
/// blocks see what the runtime will have.
///
/// Six fields describe the machine the generator runs on, and come from
/// `resolveConfig(options, host)` instead: the event-loop backend (`ev_epoll`,
/// `ev_kqueue`, `ev_poll`), `bits64`, `value_repr` and
/// `nanbox_pointer_shift`. None of them decides which bindings the image
/// holds. The representation and the shift reach one binding,
/// `wattle/config-bits`, and `src/runtime/env.zig` rewrites its value when the
/// image loads.
///
/// The host side takes the host's default shift. `-Dnanbox-pointer-shift`
/// and its ceiling apply to the target alone.
fn bootConfig(
    options: BuildOptions,
    target: std.Build.ResolvedTarget,
    host: std.Build.ResolvedTarget,
) Config {
    var host_options = options;
    host_options.nanbox_pointer_shift = null;
    const machine = resolveConfig(host_options, host);

    var cfg = resolveConfig(options, target);
    cfg.bootstrap = true;
    // The generator compiles `boot.wattle`, whatever the runtime will have.
    cfg.compiler = true;
    cfg.ev_epoll = machine.ev_epoll;
    cfg.ev_kqueue = machine.ev_kqueue;
    cfg.ev_poll = machine.ev_poll;
    cfg.bits64 = machine.bits64;
    cfg.value_repr = machine.value_repr;
    cfg.nanbox_pointer_shift = machine.nanbox_pointer_shift;
    return cfg;
}

/// `@import("config")`: `Config` as comptime constants.
///
/// Built by reflection for the reason `makeSelectionModule` is: a hand-written
/// list acquires a stale entry the first time a field is added and nothing
/// announces it.
fn makeConfigModule(b: *std.Build, cfg: Config) *std.Build.Module {
    const step = b.addOptions();
    const info = @typeInfo(Config).@"struct";
    inline for (info.field_names, info.field_types) |name, T| {
        step.addOption(T, name, @field(cfg, name));
    }
    return step.createModule();
}

fn makeCModule(
    b: *std.Build,
    target: std.Build.ResolvedTarget,
    optimize: std.lang.Optimize,
    options: BuildOptions,
    cfg: Config,
) *std.Build.Module {
    const module = b.createModule(.{ .target = target, .optimize = optimize });
    configureCModule(module, target, options, cfg);
    return module;
}

fn configureCModule(
    module: *std.Build.Module,
    target: std.Build.ResolvedTarget,
    options: BuildOptions,
    cfg: Config,
) void {
    module.linkSystemLibrary("c", .{});
    applySanitizers(module, options);
    applyFramePointer(module, options, module.optimize orelse .debug);
    linkPlatformLibraries(module, target.result.os.tag, cfg.single_threaded);
}

/// The sanitizer configuration, applied to every module the build makes --
/// the runtime, the client and the contract binaries alike.
///
/// **`sanitize_c` is set explicitly rather than left to the optimize mode.**
/// Zig turns C undefined-behaviour checking on in Debug and ReleaseSafe by
/// itself, and the tree had been relying on that: an alignment fault in the
/// runtime's own thread-local state was found by a check nobody had asked for.
/// A check that fires by luck is not a gate, and the default is `.trap`, which
/// aborts on a bare
/// `ud2` with no message and no line. `.full` links the UBSan runtime and
/// prints what was violated and where, which is the difference between a
/// diagnosis and a core dump.
///
/// It is set per optimize mode rather than unconditionally, and the difference
/// is not cosmetic: forcing `.full` everywhere puts the UBSan runtime inside
/// ReleaseFast, which is the mode a release artifact is built in. Measured --
/// a ReleaseFast build with `sanitize_c = .full` reports on `(gcsetinterval -1)`
/// where the same build without it does not. The gate requires the check
/// *named*, not the shipping binary changed, so the release modes keep the
/// `.off` Zig would have chosen and the two checked modes say `.full` out
/// loud.
///
/// `sanitize_thread` is opt-in through `-Dsanitize-thread` rather than on by
/// default. TSan needs its own runtime and slows the suites by roughly an order
/// of magnitude, and the paths it covers -- the threaded-abstract refcount and
/// the event loop -- are exercised by two contracts rather than by all of them.
fn applySanitizers(module: *std.Build.Module, options: BuildOptions) void {
    module.sanitize_c = switch (module.optimize orelse .debug) {
        .debug, .safe => .full,
        .fast, .small => .off,
    };
    if (options.sanitize_thread) module.sanitize_thread = true;
}

/// Sets `module`'s frame-pointer setting for a module built in `optimize`.
///
/// An explicit `-Domit-frame-pointer` applies in every mode. Unset, ReleaseFast
/// omits the frame pointer and Debug, ReleaseSafe and ReleaseSmall keep it.
/// Profilers and panic traces unwind through the frame chain, so the modes
/// used for diagnosis keep it. ReleaseFast omits it because omitting it
/// measured about two percent faster on the call-heavy workloads on
/// 2026-09-13.
///
/// `optimize` is a parameter rather than read from `module` because the modules
/// `addOptions` creates carry no mode of their own.
fn applyFramePointer(
    module: *std.Build.Module,
    options: BuildOptions,
    optimize: std.lang.Optimize,
) void {
    module.omit_frame_pointer = options.omit_frame_pointer orelse (optimize == .fast);
}

fn makeRuntimeModule(
    b: *std.Build,
    target: std.Build.ResolvedTarget,
    optimize: std.lang.Optimize,
    options: BuildOptions,
    cfg: Config,
    zig_runtime: ?*std.Build.Step.Compile,
) *std.Build.Module {
    const module = makeCModule(b, target, optimize, options, cfg);
    addRuntimeSources(module, zig_runtime);
    return module;
}

fn addRuntimeSources(
    module: *std.Build.Module,
    zig_runtime: ?*std.Build.Step.Compile,
) void {
    // The image travels inside the object: an `@embedFile` in `core_env.zig`
    // reached through `makeRuntimeGraph`'s anonymous import. A module that
    // takes the object takes the image with it, so this function has no opinion
    // about either.
    //
    // One object, holding every subsystem this configuration selects.
    if (zig_runtime) |object| module.addObject(object);
}

/// Which subsystems this configuration answers in Zig.
///
/// Every condition the build makes about a subsystem is here, and nowhere else.
/// Two kinds appear:
///
///  - a feature gate, where the subsystem has nothing to do in a build that
///    turned its feature off — `-Dffi=false` leaves `ffi/classify.zig` with no
///    types to name, and `-Dpeg=false` leaves nothing for `peg.zig` to name;
///  - a reduced-OS gate, which drops the region rather than the file.
fn zigSelection(cfg: Config) Selection {
    return .{
        .scratch_vector = true,
        .utilities = true,
        .registry = true,
        .regalloc = cfg.compiler,
        .verify = true,
        .emit_core = cfg.compiler,
        .disasm = cfg.assembler,
        .bytecode = cfg.assembler,
        .compiler_primitives = cfg.compiler,
        .parser = cfg.compiler,
        .specials_core = cfg.compiler,
        .optimize = cfg.compiler,
        .scan = true,
        .math_core = true,
        .int_types_core = cfg.int_types,
        .os_environ = !cfg.reduced_os,
        .os_fs = !cfg.reduced_os,
        .os_time = hasGettime(cfg),
        .io = true,
        .os_process = hasProcesses(cfg),
        .os = true,
        .ev = cfg.ev,
        .net = cfg.net,
        .ffi_zig = cfg.ffi,
        .args = true,
        .gc_alloc = true,
        .gc_mark = true,
        .gc_sweep = true,
        .arrays = true,
        .buffers = true,
        .strings = true,
        .symbols = true,
        .tuples = true,
        .tables = true,
        .order = true,
        .access = true,
        .abstracts = true,
        .functions = true,
        .wrap = true,
        .pp = true,
        .marsh = true,
        .peg_engine = cfg.peg,
        .env = true,
        .fibers = true,
        .signal = true,
        .debug = true,
        .vm = true,
        .vm_entry = true,
        .lifecycle = true,
    };
}

fn hasGettime(cfg: Config) bool {
    return !cfg.reduced_os or !cfg.single_threaded;
}

/// The process functions are compiled only outside a reduced-OS build and only
/// when process support is enabled, so the subsystem that serves them exists
/// under the same two conditions.
fn hasProcesses(cfg: Config) bool {
    return !cfg.reduced_os and cfg.processes;
}

/// The runtime's module graph: every subsystem this configuration answers in
/// Zig, in one compilation.
///
/// Several *modules*, one *compilation*. `config`, `repr`, `abi`, `constants`,
/// `host`, `cabi` and `options` are namespaces and settings scopes rather than
/// compile barriers, and an error union crosses them freely. What it cannot
/// cross is the boundary between two `addObject`s, because a symbol table is
/// the only thing that joins those and a symbol has a calling convention.
///
/// It is a graph rather than an object because it is built more than once: for
/// `-Dtarget`, and for the *host*, so `wattle-boot` -- a build-time tool that
/// runs on the build machine -- has one of its own.
///
/// Four things are made of it: the runtime wraps it in one `addObject` and
/// links that into the library and the client, and `test/contracts.zig`,
/// `test/fuzz.zig` and the in-file `test` blocks each root a compilation of
/// their own **on** it, so that a contract and the subsystem it tests are
/// inside one compilation.
///
/// That is the whole answer to "how does a contract reach a raise-capable
/// function": the only thing joining two separately compiled objects is a
/// symbol, a symbol has a calling convention, and Zig will not put an error
/// union on a C-ABI function. A contract that linked `libwattle.a` could not
/// see a raise except as an out-of-band report. A contract *in* the
/// compilation calls its subject by import and writes `try`.
/// second translation's `Janet` could not pass it to the subsystem at all.
const RuntimeGraph = struct {
    subsystems: *std.Build.Module,
    selection: *std.Build.Module,
    config: *std.Build.Module,
    /// The same configuration with `native_module` set.
    ///
    /// `raise.zig` and `abstract_type.zig` compile into a native module as
    /// well as into the runtime, and inside a module the calls `raise.zig`
    /// makes go through `interface.rt` rather than an import. Every
    /// module-shaped graph below
    /// -- `wattleModule`, `nativeModule`, the `module-errors` fixtures -- hands
    /// the author package this one; the runtime's own graph never does.
    module_config: *std.Build.Module,
    /// What a separately compiled module and the runtime must agree on, and
    /// nothing else -- `src/api/abi.zig`. `wattleModule` hands an author's
    /// package this one; the runtime has it too, so that its `AbstractType`
    /// and an author's are one type.
    abi: *std.Build.Module,
    /// What is left of the type catalogue: the shapes the host determines,
    /// which `root` and `cabi` both name and must spell the same way. A
    /// contract reaches it the way the runtime does -- compiled *into* a second
    /// copy of the runtime -- so `test/` spells the same declarations. A module
    /// the runtime has and the contracts do not is a call-site rewrite that
    /// stops at the `src/` boundary.
    host: *std.Build.Module,
    constants: *std.Build.Module,
    cabi: *std.Build.Module,
    /// The value representation, below `host` and `constants` because they name
    /// `repr.Value` at 28 code sites across seventeen aggregates, and below
    /// `constants` because the tag numbering is `repr.Tag`'s and `constants`
    /// restates it for a C caller rather than owning it. Its own import list is
    /// `config` alone, set below and nowhere else, which is what makes "the
    /// representation module does not import allocation, tables, the VM or the
    /// collector" a build error rather than a review comment.
    repr: *std.Build.Module,
    /// The lexical tables of source, `src/lexicon.zig`. The parser and the
    /// printer import it, and so does the line editor's module, which may
    /// import nothing from the runtime. One instance per graph, because a
    /// compilation with the runtime and the line editor in it may have the file
    /// in only one module.
    lexicon: *std.Build.Module,
};

/// Builds the graph for one configuration.
///
/// `cfg` is what the graph is compiled under: `resolveConfig` for `-Dtarget`,
/// `bootConfig` for the generator. `options` supplies what `cfg` does not
/// hold, the sanitizers and the platform libraries.
fn makeRuntimeGraph(
    b: *std.Build,
    target: std.Build.ResolvedTarget,
    optimize: std.lang.Optimize,
    options: BuildOptions,
    cfg: Config,
    image_source: ?std.Build.LazyPath,
) ?RuntimeGraph {
    const sel = zigSelection(cfg);
    if (!sel.any()) return null;

    // What the build set, as comptime constants. Created first because the
    // subsystems select the value representation and the event-loop backend
    // from it.
    const config_module = makeConfigModule(b, cfg);
    applyFramePointer(config_module, options, optimize);

    // The value representation. Its own module because `src/root.zig` is a
    // module root and cannot reach a file above itself. The representation is a
    // module below it -- see `RuntimeGraph.repr` for why the import list is the
    // gate.
    const repr_module = b.createModule(.{
        .root_source_file = b.path("src/api/repr.zig"),
        .target = target,
        .optimize = optimize,
        .pic = true,
    });
    applyFramePointer(repr_module, options, optimize);

    // The module boundary's declarations. In the runtime because `raise.zig`
    // -- which compiles into an author's module as well as into `root` --
    // names `abi.Signal` and `abi.NFunction`. One instance, so that the
    // runtime's `AbstractType` and an author's are one type.
    const abi_module = b.createModule(.{
        .root_source_file = b.path("src/api/abi.zig"),
        .target = target,
        .optimize = optimize,
        .pic = true,
    });
    applyFramePointer(abi_module, options, optimize);
    abi_module.addImport("repr", repr_module);

    // The shapes the host determines -- `FILE`, the descriptor and the thread
    // handle. Still a module rather than a file of `root` because `cabi` names
    // them and cannot import a file of `root`; its import list is `std` and
    // `builtin` and nothing else.
    const host_module = b.createModule(.{
        .root_source_file = b.path("src/host/host.zig"),
        .target = target,
        .optimize = optimize,
        .pic = true,
    });
    host_module.link_libc = true;
    applyFramePointer(host_module, options, optimize);

    // The constants, opcodes and flags, owned by Zig. Its own module because
    // the bootstrap, the client and the runtime all spell them.
    const constants_module = b.createModule(.{
        .root_source_file = b.path("src/api/constants.zig"),
        .target = target,
        .optimize = optimize,
        .pic = true,
    });
    applyFramePointer(constants_module, options, optimize);
    constants_module.addImport("config", config_module);
    repr_module.addImport("config", config_module);
    // `constants.zig` uses `repr.Tag` to define tag sets. Its imports are
    // restricted to `config` and `repr`, excluding runtime subsystems.
    constants_module.addImport("repr", repr_module);
    // What the runtime calls itself through, in Zig. A subsystem writes
    // `const c = @import("cabi");` and every module that has a `c` needs this
    // import by name.
    const cabi_module = b.createModule(.{
        .root_source_file = b.path("src/host/cabi.zig"),
        .target = target,
        .optimize = optimize,
        .pic = true,
    });
    configureCModule(cabi_module, target, options, cfg);
    cabi_module.addImport("config", config_module);
    cabi_module.addImport("host", host_module);
    cabi_module.addImport("repr", repr_module);
    cabi_module.addImport("constants", constants_module);

    const module = b.createModule(.{
        .root_source_file = b.path("src/root.zig"),
        .target = target,
        .optimize = optimize,
        // Linked into the shared library as well as the static one, and ELF
        // shared objects require position-independent code. Mach-O is always
        // position independent, so omitting this only fails on ELF targets.
        .pic = true,
    });
    configureCModule(module, target, options, cfg);
    module.addImport("cabi", cabi_module);
    module.addImport("host", host_module);
    module.addImport("abi", abi_module);
    module.addImport("repr", repr_module);
    module.addImport("constants", constants_module);
    const selection_module = makeSelectionModule(b, sel);
    applyFramePointer(selection_module, options, optimize);
    module.addImport("options", selection_module);
    module.addImport("config", config_module);
    const lexicon_module = lexiconModule(b, target, optimize);
    applyFramePointer(lexicon_module, options, optimize);
    module.addImport("lexicon", lexicon_module);

    // The core image, which `core_env.zig` reads with `@embedFile`. It arrives
    // as an import rather than as a linked-in translation unit, which is what
    // keeps the product free of C.
    //
    // Absent for the bootstrap generator, which is the runtime that *produces*
    // an image and would otherwise depend on itself. Nothing needs to be
    // guarded for that: `corefn.bootstrap` is comptime, the branch naming the
    // image is not analysed there, and a container-level declaration nothing
    // references is never resolved.
    if (image_source) |image| module.addAnonymousImport("wattle_image", .{ .root_source_file = image });

    // **`raise.zig` and `corefn.zig` are ordinary files of `root`.** A Zig
    // module reaches only its declared imports, so as modules `raise.signal`
    // could not name `signal.zig` and `corefn` could not name `env.zig`. As
    // files they name both by `@import`, which keeps the error union and
    // allows inlining.
    //
    // `raise.zig` is also a file of the native-module package (`wattleModule`
    // above), where `signal.zig` sits on the far side of a `dlopen` and the
    // calls it cannot make by import go through `interface.rt` instead. It
    // carries both arms and picks at comptime on `config.native_module`.

    // **`os/abi.zig` and `net/abi.zig` are not modules.** Each is reached by
    // path from inside the subsystem that owns it -- two importers for `net`,
    // six for `os`, all within the subtree. A module name buys nothing once the
    // file sits where its callers are.
    //
    // A path import inherits the importing module's settings, so the
    // subsystems module's `.pic` covers the two files -- **checked on
    // `x86_64-linux-gnu` rather than inferred**, since that is where getting
    // it wrong fails, and it fails at link rather than at compile.

    const module_config = makeConfigModule(b, blk: {
        var module_cfg = cfg;
        module_cfg.native_module = true;
        break :blk module_cfg;
    });
    applyFramePointer(module_config, options, optimize);

    return .{
        .subsystems = module,
        .selection = selection_module,
        .config = config_module,
        .module_config = module_config,
        .abi = abi_module,
        .host = host_module,
        .constants = constants_module,
        .cabi = cabi_module,
        .repr = repr_module,
        .lexicon = lexicon_module,
    };
}

/// `@import("options")`: the `Selection` as comptime booleans.
///
/// The root imports what this says is selected, and it is the only reader.
/// Written by reflection rather than as a list, for the reason `Selection.any`
/// is: a list acquires a stale entry the first time a subsystem is added and
/// nothing announces it.
fn makeSelectionModule(b: *std.Build, sel: Selection) *std.Build.Module {
    const step = b.addOptions();
    inline for (@typeInfo(Selection).@"struct".field_names) |name| {
        step.addOption(bool, name, @field(sel, name));
    }
    return step.createModule();
}

fn linkPlatformLibraries(module: *std.Build.Module, os: std.Target.Os.Tag, single_threaded: bool) void {
    switch (os) {
        .windows => {
            module.linkSystemLibrary("ws2_32", .{});
            module.linkSystemLibrary("psapi", .{});
            module.linkSystemLibrary("wsock32", .{});
        },
        .linux => {
            module.linkSystemLibrary("m", .{});
            module.linkSystemLibrary("dl", .{});
            module.linkSystemLibrary("rt", .{});
            if (!single_threaded) module.linkSystemLibrary("pthread", .{});
        },
        .macos, .ios, .tvos, .watchos, .visionos => {
            module.linkSystemLibrary("m", .{});
            module.linkSystemLibrary("dl", .{});
            if (!single_threaded) module.linkSystemLibrary("pthread", .{});
        },
        else => {
            module.linkSystemLibrary("m", .{});
            module.linkSystemLibrary("dl", .{});
            if (!single_threaded) module.linkSystemLibrary("pthread", .{});
        },
    }
}
