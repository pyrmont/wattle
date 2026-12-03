# Neovim

Support for reading, writing and evaluating `.wattle` source in Neovim. The
directory is a Neovim runtime path. Highlighting comes from the grammar in
`../tree-sitter/`. `zig build` does not build either.

| path        | contents                                                          |
| ----------- | ----------------------------------------------------------------- |
| `ftdetect/` | the `wattle` filetype for `*.wattle`                              |
| `ftplugin/` | comment string, Lisp indenting, `"` unpairing, Tree-sitter start, |
|             | evaluation mappings                                               |
| `lua/`      | `wattle.eval`, the client for `wattle serve`, and `wattle`, which |
|             | stops it when a plug-in manager reloads the directory             |
| `plugin/`   | the `:Wattle` evaluation commands                                 |
| `syntax/`   | string and comment groups for vim-sexp                            |

## Install with lazy.nvim

Add the directory as a plugin, register the parser and install it. `queries`
links the grammar's query files into nvim-treesitter's query directory.

```lua
{
  dir = "~/Developer/Wattle/wattle/res/editor/nvim",
  name = "wattle",
  dependencies = { "nvim-treesitter/nvim-treesitter" },
  init = function()
    vim.api.nvim_create_autocmd("User", {
      pattern = "TSUpdate",
      callback = function()
        require("nvim-treesitter.parsers").wattle = {
          install_info = {
            path = "~/Developer/Wattle/wattle/res/editor/tree-sitter",
            generate = true,
            queries = "queries",
          },
        }
      end,
    })
  end,
}
```

Then run `:TSInstall wattle`. `generate = true` is needed because the parser
source is not checked in, and it requires the `tree-sitter` command. Run
`:TSUpdate wattle` after a change to the grammar.

`ftplugin/wattle.lua` starts Tree-sitter itself and sets `lisp`, so leave
`wattle` out of a list of parsers that also sets `indentexpr`. The Tree-sitter
indent query is not provided.

## vim-sexp

Add `wattle` to the filetypes and give it the prefix characters:

```lua
vim.g["sexp_filetypes"] = "clojure,scheme,lisp,janet,fennel,wattle"
vim.g["sexp_filetype_macro_characters"] = {
  wattle = "'`~|#!",
}
```

`#` and `!` are in the list so that `#{`, `#(`, `![`, `!(` and `!{` move as one
delimiter. `syntax/wattle.vim` exists because vim-sexp reads the syntax group
under the cursor to tell a string or a comment from code. Whether vim-sexp
treats `,` as whitespace has not been checked.

## Evaluating code

`wattle.eval` sends code to `wattle serve`. It shows what the code printed and
returned in a floating window at the top right, and each result at the end of
the line where its form starts. `wattle-serve(1)` describes the server. The
server is started on the first evaluation, from Neovim's working directory,
and one server is shared by every buffer. Each file has its own environment,
and a buffer with no name uses a shared scratch environment.

Finding the form at the cursor needs the Tree-sitter parser above.

| mapping           | action                                          |
| ----------------- | ----------------------------------------------- |
| `<localleader>er` | evaluate the top-level form at the cursor       |
| `<localleader>ee` | evaluate the innermost collection at the cursor |
| `<localleader>e`  | evaluate the selection, in Visual mode          |
| `<localleader>eb` | load the buffer in a new environment            |
| `<localleader>ei` | interrupt the running evaluation                |
| `<localleader>ec` | clear the results shown in the buffer           |
| `<localleader>ls` | open the log in a horizontal split              |
| `<localleader>lv` | open the log in a vertical split                |
| `<localleader>lt` | open the log in a new tab page                  |
| `<localleader>lq` | close the log's windows in the tab page         |
| `K`               | show the documentation of the symbol            |

`K` shows the documentation of the binding as it is defined in the buffer's
environment, so a function defined in the file shows its own docstring.

The commands are `:WattleEval` (the whole buffer, or a range of lines),
`:WattleLoad`, `:WattleInterrupt`, `:WattleLog` (with `split`, the default,
`vsplit` or `tab`), `:WattleLogClose`, `:WattleClear` and `:WattleRestart`.

A log mapping opens nothing if a window of the current tab page already shows
the log. After a split, the cursor stays in the code's window, and after `lt`
it is in the new tab page. `lq` leaves the log open if its window is the last
in the tab page.

In the buffer, a result is shown as `=> value`, an error as `!! message` and
a warning as `?? message`. A warning says that a result shown may be out of
date, or repeats a compile warning. A result or a warning for a form
evaluated earlier, such as a form evaluated again after a redefinition, is
shown on the line where the form starts now, and is not shown if that line
was deleted. The server identifies each form by a key, and an extmark at the
form's start records where it is.

The log, `wattle://log`, holds everything the code printed, every result in
full, and the stack of each error. It is divided into sections, each under a
header such as `── stdout ──`: `server`, `input`, `load`, `result`, `stdout`,
`stderr`, `warn` and `error`. Each evaluation starts with an `input` section
that gives the file and the line, `── input (day03.wattle:12) ──`, and the
code. A `load` starts with `── load (day03.wattle) ──`. A line of output that
ended in a newline is marked `↵`. Input and results are highlighted as
Wattle. When the server starts, the `server` section records its version,
the program, the working directory and the process id, and it records when
the server stops or exits.

The floating window shows the log from the latest evaluation's first
header, and closes when the cursor moves. It is not shown while the log is
open in a window of the current tab page.

| group          | default link      | used for                           |
| -------------- | ----------------- | ---------------------------------- |
| `WattleHeader` | `Comment`         | a section's header                 |
| `WattleServer` | `Title`           | the `server` section               |
| `WattleOut`    | `String`          | the `stdout` section               |
| `WattleErr`    | `WarningMsg`      | the `stderr` section               |
| `WattleWarn`   | `DiagnosticWarn`  | the `warn` section, and `??` text  |
| `WattleError`  | `DiagnosticError` | the `error` section, and `!!` text |
| `WattleResult` | `Comment`         | a result at the end of a line      |

On Windows, interrupting restarts the server, which loses every environment.

| variable                   | effect                                             |
| -------------------------- | -------------------------------------------------- |
| `vim.g.wattle_command`     | the `wattle` program to run; `"wattle"` by default |
| `vim.g.wattle_limit`       | the longest result, in characters; 4096 by default |
| `vim.g.wattle_no_mappings` | if true, the ftplugin sets no mappings             |
| `vim.g.wattle_hud`         | if false, no floating window is shown              |
| `vim.g.wattle_hud_height`  | the floating window's most rows; 15 by default     |
| `vim.g.wattle_hud_border`  | its border; `winborder`, else `"rounded"`          |
| `vim.g.wattle_inline`      | if false, no result is shown at the end of a line  |
