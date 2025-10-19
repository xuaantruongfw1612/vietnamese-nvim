local vim = vim
local str_utf_pos = vim.str_utf_pos

local M = {}

-- Performance: Cache functions at module level
local string_sub = string.sub
local table_concat = table.concat
local math_floor = math.floor

-- Cache char module at module level (not in function)
local char_util = require("vietnamese.util.char")

--- Concatenate characters in tight range
--- Optimized for small ranges with special cases
--- @param list table Character array
--- @param i integer? Start index (default: 1)
--- @param j integer? End index (default: list_size or #list)
--- @param list_size integer? Known list size (optimization)
--- @return string Concatenated string
function M.concat_range(list, i, j, list_size)
	i = i or 1
	j = j or list_size or #list
	
	local len = j - i + 1
	
	if len < 1 then
		error("Invalid range: " .. i .. " to " .. j)
	elseif len == 1 then
		return list[i] -- Single char
	elseif len == 2 then
		return list[i] .. list[j] -- Two chars
	elseif len == 3 then
		return list[i] .. list[i + 1] .. list[j] -- Three chars
	end
	
	-- Performance: table.concat is faster than .. for 4+ chars
	return table_concat(list, "", i, j)
end

--- Convert string to character array
--- Handles UTF-8 multi-byte characters correctly
--- @param str string Input string
--- @return table chars Array of characters
--- @return integer len Number of characters
function M.to_chars(str)
	local pos = str_utf_pos(str)
	local len = #pos
	local chars = {}
	
	local str_len = #str
	
	for i = 1, len do
		local start = pos[i]
		local start_next = pos[i + 1]
		chars[i] = string_sub(str, start, start_next and start_next - 1 or str_len)
	end
	
	return chars, len
end

--- Iterate over characters in a string
--- Returns iterator function and character count
--- @param str string Input string
--- @return function iterator Returns (index, char) on each call
--- @return integer len Total character count
function M.iter_chars(str)
	local pos = str_utf_pos(str)
	local len = #pos
	local str_len = #str
	local i = 0
	
	return function()
		i = i + 1
		if i > len then
			return nil, nil
		end
		
		local start = pos[i]
		local start_next = pos[i + 1]
		return i, string_sub(str, start, start_next and start_next - 1 or str_len)
	end, len
end

--- Iterate over characters in reverse order
--- @param str string Input string
--- @return function iterator Returns (forward_index, char, real_index) on each call
--- @return integer len Total character count
function M.iter_chars_reverse(str)
	local pos = str_utf_pos(str)
	local len = #pos
	local str_len = #str
	local i = len + 1
	
	return function()
		i = i - 1
		if i < 1 then
			return nil, nil, nil
		end
		
		local start = pos[i]
		local start_next = pos[i + 1]
		return len - i + 1, string_sub(str, start, start_next and start_next - 1 or str_len), i
	end, len
end

--- Convert string to lowercase
--- Handles Vietnamese multi-byte characters
--- @param word string Input string
--- @return string Lowercase string
function M.lower(word)
	local iter, len = M.iter_chars(word)
	
	if len == 0 then
		return ""
	elseif len == 1 then
		return char_util.lower_char(word) -- Single char optimization
	end
	
	local chars = {}
	for i, c in iter do
		chars[i] = char_util.lower_char(c)
	end
	
	return M.concat_range(chars, 1, len, len)
end

--- Convert string to uppercase
--- @param word string Input string
--- @return string Uppercase string
function M.upper(word)
	local iter, len = M.iter_chars(word)
	
	if len == 0 then
		return ""
	elseif len == 1 then
		return char_util.upper_char(word)
	end
	
	local chars = {}
	for i, char in iter do
		chars[i] = char_util.upper_char(char)
	end
	
	return M.concat_range(chars, 1, len, len)
end

--- Calculate byte length of character range
--- Used for cursor position calculations
--- @param chars table Character array
--- @param chars_size integer Total characters
--- @param i integer? Start index (default: 1)
--- @param j integer? End index (default: chars_size)
--- @return integer Byte length
function M.byte_len(chars, chars_size, i, j)
	local len = 0
	
	for k = i or 1, j or chars_size do
		len = len + #chars[k]
	end
	
	return len
end

return M

