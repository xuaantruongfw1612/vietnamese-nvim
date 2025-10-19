local vim = vim
local api = vim.api
local nvim_buf_get_text = api.nvim_buf_get_text

local util = require("vietnamese.util")
local is_vietnamese_char = util.is_vietnamese_char
local reverse_list = util.reverse_list
local iter_chars = util.iter_chars
local iter_chars_reverse = util.iter_chars_reverse

-- Thresholds to prevent processing overly long sequences
local THRESHOLD_WORD_LEN = 8
local WORST_CASE_WORD_LEN = THRESHOLD_WORD_LEN * 2 + 2 -- Account for multi-byte UTF-8

local M = {}

--- Collect Vietnamese characters to the left of cursor
--- Stops at first non-Vietnamese character or threshold
--- @param bufnr integer Buffer number
--- @param row_0based integer Row (0-indexed)
--- @param col_0based integer Column byte offset (0-indexed)
--- @return table left_chars Reversed array of characters
--- @return integer count Number of characters collected
function M.collect_left(bufnr, row_0based, col_0based)
	local start_col = col_0based - WORST_CASE_WORD_LEN
	if start_col < 0 then
		start_col = 0
	end
	
	local text_chunk = nvim_buf_get_text(bufnr, row_0based, start_col, row_0based, col_0based, {})[1]
	
	if not text_chunk or text_chunk == "" then
		return {}, 0
	end
	
	local collected = {}
	local count = 0
	
	-- Iterate backwards through characters
	for _, ch in iter_chars_reverse(text_chunk) do
		if is_vietnamese_char(ch) then
			count = count + 1
			collected[count] = ch
		else
			break -- Stop at first non-Vietnamese char
		end
		
		if count == THRESHOLD_WORD_LEN then
			break -- Prevent excessive collection
		end
	end
	
	-- Reverse to get correct order
	return reverse_list(collected, count), count
end

--- Collect Vietnamese characters to the right of cursor
--- Stops at first non-Vietnamese character or threshold
--- @param bufnr integer Buffer number
--- @param row_0based integer Row (0-indexed)
--- @param col_0based integer Column byte offset (0-indexed)
--- @return table right_chars Array of characters
--- @return integer count Number of characters collected
function M.collect_right(bufnr, row_0based, col_0based)
	local text_chunk = nvim_buf_get_text(
		bufnr,
		row_0based,
		col_0based,
		row_0based,
		col_0based + WORST_CASE_WORD_LEN,
		{}
	)[1]
	
	if not text_chunk or text_chunk == "" then
		return {}, 0
	end
	
	local collected = {}
	local count = 0
	
	for _, ch in iter_chars(text_chunk) do
		if is_vietnamese_char(ch) then
			count = count + 1
			collected[count] = ch
		else
			break
		end
		
		if count == THRESHOLD_WORD_LEN then
			break
		end
	end
	
	return collected, count
end

--- Find complete Vietnamese word under cursor
--- Combines left and right collections into single word
--- @param bufnr integer Buffer number
--- @param row_0based integer Row (0-indexed)
--- @param col_0based integer Column byte offset (0-indexed)
--- @return table|nil word_chars Character array (nil if invalid)
--- @return integer word_len Total word length
--- @return integer inserted_idx Position where new char will be inserted (1-based)
function M.find_word_under_cursor(bufnr, row_0based, col_0based)
	local left_chars, left_len = M.collect_left(bufnr, row_0based, col_0based)
	
	-- Validation: Must have at least one char and not hit threshold
	if left_len == THRESHOLD_WORD_LEN or left_len < 1 then
		return nil, 0, 0
	end
	
	local right_chars, right_len = M.collect_right(bufnr, row_0based, col_0based)
	
	local word_len = left_len + right_len
	
	if word_len >= THRESHOLD_WORD_LEN then
		return nil, 0, 0 -- Too long, likely not a single word
	end
	
	-- Merge: Left chars already in correct order, append right chars
	local word_chars = left_chars
	for i = 1, right_len do
		word_chars[left_len + i] = right_chars[i]
	end
	
	return word_chars, word_len, left_len + 1
end

return M

