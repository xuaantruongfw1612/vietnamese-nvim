local M = {}

--- Diacritic type enumeration
--- Used to identify tone marks and shape diacritics
--- @enum Diacritic
local Diacritic = {
	Flat = 0,             -- No tone (removal indicator)
	Acute = 1,            -- Sắc (á)
	Grave = 2,            -- Huyền (à)
	Hook = 3,             -- Hỏi (ả)
	Tilde = 4,            -- Ngã (ã)
	Dot = 5,              -- Nặng (ạ)
	Circumflex = 6,       -- Mũ (â, ê, ô)
	Breve = 7,            -- Trăng (ă)
	Horn = 8,             -- Móc (ơ, ư)
	HorizontalStroke = 9, -- Đ
}

--- Diacritic type checking utilities
function Diacritic.is_flat(diacritic)
	return diacritic == 0
end

function Diacritic.is_tone(diacritic)
	return diacritic > 0 and diacritic < 6
end

function Diacritic.is_shape(diacritic)
	return diacritic > 5
end

function Diacritic.is_no_tone(diacritic)
	return diacritic == nil or diacritic == 0
end

-- Performance: Cache diacritic constants for faster access
local DIACRITIC_ACUTE = Diacritic.Acute
local DIACRITIC_GRAVE = Diacritic.Grave
local DIACRITIC_HOOK = Diacritic.Hook
local DIACRITIC_TILDE = Diacritic.Tilde
local DIACRITIC_DOT = Diacritic.Dot
local DIACRITIC_CIRCUMFLEX = Diacritic.Circumflex
local DIACRITIC_BREVE = Diacritic.Breve
local DIACRITIC_HORN = Diacritic.Horn
local DIACRITIC_HORIZONTAL_STROKE = Diacritic.HorizontalStroke

M.Diacritic = Diacritic

-- Autocmd group for plugin (created once)
M.AUGROUP = vim.api.nvim_create_augroup("vietnamese.nvim", { clear = true })

--- Vowel priority for tone mark placement
--- Lower number = higher priority (receives tone mark first)
M.VOWEL_PRIORITY = {
	["ơ"] = 0,
	["ê"] = 1,
	["ă"] = 2,
	["ô"] = 3,
	["â"] = 4,
	["ư"] = 5,
	["a"] = 6,
	["o"] = 7,
	["e"] = 8,
	["i"] = 9,
	["u"] = 10,
	["y"] = 11,
}

--- Vietnamese character component decomposition table
--- Maps each Vietnamese character to: [base, level2, shape?, tone?, up, lo]
--- Structure: ["char"] = { base_char, level2_char, [shape=X], [tone=Y], up=uppercase, lo=lowercase }
M.UTF8_VNCHAR_COMPONENT = {
	-- Lowercase a family
	["á"] = { "a", "a", tone = DIACRITIC_ACUTE, up = "Á", lo = "á" },
	["à"] = { "a", "a", tone = DIACRITIC_GRAVE, up = "À", lo = "à" },
	["ả"] = { "a", "a", tone = DIACRITIC_HOOK, up = "Ả", lo = "ả" },
	["ã"] = { "a", "a", tone = DIACRITIC_TILDE, up = "Ã", lo = "ã" },
	["ạ"] = { "a", "a", tone = DIACRITIC_DOT, up = "Ạ", lo = "ạ" },
	
	["ă"] = { "a", "ă", shape = DIACRITIC_BREVE, up = "Ă", lo = "ă" },
	["ắ"] = { "a", "ă", shape = DIACRITIC_BREVE, tone = DIACRITIC_ACUTE, up = "Ắ", lo = "ắ" },
	["ằ"] = { "a", "ă", shape = DIACRITIC_BREVE, tone = DIACRITIC_GRAVE, up = "Ằ", lo = "ằ" },
	["ẳ"] = { "a", "ă", shape = DIACRITIC_BREVE, tone = DIACRITIC_HOOK, up = "Ẳ", lo = "ẳ" },
	["ẵ"] = { "a", "ă", shape = DIACRITIC_BREVE, tone = DIACRITIC_TILDE, up = "Ẵ", lo = "ẵ" },
	["ặ"] = { "a", "ă", shape = DIACRITIC_BREVE, tone = DIACRITIC_DOT, up = "Ặ", lo = "ặ" },
	
	["â"] = { "a", "â", shape = DIACRITIC_CIRCUMFLEX, up = "Â", lo = "â" },
	["ấ"] = { "a", "â", shape = DIACRITIC_CIRCUMFLEX, tone = DIACRITIC_ACUTE, up = "Ấ", lo = "ấ" },
	["ầ"] = { "a", "â", shape = DIACRITIC_CIRCUMFLEX, tone = DIACRITIC_GRAVE, up = "Ầ", lo = "ầ" },
	["ẩ"] = { "a", "â", shape = DIACRITIC_CIRCUMFLEX, tone = DIACRITIC_HOOK, up = "Ẩ", lo = "ẩ" },
	["ẫ"] = { "a", "â", shape = DIACRITIC_CIRCUMFLEX, tone = DIACRITIC_TILDE, up = "Ẫ", lo = "ẫ" },
	["ậ"] = { "a", "â", shape = DIACRITIC_CIRCUMFLEX, tone = DIACRITIC_DOT, up = "Ậ", lo = "ậ" },
	
	-- Lowercase e family
	["é"] = { "e", "e", tone = DIACRITIC_ACUTE, up = "É", lo = "é" },
	["è"] = { "e", "e", tone = DIACRITIC_GRAVE, up = "È", lo = "è" },
	["ẻ"] = { "e", "e", tone = DIACRITIC_HOOK, up = "Ẻ", lo = "ẻ" },
	["ẽ"] = { "e", "e", tone = DIACRITIC_TILDE, up = "Ẽ", lo = "ẽ" },
	["ẹ"] = { "e", "e", tone = DIACRITIC_DOT, up = "Ẹ", lo = "ẹ" },
	
	["ê"] = { "e", "ê", shape = DIACRITIC_CIRCUMFLEX, up = "Ê", lo = "ê" },
	["ế"] = { "e", "ê", shape = DIACRITIC_CIRCUMFLEX, tone = DIACRITIC_ACUTE, up = "Ế", lo = "ế" },
	["ề"] = { "e", "ê", shape = DIACRITIC_CIRCUMFLEX, tone = DIACRITIC_GRAVE, up = "Ề", lo = "ề" },
	["ể"] = { "e", "ê", shape = DIACRITIC_CIRCUMFLEX, tone = DIACRITIC_HOOK, up = "Ể", lo = "ể" },
	["ễ"] = { "e", "ê", shape = DIACRITIC_CIRCUMFLEX, tone = DIACRITIC_TILDE, up = "Ễ", lo = "ễ" },
	["ệ"] = { "e", "ê", shape = DIACRITIC_CIRCUMFLEX, tone = DIACRITIC_DOT, up = "Ệ", lo = "ệ" },
	
	-- Lowercase i family
	["í"] = { "i", "i", tone = DIACRITIC_ACUTE, up = "Í", lo = "í" },
	["ì"] = { "i", "i", tone = DIACRITIC_GRAVE, up = "Ì", lo = "ì" },
	["ỉ"] = { "i", "i", tone = DIACRITIC_HOOK, up = "Ỉ", lo = "ỉ" },
	["ĩ"] = { "i", "i", tone = DIACRITIC_TILDE, up = "Ĩ", lo = "ĩ" },
	["ị"] = { "i", "i", tone = DIACRITIC_DOT, up = "Ị", lo = "ị" },
	
	-- Lowercase o family
	["ó"] = { "o", "o", tone = DIACRITIC_ACUTE, up = "Ó", lo = "ó" },
	["ò"] = { "o", "o", tone = DIACRITIC_GRAVE, up = "Ò", lo = "ò" },
	["ỏ"] = { "o", "o", tone = DIACRITIC_HOOK, up = "Ỏ", lo = "ỏ" },
	["õ"] = { "o", "o", tone = DIACRITIC_TILDE, up = "Õ", lo = "õ" },
	["ọ"] = { "o", "o", tone = DIACRITIC_DOT, up = "Ọ", lo = "ọ" },
	
	["ô"] = { "o", "ô", shape = DIACRITIC_CIRCUMFLEX, up = "Ô", lo = "ô" },
	["ố"] = { "o", "ô", shape = DIACRITIC_CIRCUMFLEX, tone = DIACRITIC_ACUTE, up = "Ố", lo = "ố" },
	["ồ"] = { "o", "ô", shape = DIACRITIC_CIRCUMFLEX, tone = DIACRITIC_GRAVE, up = "Ồ", lo = "ồ" },
	["ổ"] = { "o", "ô", shape = DIACRITIC_CIRCUMFLEX, tone = DIACRITIC_HOOK, up = "Ổ", lo = "ổ" },
	["ỗ"] = { "o", "ô", shape = DIACRITIC_CIRCUMFLEX, tone = DIACRITIC_TILDE, up = "Ỗ", lo = "ỗ" },
	["ộ"] = { "o", "ô", shape = DIACRITIC_CIRCUMFLEX, tone = DIACRITIC_DOT, up = "Ộ", lo = "ộ" },
	
	["ơ"] = { "o", "ơ", shape = DIACRITIC_HORN, up = "Ơ", lo = "ơ" },
	["ớ"] = { "o", "ơ", shape = DIACRITIC_HORN, tone = DIACRITIC_ACUTE, up = "Ớ", lo = "ớ" },
	["ờ"] = { "o", "ơ", shape = DIACRITIC_HORN, tone = DIACRITIC_GRAVE, up = "Ờ", lo = "ờ" },
	["ở"] = { "o", "ơ", shape = DIACRITIC_HORN, tone = DIACRITIC_HOOK, up = "Ở", lo = "ở" },
	["ỡ"] = { "o", "ơ", shape = DIACRITIC_HORN, tone = DIACRITIC_TILDE, up = "Ỡ", lo = "ỡ" },
	["ợ"] = { "o", "ơ", shape = DIACRITIC_HORN, tone = DIACRITIC_DOT, up = "Ợ", lo = "ợ" },
	
	-- Lowercase u family
	["ú"] = { "u", "u", tone = DIACRITIC_ACUTE, up = "Ú", lo = "ú" },
	["ù"] = { "u", "u", tone = DIACRITIC_GRAVE, up = "Ù", lo = "ù" },
	["ủ"] = { "u", "u", tone = DIACRITIC_HOOK, up = "Ủ", lo = "ủ" },
	["ũ"] = { "u", "u", tone = DIACRITIC_TILDE, up = "Ũ", lo = "ũ" },
	["ụ"] = { "u", "u", tone = DIACRITIC_DOT, up = "Ụ", lo = "ụ" },
	
	["ư"] = { "u", "ư", shape = DIACRITIC_HORN, up = "Ư", lo = "ư" },
	["ứ"] = { "u", "ư", shape = DIACRITIC_HORN, tone = DIACRITIC_ACUTE, up = "Ứ", lo = "ứ" },
	["ừ"] = { "u", "ư", shape = DIACRITIC_HORN, tone = DIACRITIC_GRAVE, up = "Ừ", lo = "ừ" },
	["ử"] = { "u", "ư", shape = DIACRITIC_HORN, tone = DIACRITIC_HOOK, up = "Ử", lo = "ử" },
	["ữ"] = { "u", "ư", shape = DIACRITIC_HORN, tone = DIACRITIC_TILDE, up = "Ữ", lo = "ữ" },
	["ự"] = { "u", "ư", shape = DIACRITIC_HORN, tone = DIACRITIC_DOT, up = "Ự", lo = "ự" },
	
	-- Lowercase y family
	["ý"] = { "y", "y", tone = DIACRITIC_ACUTE, up = "Ý", lo = "ý" },
	["ỳ"] = { "y", "y", tone = DIACRITIC_GRAVE, up = "Ỳ", lo = "ỳ" },
	["ỷ"] = { "y", "y", tone = DIACRITIC_HOOK, up = "Ỷ", lo = "ỷ" },
	["ỹ"] = { "y", "y", tone = DIACRITIC_TILDE, up = "Ỹ", lo = "ỹ" },
	["ỵ"] = { "y", "y", tone = DIACRITIC_DOT, up = "Ỵ", lo = "ỵ" },
	
	-- Lowercase d with stroke
	["đ"] = { "d", "d", shape = DIACRITIC_HORIZONTAL_STROKE, up = "Đ", lo = "đ" },
	
	-- Uppercase A family
	["Á"] = { "A", "A", tone = DIACRITIC_ACUTE, lo = "á", up = "Á" },
	["À"] = { "A", "A", tone = DIACRITIC_GRAVE, lo = "à", up = "À" },
	["Ả"] = { "A", "A", tone = DIACRITIC_HOOK, lo = "ả", up = "Ả" },
	["Ã"] = { "A", "A", tone = DIACRITIC_TILDE, lo = "ã", up = "Ã" },
	["Ạ"] = { "A", "A", tone = DIACRITIC_DOT, lo = "ạ", up = "Ạ" },
	
	["Ă"] = { "A", "Ă", shape = DIACRITIC_BREVE, lo = "ă", up = "Ă" },
	["Ắ"] = { "A", "Ă", shape = DIACRITIC_BREVE, tone = DIACRITIC_ACUTE, lo = "ắ", up = "Ắ" },
	["Ằ"] = { "A", "Ă", shape = DIACRITIC_BREVE, tone = DIACRITIC_GRAVE, lo = "ằ", up = "Ằ" },
	["Ẳ"] = { "A", "Ă", shape = DIACRITIC_BREVE, tone = DIACRITIC_HOOK, lo = "ẳ", up = "Ẳ" },
	["Ẵ"] = { "A", "Ă", shape = DIACRITIC_BREVE, tone = DIACRITIC_TILDE, lo = "ẵ", up = "Ẵ" },
	["Ặ"] = { "A", "Ă", shape = DIACRITIC_BREVE, tone = DIACRITIC_DOT, lo = "ặ", up = "Ặ" },
	
	["Â"] = { "A", "Â", shape = DIACRITIC_CIRCUMFLEX, lo = "â", up = "Â" },
	["Ấ"] = { "A", "Â", shape = DIACRITIC_CIRCUMFLEX, tone = DIACRITIC_ACUTE, lo = "ấ", up = "Ấ" },
	["Ầ"] = { "A", "Â", shape = DIACRITIC_CIRCUMFLEX, tone = DIACRITIC_GRAVE, lo = "ầ", up = "Ầ" },
	["Ẩ"] = { "A", "Â", shape = DIACRITIC_CIRCUMFLEX, tone = DIACRITIC_HOOK, lo = "ẩ", up = "Ẩ" },
	["Ẫ"] = { "A", "Â", shape = DIACRITIC_CIRCUMFLEX, tone = DIACRITIC_TILDE, lo = "ẫ", up = "Ẫ" },
	["Ậ"] = { "A", "Â", shape = DIACRITIC_CIRCUMFLEX, tone = DIACRITIC_DOT, lo = "ậ", up = "Ậ" },
	
	-- Uppercase E family
	["É"] = { "E", "E", tone = DIACRITIC_ACUTE, lo = "é", up = "É" },
	["È"] = { "E", "E", tone = DIACRITIC_GRAVE, lo = "è", up = "È" },
	["Ẻ"] = { "E", "E", tone = DIACRITIC_HOOK, lo = "ẻ", up = "Ẻ" },
	["Ẽ"] = { "E", "E", tone = DIACRITIC_TILDE, lo = "ẽ", up = "Ẽ" },
	["Ẹ"] = { "E", "E", tone = DIACRITIC_DOT, lo = "ẹ", up = "Ẹ" },
	
	["Ê"] = { "E", "Ê", shape = DIACRITIC_CIRCUMFLEX, lo = "ê", up = "Ê" },
	["Ế"] = { "E", "Ê", shape = DIACRITIC_CIRCUMFLEX, tone = DIACRITIC_ACUTE, lo = "ế", up = "Ế" },
	["Ề"] = { "E", "Ê", shape = DIACRITIC_CIRCUMFLEX, tone = DIACRITIC_GRAVE, lo = "ề", up = "Ề" },
	["Ể"] = { "E", "Ê", shape = DIACRITIC_CIRCUMFLEX, tone = DIACRITIC_HOOK, lo = "ể", up = "Ể" },
	["Ễ"] = { "E", "Ê", shape = DIACRITIC_CIRCUMFLEX, tone = DIACRITIC_TILDE, lo = "ễ", up = "Ễ" },
	["Ệ"] = { "E", "Ê", shape = DIACRITIC_CIRCUMFLEX, tone = DIACRITIC_DOT, lo = "ệ", up = "Ệ" },
	
	-- Uppercase I family
	["Í"] = { "I", "I", tone = DIACRITIC_ACUTE, lo = "í", up = "Í" },
	["Ì"] = { "I", "I", tone = DIACRITIC_GRAVE, lo = "ì", up = "Ì" },
	["Ỉ"] = { "I", "I", tone = DIACRITIC_HOOK, lo = "ỉ", up = "Ỉ" },
	["Ĩ"] = { "I", "I", tone = DIACRITIC_TILDE, lo = "ĩ", up = "Ĩ" },
	["Ị"] = { "I", "I", tone = DIACRITIC_DOT, lo = "ị", up = "Ị" },
	
	-- Uppercase O family
	["Ó"] = { "O", "O", tone = DIACRITIC_ACUTE, lo = "ó", up = "Ó" },
	["Ò"] = { "O", "O", tone = DIACRITIC_GRAVE, lo = "ò", up = "Ò" },
	["Ỏ"] = { "O", "O", tone = DIACRITIC_HOOK, lo = "ỏ", up = "Ỏ" },
	["Õ"] = { "O", "O", tone = DIACRITIC_TILDE, lo = "õ", up = "Õ" },
	["Ọ"] = { "O", "O", tone = DIACRITIC_DOT, lo = "ọ", up = "Ọ" },
	
	["Ô"] = { "O", "Ô", shape = DIACRITIC_CIRCUMFLEX, lo = "ô", up = "Ô" },
	["Ố"] = { "O", "Ô", shape = DIACRITIC_CIRCUMFLEX, tone = DIACRITIC_ACUTE, lo = "ố", up = "Ố" },
	["Ồ"] = { "O", "Ô", shape = DIACRITIC_CIRCUMFLEX, tone = DIACRITIC_GRAVE, lo = "ồ", up = "Ồ" },
	["Ổ"] = { "O", "Ô", shape = DIACRITIC_CIRCUMFLEX, tone = DIACRITIC_HOOK, lo = "ổ", up = "Ổ" },
	["Ỗ"] = { "O", "Ô", shape = DIACRITIC_CIRCUMFLEX, tone = DIACRITIC_TILDE, lo = "ỗ", up = "Ỗ" },
	["Ộ"] = { "O", "Ô", shape = DIACRITIC_CIRCUMFLEX, tone = DIACRITIC_DOT, lo = "ộ", up = "Ộ" },
	
	["Ơ"] = { "O", "Ơ", shape = DIACRITIC_HORN, lo = "ơ", up = "Ơ" },
	["Ớ"] = { "O", "Ơ", shape = DIACRITIC_HORN, tone = DIACRITIC_ACUTE, lo = "ớ", up = "Ớ" },
	["Ờ"] = { "O", "Ơ", shape = DIACRITIC_HORN, tone = DIACRITIC_GRAVE, lo = "ờ", up = "Ờ" },
	["Ở"] = { "O", "Ơ", shape = DIACRITIC_HORN, tone = DIACRITIC_HOOK, lo = "ở", up = "Ở" },
	["Ỡ"] = { "O", "Ơ", shape = DIACRITIC_HORN, tone = DIACRITIC_TILDE, lo = "ỡ", up = "Ỡ" },
	["Ợ"] = { "O", "Ơ", shape = DIACRITIC_HORN, tone = DIACRITIC_DOT, lo = "ợ", up = "Ợ" },
	
	-- Uppercase U family
	["Ú"] = { "U", "U", tone = DIACRITIC_ACUTE, lo = "ú", up = "Ú" },
	["Ù"] = { "U", "U", tone = DIACRITIC_GRAVE, lo = "ù", up = "Ù" },
	["Ủ"] = { "U", "U", tone = DIACRITIC_HOOK, lo = "ủ", up = "Ủ" },
	["Ũ"] = { "U", "U", tone = DIACRITIC_TILDE, lo = "ũ", up = "Ũ" },
	["Ụ"] = { "U", "U", tone = DIACRITIC_DOT, lo = "ụ", up = "Ụ" },
	
	["Ư"] = { "U", "Ư", shape = DIACRITIC_HORN, lo = "ư", up = "Ư" },
	["Ứ"] = { "U", "Ư", shape = DIACRITIC_HORN, tone = DIACRITIC_ACUTE, lo = "ứ", up = "Ứ" },
	["Ừ"] = { "U", "Ư", shape = DIACRITIC_HORN, tone = DIACRITIC_GRAVE, lo = "ừ", up = "Ừ" },
	["Ử"] = { "U", "Ư", shape = DIACRITIC_HORN, tone = DIACRITIC_HOOK, lo = "ử", up = "Ử" },
	["Ữ"] = { "U", "Ư", shape = DIACRITIC_HORN, tone = DIACRITIC_TILDE, lo = "ữ", up = "Ữ" },
	["Ự"] = { "U", "Ư", shape = DIACRITIC_HORN, tone = DIACRITIC_DOT, lo = "ự", up = "Ự" },
	
	-- Uppercase Y family
	["Ý"] = { "Y", "Y", tone = DIACRITIC_ACUTE, lo = "ý", up = "Ý" },
	["Ỳ"] = { "Y", "Y", tone = DIACRITIC_GRAVE, lo = "ỳ", up = "Ỳ" },
	["Ỷ"] = { "Y", "Y", tone = DIACRITIC_HOOK, lo = "ỷ", up = "Ỷ" },
	["Ỹ"] = { "Y", "Y", tone = DIACRITIC_TILDE, lo = "ỹ", up = "Ỹ" },
	["Ỵ"] = { "Y", "Y", tone = DIACRITIC_DOT, lo = "ỵ", up = "Ỵ" },
	
	-- Uppercase D with stroke
	["Đ"] = { "D", "D", shape = DIACRITIC_HORIZONTAL_STROKE, up = "Đ", lo = "đ" },
}

--- Diacritic application map
--- Maps: base_character -> { [tone_index] = result, [shape_constant] = result }
--- Array indices [1-5] = tones (Acute, Grave, Hook, Tilde, Dot)
--- Named indices [DIACRITIC_*] = shapes (Circumflex, Breve, Horn, HorizontalStroke)
M.DIACRITIC_MAP = {
	-- Lowercase vowels
	a = { "á", "à", "ả", "ã", "ạ", [DIACRITIC_CIRCUMFLEX] = "â", [DIACRITIC_BREVE] = "ă" },
	["ă"] = { "ắ", "ằ", "ẳ", "ẵ", "ặ" },
	["â"] = { "ấ", "ầ", "ẩ", "ẫ", "ậ" },
	
	e = { "é", "è", "ẻ", "ẽ", "ẹ", [DIACRITIC_CIRCUMFLEX] = "ê" },
	["ê"] = { "ế", "ề", "ể", "ễ", "ệ" },
	
	i = { "í", "ì", "ỉ", "ĩ", "ị" },
	
	o = { "ó", "ò", "ỏ", "õ", "ọ", [DIACRITIC_CIRCUMFLEX] = "ô", [DIACRITIC_HORN] = "ơ" },
	["ô"] = { "ố", "ồ", "ổ", "ỗ", "ộ" },
	["ơ"] = { "ớ", "ờ", "ở", "ỡ", "ợ" },
	
	u = { "ú", "ù", "ủ", "ũ", "ụ", [DIACRITIC_HORN] = "ư" },
	["ư"] = { "ứ", "ừ", "ử", "ữ", "ự" },
	
	y = { "ý", "ỳ", "ỷ", "ỹ", "ỵ" },
	
	d = { [DIACRITIC_HORIZONTAL_STROKE] = "đ" },
	
	-- Uppercase vowels
	A = { "Á", "À", "Ả", "Ã", "Ạ", [DIACRITIC_CIRCUMFLEX] = "Â", [DIACRITIC_BREVE] = "Ă" },
	["Ă"] = { "Ắ", "Ằ", "Ẳ", "Ẵ", "Ặ" },
	["Â"] = { "Ấ", "Ầ", "Ẩ", "Ẫ", "Ậ" },
	
	E = { "É", "È", "Ẻ", "Ẽ", "Ẹ", [DIACRITIC_CIRCUMFLEX] = "Ê" },
	["Ê"] = { "Ế", "Ề", "Ể", "Ễ", "Ệ" },
	
	I = { "Í", "Ì", "Ỉ", "Ĩ", "Ị" },
	
	O = { "Ó", "Ò", "Ỏ", "Õ", "Ọ", [DIACRITIC_CIRCUMFLEX] = "Ô", [DIACRITIC_HORN] = "Ơ" },
	["Ô"] = { "Ố", "Ồ", "Ổ", "Ỗ", "Ộ" },
	["Ơ"] = { "Ớ", "Ờ", "Ở", "Ỡ", "Ợ" },
	
	U = { "Ú", "Ù", "Ủ", "Ũ", "Ụ", [DIACRITIC_HORN] = "Ư" },
	["Ư"] = { "Ứ", "Ừ", "Ử", "Ữ", "Ự" },
	
	Y = { "Ý", "Ỳ", "Ỷ", "Ỹ", "Ỵ" },
	
	D = { [DIACRITIC_HORIZONTAL_STROKE] = "Đ" },
}

--- Vietnamese vowel sequence validation map
--- Maps: sequence_string -> { tone_position_offset } | false | nil
--- - { tone_offset }: Valid sequence, tone goes at start_index + offset
--- - false: Ambiguous/transitional sequence (needs shape to become valid)
--- - nil: Invalid Vietnamese sequence
M.VOWEL_SEQS = {
	-- Simple diphthongs and triphthongs
	["ai"] = { 0 }, ["ao"] = { 0 }, ["au"] = { 0 }, ["âu"] = { 0 },
	["ay"] = { 0 }, ["ây"] = { 0 },
	
	-- i-initial sequences
	["ia"] = { 0 }, ["ie"] = false, ["iê"] = { 1 }, ["iu"] = { 0 }, ["iêu"] = { 1 },
	
	-- y-initial sequences
	["ye"] = false, ["yê"] = { 1 }, ["yêu"] = { 1 },
	
	-- e-initial sequences
	["eo"] = { 0 }, ["eu"] = false, ["êu"] = { 0 },
	
	-- o-initial sequences
	["oa"] = { 1 }, ["oă"] = { 1 }, ["oay"] = { 1 }, ["oai"] = { 1 },
	["oau"] = { 1 }, ["oao"] = { 1 }, ["oo"] = false,
	["oi"] = { 0 }, ["ôi"] = { 0 }, ["ơi"] = { 0 },
	["oe"] = { 1 }, ["oeo"] = { 1 },
	
	-- u-initial sequences
	["ua"] = { 0 }, ["uao"] = { 1 }, ["ưa"] = { 0 }, ["uă"] = { 1 },
	["uâ"] = { 1 }, ["uây"] = { 1 },
	["ue"] = false, ["uê"] = { 1 },
	["ui"] = { 0 }, ["ưi"] = { 0 },
	["uy"] = { 1 }, ["uyu"] = { 1 }, ["uya"] = { 1 },
	["uye"] = false, ["uyê"] = { 2 },
	["uu"] = false, ["ưu"] = { 0 },
	
	-- uo/ươ sequences (complex)
	["uo"] = false, ["uô"] = { 1 }, ["uôi"] = { 1 },
	["ưo"] = false, ["uơ"] = { 1 }, ["ươ"] = { 1 },
	["uoi"] = false, ["uơi"] = false, ["ưoi"] = false, ["ươi"] = { 1 },
	["uou"] = false, ["uơu"] = false, ["ưou"] = false, ["ươu"] = { 1 },
}

--- Valid Vietnamese onset (initial consonant) clusters
--- Includes standard and teen slang variations
M.ONSETS = {
	["b"] = true,
	["c"] = true,
	["ch"] = true,
	["z"] = true,  -- Teen slang: replaces d/gi
	["d"] = true,
	["đ"] = true,
	["g"] = true,
	["j"] = true,  -- Teen slang: replaces gi
	["gh"] = true,
	["gi"] = true,
	["h"] = true,
	["k"] = true,
	["kh"] = true,
	["l"] = true,
	["m"] = true,
	["n"] = true,
	["ng"] = true,
	["ngh"] = true,
	["nh"] = true,
	["p"] = true,
	["f"] = true,  -- Teen slang: replaces ph
	["ph"] = true,
	["qu"] = true,
	["r"] = true,
	["s"] = true,
	["t"] = true,
	["th"] = true,
	["tr"] = true,
	["v"] = true,
	["x"] = true,
	[""] = true,   -- Empty onset (vowel-initial words)
}

--- Valid Vietnamese coda (final consonant) clusters
M.CODAS = {
	["c"] = true,
	["ch"] = true,
	["m"] = true,
	["n"] = true,
	["ng"] = true,
	["nh"] = true,
	["p"] = true,
	["t"] = true,
	[""] = true,   -- Empty coda (open syllables)
}

return M

