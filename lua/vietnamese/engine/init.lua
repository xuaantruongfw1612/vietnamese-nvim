local M = {}

--- Setup engine: Preload all modules for performance
--- Modules are loaded once at startup to avoid lazy loading overhead
function M.setup()
	require("vietnamese.engine.analyzer")
	require("vietnamese.engine.tone")
	require("vietnamese.engine.diacritic")
	require("vietnamese.engine.word-engine")
	require("vietnamese.engine.word-collector")
end

-- Export WordEngine class for external use
M.WordEngine = require("vietnamese.engine.word-engine")

return M

