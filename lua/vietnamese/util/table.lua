local M = {}

-- Performance: Cache math.floor
local math_floor = math.floor

--- Reverse a table in place
--- Optimized with integer division
--- @param tbl table Table to reverse
--- @param len integer? Length (default: #tbl)
--- @return table Reversed table (same reference)
function M.reverse(tbl, len)
	len = len or #tbl
	
	if len < 2 then
		return tbl -- Nothing to reverse
	end
	
	local half = math_floor(len / 2)
	local swap_pos
	
	-- Swap elements from both ends towards middle
	for i = 1, half do
		swap_pos = len - i + 1
		tbl[i], tbl[swap_pos] = tbl[swap_pos], tbl[i]
	end
	
	return tbl
end

--- Copy list to new table
--- @param list table Source list
--- @param list_size integer? Size to copy (default: #list)
--- @return table new_list New table with copied elements
function M.copy(list, list_size)
	local new_list = {}
	local size = list_size or #list
	
	for i = 1, size do
		new_list[i] = list[i]
	end
	
	return new_list
end

--- Insertion sort for small arrays (optimized)
--- Very efficient for arrays with size <= 10
--- @param list table Array to sort
--- @param list_size integer Array size
--- @param cmp function Comparison function(a, b) returns true if a should come after b
--- @return table Sorted list (same reference)
function M.insertion_sort(list, list_size, cmp)
	-- Special case: 2 elements
	if list_size == 2 then
		if cmp(list[1], list[2]) then
			list[1], list[2] = list[2], list[1]
		end
		return list
	end
	
	-- Standard insertion sort
	for i = 2, list_size do
		local key = list[i]
		local j = i - 1
		
		-- Shift elements to the right
		while j > 0 and cmp(list[j], key) do
			list[j + 1] = list[j]
			j = j - 1
		end
		
		list[j + 1] = key
	end
	
	return list
end

return M

