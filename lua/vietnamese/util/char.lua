local CONSTANT = require("vietnamese.constant")
local UTF8_VNCHAR_COMPONENT = CONSTANT.UTF8_VNCHAR_COMPONENT
local DIACRITIC_MAP = CONSTANT.DIACRITIC_MAP
local VOWEL_PRIORITY = CONSTANT.VOWEL_PRIORITY
local Diacritic = CONSTANT.Diacritic

local M = {}

-- Performance: Cache string functions
local string_char = string.char
local string_byte = string.byte

--- Convert character to lowercase
--- Handles both ASCII (a-z, A-Z) and Vietnamese UTF-8 characters
--- @param c string Single character
--- @return string Lowercase character
function M.lower_char(c)
	local len = #c
	
	-- Fast path: ASCII single byte
	if len == 1 then
		local byte = string_byte(c)
		-- A-Z range: 65-90, convert to a-z: 97-122
		if byte > 64 and byte < 91 then
			return string_char(byte + 32)
		end
		return c
	elseif len == 2 or len == 3 then
		-- Vietnamese multi-byte characters
		local comp = UTF8_VNCHAR_COMPONENT[c]
		return comp and comp.lo or c
	end
	
	return c
end

--- Convert character to uppercase
--- @param c string Single character
--- @return string Uppercase character
function M.upper_char(c)
	local len = #c
	
	if len == 1 then
		local byte = string_byte(c)
		-- a-z range: 97-122, convert to A-Z: 65-90
		if byte > 96 and byte < 123 then
			return string_char(byte - 32)
		end
		return c
	elseif len == 2 or len == 3 then
		local comp = UTF8_VNCHAR_COMPONENT[c]
		return comp and comp.up or c
	end
	
	return c
end

--- Check if character is lowercase
--- @param c string Single character
--- @return boolean
function M.is_lower(c)
	local comp = UTF8_VNCHAR_COMPONENT[c]
	if not comp then
		-- ASCII check: Pattern matching (slower but simple)
		return c:match("^[a-z]$") ~= nil
	end
	return comp.lo == c
end

--- Check if character is uppercase
--- @param c string Single character
--- @return boolean
function M.is_upper(c)
	local comp = UTF8_VNCHAR_COMPONENT[c]
	if not comp then
		return c:match("^[A-Z]$") ~= nil
	end
	return comp.up == c
end

--- Get character normalized to specified level
--- Level 1: Base character (no diacritics) - "á" → "a", "ă" → "a"
--- Level 2: No tone (shape preserved) - "á" → "a", "ắ" → "ă"
--- @param c string Character
--- @param level 1|2 Normalization level
--- @return string Normalized character
function M.level(c, level)
	local comp = UTF8_VNCHAR_COMPONENT[c]
	return comp and comp[level] or c
end

--- Decompose Vietnamese character into components
--- Returns base, level2, shape diacritic, and tone diacritic
--- @param c string Character to decompose
--- @return string base Level 1 base (e.g., "a" from "ắ")
--- @return string lv2 Level 2 (e.g., "ă" from "ắ")
--- @return Diacritic? shape Shape diacritic (Breve, Circumflex, Horn, etc.)
--- @return Diacritic? tone Tone diacritic (Acute, Grave, Hook, Tilde, Dot)
function M.decompose(c)
	local comp = UTF8_VNCHAR_COMPONENT[c]
	if not comp then
		return c, c, nil, nil
	end
	return comp[1], comp[2], comp.shape, comp.tone
end

--- Check if character is a Vietnamese vowel
--- @param c string Character to check
--- @param strict boolean? If true, only accepts base vowels (no tones/shapes)
--- @return boolean
function M.is_vowel(c, strict)
	local len = #c
	
	if len > 3 then
		return false -- Vietnamese chars are max 3 bytes
	end
	
	if strict then
		-- Strict mode: Check if base form is in vowel priority table
		return VOWEL_PRIORITY[M.lower_char(c)] ~= nil
	end
	
	if len > 1 then
		-- Multi-byte: Check UTF8 component table
		local comp = UTF8_VNCHAR_COMPONENT[c]
		-- Exclude đ/Đ (they have components but aren't vowels)
		return comp ~= nil and c ~= "đ" and c ~= "Đ"
	end
	
	-- Performance: Direct byte comparison instead of pattern matching
	local byte = string_byte(c)
	-- Vowels: a=97, e=101, i=105, o=111, u=117, y=121
	--         A=65, E=69,  I=73,  O=79,  U=85,  Y=89
	return (byte == 97 or byte == 101 or byte == 105 or byte == 111 or byte == 117 or byte == 121)
		or (byte == 65 or byte == 69 or byte == 73 or byte == 79 or byte == 85 or byte == 89)
end

--- Check if character is a level 1 vowel (base vowel, ASCII)
--- @param c string Character to check
--- @return boolean
function M.is_level1_vowel(c)
	if #c ~= 1 then
		return false
	end
	
	local byte = string_byte(c)
	return (byte == 97 or byte == 101 or byte == 105 or byte == 111 or byte == 117 or byte == 121)
		or (byte == 65 or byte == 69 or byte == 73 or byte == 79 or byte == 85 or byte == 89)
end

--- Check if character is a valid Vietnamese character
--- Includes: a-z, A-Z, and all Vietnamese diacritics
--- @param char string Character to check
--- @return boolean
function M.is_vietnamese(char)
	local len = #char
	
	if len == 1 then
		-- ASCII letters only
		local byte = string_byte(char)
		return (byte > 96 and byte < 123) or (byte > 64 and byte < 91)
	elseif len < 1 or len > 3 then
		return false
	end
	
	-- Multi-byte: Must be in Vietnamese character table
	return UTF8_VNCHAR_COMPONENT[char] ~= nil
end

--- Check if character is 'd' or 'đ' (any case)
--- Used for horizontal stroke (đ) detection
--- @param char string Character to check
--- @return boolean
function M.is_d(char)
	return char == "d" or char == "đ" or char == "D" or char == "Đ"
end

--- Check if character has a tone mark
--- @param c string Character to check
--- @return boolean
function M.has_tone(c)
	local len = #c
	
	if len < 2 or len > 3 then
		return false -- ASCII chars don't have tones
	end
	
	local comp = UTF8_VNCHAR_COMPONENT[c]
	return comp ~= nil and comp.tone ~= nil
end

--- Check if character has a shape diacritic
--- Shape diacritics: breve (ă), circumflex (â, ê, ô), horn (ơ, ư), stroke (đ)
--- @param c string Character to check
--- @return boolean
function M.has_shape(c)
	local len = #c
	
	if len < 2 or len > 3 then
		return false
	end
	
	local comp = UTF8_VNCHAR_COMPONENT[c]
	return comp ~= nil and comp.shape ~= nil
end

--- Extract tone mark from character
--- @param c string Character
--- @return Diacritic? tone Tone enum or nil
function M.get_tone(c)
	local len = #c
	
	if len < 2 or len > 3 then
		return nil
	end
	
	local comp = UTF8_VNCHAR_COMPONENT[c]
	return comp and comp.tone
end

--- Extract shape diacritic from character
--- @param c string Character
--- @return Diacritic? shape Shape enum or nil
function M.get_shape(c)
	local len = #c
	
	if len < 2 or len > 3 then
		return nil
	end
	
	local comp = UTF8_VNCHAR_COMPONENT[c]
	return comp and comp.shape
end

--- Remove tone mark from character
--- Preserves shape diacritic if present
--- Example: "ắ" → "ă", "á" → "a"
--- @param c string Character with potential tone
--- @return string lv2_char Character without tone (level 2)
--- @return Diacritic? tone Removed tone mark
function M.strip_tone(c)
	local len = #c
	
	if len < 2 or len > 3 then
		return c, nil -- ASCII has no tone
	end
	
	local comp = UTF8_VNCHAR_COMPONENT[c]
	if not comp then
		return c, nil
	end
	
	return comp[2], comp.tone -- Level 2 = no tone
end

--- Remove shape diacritic from character
--- Preserves tone if present
--- Example: "ắ" → "á", "ă" → "a"
--- @param c string Character with potential shape
--- @return string base_char Character without shape (may still have tone)
--- @return Diacritic? shape Removed shape diacritic
function M.strip_shape(c)
	local len = #c
	
	if len < 2 or len > 3 then
		return c, nil
	end
	
	local comp = UTF8_VNCHAR_COMPONENT[c]
	if not comp or not comp.shape then
		return c, nil
	end
	
	local lv1 = comp[1] -- Base character
	local curr_tone = comp.tone
	
	-- If has tone, restore it on the base character
	if curr_tone then
		local diacritic_map = DIACRITIC_MAP[lv1]
		if diacritic_map then
			return diacritic_map[curr_tone] or c, comp.shape
		end
	end
	
	return lv1, comp.shape
end

--- Remove all diacritics from character
--- Returns base form (level 1)
--- @param c string Character
--- @return string base Base character (e.g., "a" from "ắ")
--- @return Diacritic? shape Shape diacritic if any
--- @return Diacritic? tone Tone diacritic if any
function M.strip_all(c)
	local len = #c
	
	if len < 2 or len > 3 then
		return c, nil, nil
	end
	
	local comp = UTF8_VNCHAR_COMPONENT[c]
	if not comp then
		return c, nil, nil
	end
	
	return comp[1], comp.shape, comp.tone
end

--- Add tone mark to level 2 character (shape preserved, no existing tone)
--- Example: "ă" + Acute → "ắ"
--- @param lv2_c string Level 2 character (no tone)
--- @param tone Diacritic Tone to apply
--- @return string result Character with tone applied
--- @return boolean success True if tone was applied
function M.merge_tone(lv2_c, tone)
	local tone_map = DIACRITIC_MAP[lv2_c]
	
	if not tone_map then
		return lv2_c, false -- Not a valid Vietnamese vowel
	end
	
	local result = tone_map[tone]
	return result or lv2_c, result ~= nil
end

--- Merge diacritic (tone or shape) into character
--- Handles both tone and shape application with force option
--- @param c string Base character
--- @param diacritic Diacritic Diacritic to apply
--- @param force boolean? If true, replace existing diacritic
--- @return string result Character with diacritic applied
--- @return Diacritic? replaced Replaced diacritic if any
function M.merge_diacritic(c, diacritic, force)
	-- Special case: Flat (no tone) = remove tone
	if Diacritic.is_flat(diacritic) then
		return M.strip_tone(c)
	end
	
	local is_tone = Diacritic.is_tone(diacritic)
	local lv1, lv2, shape, tone = M.decompose(c)
	
	if is_tone then
		-- Apply tone mark
		local tone_map = DIACRITIC_MAP[lv2]
		if not tone_map then
			return c, nil -- Not a vowel
		end
		
		if not force and tone then
			return c, nil -- Already has tone, don't replace
		end
		
		return tone_map[diacritic] or c, tone
	end
	
	-- Apply shape diacritic
	local shape_map = DIACRITIC_MAP[lv1]
	if not shape_map then
		return c, nil -- Not a vowel
	end
	
	if not force and shape then
		return c, nil -- Already has shape
	end
	
	local shaped = shape_map[diacritic]
	if not shaped then
		return c, nil -- This shape not applicable to this vowel
	end
	
	-- Restore tone if character had one
	if tone then
		local shaped_map = DIACRITIC_MAP[shaped]
		if shaped_map then
			return shaped_map[tone] or shaped, shape
		end
	end
	
	return shaped, shape
end

return M

