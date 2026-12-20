class_name Pronouns
## The CURRENT hero's pronouns in texts: "Dame" heroes are women, "Sir" heroes men.
## Write texts with he / him / his / himself and wrap them: Pronouns.fit("He remembers...").
## main.gd sets "female" whenever a new hero is chosen. Texts about "the hero" in general
## (main menu, Codex) are not wrapped.

static var female: bool = false
static var _re: RegEx

const SWAP := {"he": "she", "him": "her", "his": "her", "himself": "herself"}


## True for a hero name like "Dame Wren".
static func is_female_name(hero_name: String) -> bool:
	return hero_name.begins_with("Dame ")


static func fit(text: String) -> String:
	if not female:
		return text
	if _re == null:
		_re = RegEx.create_from_string("\\b([Hh][Ee]|[Hh][Ii][Mm]|[Hh][Ii][Ss]|[Hh][Ii][Mm][Ss][Ee][Ll][Ff])\\b")
	var out := ""
	var last := 0
	for m in _re.search_all(text):
		var word := m.get_string()
		var swap: String = SWAP[word.to_lower()]
		if word == word.to_upper() and word.length() > 1:
			swap = swap.to_upper()
		elif word[0] == word[0].to_upper():
			swap = swap.capitalize()
		out += text.substr(last, m.get_start() - last) + swap
		last = m.get_end()
	return out + text.substr(last)
