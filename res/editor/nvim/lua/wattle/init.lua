-- The top-level module of the Wattle runtime directory. A plug-in manager
-- that reloads the directory calls `deactivate`, which stops the server that
-- `wattle.eval` started, if it is loaded.

local M = {}

function M.deactivate()
  local eval = package.loaded["wattle.eval"]
  if eval then eval.stop() end
end

return M
