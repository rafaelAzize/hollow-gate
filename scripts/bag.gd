extends RefCounted
## O que o herói carrega entre salas: moedas, materiais e melhorias compradas.

## Preço por nível já comprado. "max" 0 marca itens de consumo.
const ITEMS := {
	"potion": {"name": "Poção de vida", "text": "Recupera dois corações.", "prices": [15], "max": 0},
	"bomb": {"name": "Bomba", "text": "Explode e fere todos em volta.", "prices": [20], "max": 0},
	"blade": {"name": "Pedra de amolar", "text": "Seus golpes causam 8% mais dano por nível.",
		"prices": [60, 120, 200, 300, 420], "max": 5},
	"armor": {"name": "Armadura", "text": "Um coração a mais por nível.", "prices": [120, 260, 450], "max": 3},
	"charm": {"name": "Amuleto", "text": "Mais 12 de energia por nível.", "prices": [80, 160, 280], "max": 3},
	"boots": {"name": "Botas", "text": "Você anda 5% mais rápido por nível.", "prices": [70, 140, 240], "max": 3},
}
const MATERIALS := {"copper": 7, "lavender": 5}
const STACK := 9
const COIN_LIMIT := 99999

var coins := 0
var materials := {"copper": 0, "lavender": 0}
var gear := {"blade": 0, "armor": 0, "charm": 0, "boots": 0}
var potions := 1
var bombs := 2


## Aceita qualquer coisa vinda do disco e ignora o que for inválido.
func restore(saved: Variant) -> void:
	if not saved is Dictionary:
		return
	coins = whole(saved.get("coins"), 0, COIN_LIMIT)
	potions = whole(saved.get("potions"), potions, STACK)
	bombs = whole(saved.get("bombs"), bombs, STACK)
	for part: Array in [["materials", materials], ["gear", gear]]:
		var source: Variant = saved.get(part[0])
		if source is Dictionary:
			for id: String in part[1]:
				part[1][id] = whole(source.get(id), 0, ITEMS[id].max if ITEMS.has(id) else 999)


static func whole(value: Variant, otherwise: int, limit: int) -> int:
	return clampi(value, 0, limit) if value is int else otherwise


func snapshot() -> Dictionary:
	return {"coins": coins, "potions": potions, "bombs": bombs,
		"materials": materials.duplicate(), "gear": gear.duplicate()}


func tier(id: String) -> int:
	return gear[id]


## Preço do próximo nível, ou -1 se não houver mais o que comprar.
func price(id: String) -> int:
	if ITEMS[id].max == 0:
		return -1 if amount(id) >= STACK else ITEMS[id].prices[0]
	return -1 if gear[id] >= ITEMS[id].max else ITEMS[id].prices[gear[id]]


func amount(id: String) -> int:
	return potions if id == "potion" else bombs


func earn(value: int) -> void:
	coins = mini(COIN_LIMIT, coins + value)


func gather(id: String, value: int) -> void:
	materials[id] = mini(999, materials[id] + value)


func buy(id: String) -> bool:
	var cost := price(id)
	if cost < 0 or coins < cost:
		return false
	coins -= cost
	match id:
		"potion": potions += 1
		"bomb": bombs += 1
		_: gear[id] += 1
	return true


func worth() -> int:
	var total := 0
	for id: String in materials:
		total += materials[id] * MATERIALS[id]
	return total


func sell_materials() -> int:
	var total := worth()
	earn(total)
	for id: String in materials:
		materials[id] = 0
	return total
