extends RefCounted
## Classes, subclasses e níveis: só dados. Os poderes ficam em scripts/crypt/powers.gd.
## Os ids "warrior", "mage" e "assassin" vêm dos primeiros saves e foram mantidos.

const SUBCLASS_LEVEL := 10
const MAX_LEVEL := 20
## Dano extra por nível.
const LEVEL_POWER := 0.04
const MAIN := {
	"warrior": {"name": "Dreadknight", "role": "Tanque", "weapon": "Espada e escudo", "hearts": 4,
		"energy": 100.0, "reach": 28.0, "tint": Color("#46a8a8"),
		"skill": "Investida", "text": "Avança atropelando inimigos e ganha uma barreira."},
	"assassin": {"name": "Nightblade", "role": "Assassino", "weapon": "Adagas", "hearts": 3,
		"energy": 110.0, "reach": 28.0, "tint": Color("#d8404c"), "speed": 1.2, "dash_cost": 20.0,
		"skill": "Passo Vazio", "text": "Avanço cortante, invulnerável por um instante."},
	"deadeye": {"name": "Deadeye", "role": "Distância", "weapon": "Arco", "hearts": 3,
		"energy": 110.0, "reach": 66.0, "tint": Color("#8cc85c"), "speed": 1.1, "dash_cost": 25.0,
		"skill": "Marca", "text": "O alvo marcado recebe 50% mais dano."},
	"mage": {"name": "Warlock", "role": "Magia em área", "weapon": "Cajado", "hearts": 3,
		"energy": 125.0, "reach": 66.0, "tint": Color("#d080f8"),
		"skill": "Explosão Oca", "text": "Projétil que explode e atinge todos em volta."},
	"templar": {"name": "Templar", "role": "Suporte e cura", "weapon": "Maça e relicário", "hearts": 4,
		"energy": 110.0, "reach": 28.0, "tint": Color("#ffd880"), "speed": 0.95,
		"skill": "Chama Sagrada", "text": "Área que cura aliados e queima inimigos."},
	"berserker": {"name": "Berserker", "role": "Dano em área", "weapon": "Machados duplos", "hearts": 4,
		"energy": 90.0, "reach": 29.0, "tint": Color("#ff8a3c"), "speed": 1.05,
		"skill": "Fúria", "text": "Cada morte aumenta seu dano e velocidade."},
}
## HYBRIDS[principal][subclasse] = [nome, descrição]. A ordem importa: são 30 pares.
const HYBRIDS := {
	"warrior": {
		"assassin": ["Voidreaver", "A investida vira um teleporte em cadeia que golpeia vários inimigos. Matar devolve a energia."],
		"deadeye": ["Dragoon", "Arremessa uma lança que puxa o inimigo até você."],
		"mage": ["Runeblade", "Os golpes acumulam runas que explodem sozinhas em uma onda ao redor."],
		"templar": ["Doomguard", "Aura que reduz o dano do grupo e cura a cada inimigo derrotado."],
		"berserker": ["Juggernaut", "A investida termina em um impacto. Quanto mais atingidos, maior a barreira."],
	},
	"assassin": {
		"warrior": ["Bladedancer", "Turbilhão de adagas em movimento. Cada morte acelera golpes e passos."],
		"deadeye": ["Phantom Stalker", "Fica invisível. O primeiro golpe causa dano triplo em alvo marcado."],
		"mage": ["Mirage", "Deixa clones de sombra que repetem seus golpes."],
		"templar": ["Soulreaper", "Rouba vida dos inimigos. Ao matar, cura o aliado mais ferido."],
		"berserker": ["Bloodfang", "O avanço deixa cortes que sangram. Morte por sangramento devolve a energia."],
	},
	"deadeye": {
		"warrior": ["Ironstrider", "Rajadas em leque enquanto anda. Acertos de perto recarregam a barreira."],
		"assassin": ["Ghostshot", "Salta para trás, some e solta um tiro que atravessa todos na linha."],
		"mage": ["Starbow", "Flechas de energia que perseguem inimigos e se dividem."],
		"templar": ["Dawnstrider", "Flechas de luz que ferem inimigos e curam aliados."],
		"berserker": ["Predator", "Cada morte acelera os disparos. No auge, cada tiro sai triplicado."],
	},
	"mage": {
		"warrior": ["Spellblade", "Lâmina arcana de longo alcance. Cada feitiço lançado dá um escudo."],
		"assassin": ["Voidwalker", "Abre duas fendas, teleporta entre elas e amaldiçoa quem estiver perto."],
		"deadeye": ["Stormcaller", "Marca os alvos em volta e faz raios caírem sobre todos."],
		"templar": ["Chronomancer", "Desacelera o tempo em uma área e restaura a energia dos aliados."],
		"berserker": ["Chaosborn", "Feitiços seguidos ficam mais fortes e baratos, ao custo de um pouco de vida."],
	},
	"templar": {
		"warrior": ["Crusader", "Avança com a maça, atordoa inimigos e dá escudo aos aliados."],
		"assassin": ["Inquisitor", "Condena um alvo: sofre dano crescente e explode em cura ao morrer."],
		"deadeye": ["Herald", "Planta um estandarte que aumenta o dano do grupo."],
		"mage": ["Starseer", "Chuva de estrelas que fere inimigos e cura aliados."],
		"berserker": ["Martyr", "Gasta um coração para fortalecer o grupo. Inimigos derrotados o devolvem."],
	},
	"berserker": {
		"warrior": ["Warbringer", "Salta sobre os inimigos com um impacto e ganha barreira por alvo atingido."],
		"assassin": ["Bladestorm", "Gira com os machados enquanto anda, mais rápido a cada morte."],
		"deadeye": ["Headhunter", "Lança machados que atravessam inimigos e voltam para a mão."],
		"mage": ["Thunderlord", "Os golpes soltam raios que saltam entre inimigos."],
		"templar": ["Zealot", "Envolto em chamas, queima ao redor e rouba vida de quem arde."],
	},
}


static func is_pair(main_id: String, sub_id: String) -> bool:
	return HYBRIDS.get(main_id, {}).has(sub_id)


## Nome da híbrida ou, sem subclasse, o da classe principal.
static func title(main_id: String, sub_id := "") -> String:
	return HYBRIDS[main_id][sub_id][0] if is_pair(main_id, sub_id) else MAIN[main_id].name


## Experiência para sair deste nível. O nível 10 chega perto do fim da Fase 1.
static func needed(level: int) -> int:
	return 10 + level * 5


## Progresso do herói lido de um save, sempre com valores válidos.
static func clean(main_id: String, saved: Variant) -> Dictionary:
	var data: Dictionary = saved if saved is Dictionary else {}
	var level: Variant = data.get("level", 1)
	var xp: Variant = data.get("xp", 0)
	var sub: String = str(data.get("subclass", ""))
	var result := {"level": clampi(level, 1, MAX_LEVEL) if level is int else 1,
		"xp": maxi(xp, 0) if xp is int else 0, "subclass": ""}
	if result.level >= SUBCLASS_LEVEL and is_pair(main_id, sub):
		result.subclass = sub
	return result
