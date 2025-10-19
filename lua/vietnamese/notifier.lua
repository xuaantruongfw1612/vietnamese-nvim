-- Performance: Cache vim functions at module level
local notify = vim.notify
local schedule = vim.schedule
local LOG_LEVELS = vim.log.levels

local M = {}

-- Constants: Pre-cache log levels and title
local TITLE = "Vietnamese Input Method"
local ERROR_LEVEL = LOG_LEVELS.ERROR
local INFO_LEVEL = LOG_LEVELS.INFO
local WARN_LEVEL = LOG_LEVELS.WARN

--- Show error notification
--- Scheduled to avoid blocking operations
--- @param message string Error message to display
function M.error(message)
	schedule(function()
		notify(message, ERROR_LEVEL, { title = TITLE })
	end)
end

--- Show info notification
--- Used for non-critical status updates
--- @param message string Info message to display
function M.info(message)
	schedule(function()
		notify(message, INFO_LEVEL, { title = TITLE })
	end)
end

--- Show warning notification
--- Used for potential issues that don't block functionality
--- @param message string Warning message to display
function M.warn(message)
	schedule(function()
		notify(message, WARN_LEVEL, { title = TITLE })
	end)
end

return M

