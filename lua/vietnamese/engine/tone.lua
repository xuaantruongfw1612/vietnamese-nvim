local CONSTANT = require("vietnamese.constant")
local VOWEL_SEQS, VOWEL_PRIORITY = CONSTANT.VOWEL_SEQS, CONSTANT.VOWEL_PRIORITY

local M = {}

-- Performance: Cache table.concat
local tbl_concat = table.concat

-- Reusable buffer to avoid allocations
local seq_buffer = {}

--- Find tone position using modern orthography rules
--- Modern: Uses precomputed positions and vowel priority
--- @param word string[] Character array
--- @param wlen integer Word length
--- @param vs integer Vowel sequence start
--- @param ve integer Vowel sequence end
--- @param vnorms table|nil Normalized vowel mapping
--- @return string|nil vowel The main vowel character
--- @return integer position Position of main vowel (-1 if not found)
function M.find_modern_tone_pos(word, wlen, vs, ve, vnorms)
	if not vnorms then
		return nil, -1
	end
	
	-- Fast path: Single vowel
	if vs == ve then
		return word[vs], vs
	end
	
	-- Build sequence string efficiently
	local seq_len = 0
	for i = vs, ve do
		seq_len = seq_len + 1
		seq_buffer[seq_len] = vnorms[i]
	end
	
	local v_seq = tbl_concat(seq_buffer, "", 1, seq_len)
	local precomputed = VOWEL_SEQS[v_seq]
	
	if precomputed then
		-- Use precomputed offset from sequence start
		local mvi = vs + precomputed[1]
		return word[mvi], mvi
	end
	
	-- Fallback: Find by priority (lower number = higher priority)
	-- Priority: ơ=0, ê=1, ă=2, ô=3, â=4, ư=5, a=6, o=7, e=8, i=9, u=10, y=11
	local mvi = -1
	local min_priority = 100
	
	for k = vs, ve do
		local priority = VOWEL_PRIORITY[vnorms[k]]
		if priority and priority < min_priority then
			min_priority = priority
			mvi = k
		end
	end
	
	return mvi > 0 and word[mvi] or nil, mvi
end

--- Find tone position using old orthography rules
--- Old: Uses position-based heuristics and special vowel detection
--- @param word string[] Character array
--- @param wlen integer Word length
--- @param vs integer Vowel sequence start
--- @param ve integer Vowel sequence end
--- @param vnorms table|nil Normalized vowel mapping
--- @return string|nil vowel The main vowel character
--- @return integer position Position of main vowel
function M.find_old_tone_pos(word, wlen, vs, ve, vnorms)
	if not vnorms then
		return nil, -1
	end
	
	local mvi = vs
	
	-- Rule 1: Triphthong or has coda -> second vowel
	if ve - vs + 1 == 3 or ve < wlen then
		mvi = vs + 1
	end
	
	-- Rule 2: Special vowels take precedence (first match wins)
	for k = vs, ve do
		local v = vnorms[k]
		if v == "ơ" or v == "ê" or v == "ô" 
		   or v == "ư" or v == "ă" or v == "â" then
			mvi = k
			break -- Early exit
		end
	end
	
	return word[mvi], mvi
end

return M

