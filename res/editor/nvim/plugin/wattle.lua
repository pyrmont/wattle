-- Commands for evaluating Wattle code with `wattle serve`. The module is
-- loaded on the first command.

local function eval() return require("wattle.eval") end

vim.api.nvim_create_user_command("WattleEval", function(args)
  eval().eval_lines(args.line1, args.line2)
end, { range = "%", desc = "Evaluate the lines in the range" })
vim.api.nvim_create_user_command("WattleLoad", function() eval().load() end,
  { desc = "Load the buffer in a new environment" })
vim.api.nvim_create_user_command("WattleInterrupt", function() eval().interrupt() end,
  { desc = "Interrupt the running evaluation" })
vim.api.nvim_create_user_command("WattleLog", function() eval().log() end,
  { desc = "Open the evaluation log" })
vim.api.nvim_create_user_command("WattleClear", function() eval().clear() end,
  { desc = "Clear the results shown in the buffer" })
vim.api.nvim_create_user_command("WattleRestart", function() eval().restart() end,
  { desc = "Restart wattle serve" })
