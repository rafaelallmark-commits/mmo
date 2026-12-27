extends RefCounted
## NPCs dos mapas: os mesmos corpos modulares dos heróis (hero_body.gd, peças CC0) com roupa, cabelo e cores próprias.
## Quem tem nome tem uma receita fixa pelo id (ferreiro de braços de fora, sentinelas de elmo e capa, mestres com a
## armadura da classe em outras cores...); os outros saem do sorteio de moradores pela semente do id.
## build() devolve null se os modelos faltarem: o mundo monta então o personagem de reserva.

const HB := preload("res://scripts/hero_body.gd")

const STEEL := Color(0.95, 1.0, 1.08)
const BRASS := Color(1.15, 0.92, 0.55)
const PEASANT := ["p_body", "p_arms", "p_legs", "p_feet"]
const GUARD := ["r_body", "r_belts", "r_arms", "r_bracers", "r_legs", "r_boots", "r_knees", "r_pauldron", "r_pauldron_r", "k_helm", "k_cape"]
const LEATHER := ["r_body", "r_belts", "r_arms", "r_legs", "r_boots"]

## Por id: corpo, cabelo (cor), peças, cores [principal, segunda, couro, metal], arma na mão e a pose parada.
const BY_ID := {
	"teodoro": {"body": "homem", "hair": "parted", "beard": true, "hc": Color("#8a8088"), "parts": ["p_body", "p_arms", "r_bracers", "p_legs", "r_boots", "k_cape"],
		"c": [Color("#a8743a"), Color("#d9c79a"), Color("#6b4630"), BRASS], "cape": Color("#7d8f4a"), "idle": "idle_arms"},
	"ruy": {"body": "homem", "hair": "", "beard": true, "hc": Color("#5a3a28"), "parts": GUARD, "c": [Color("#3f7f86"), Color("#d8ccb0"), Color("#6e5240"), STEEL], "cape": Color("#2f6d78"), "weapon": "spear_2h"},
	"olga": {"body": "mulher", "hair": "", "hc": Color("#c0803a"), "parts": GUARD, "c": [Color("#3f7f86"), Color("#d8ccb0"), Color("#6e5240"), STEEL], "cape": Color("#2f6d78"), "weapon": "sword_1h"},
	"mara": {"body": "mulher", "hair": "buns", "hc": Color("#4a2e2a"), "parts": ["p_body", "p_arms", "p_legs", "p_feet", "k_robe"], "c": [Color("#c2566a"), Color("#ecdcc0"), Color("#7a4a3a"), BRASS], "robe": Color("#d98a86")},
	"joca": {"body": "homem", "dark": true, "hair": "buzz", "hc": Color("#2e2428"), "parts": ["p_body", "r_bracers", "p_legs", "r_boots"], "c": [Color("#d8963c"), Color("#7e93a0"), Color("#6b4a34"), STEEL], "idle": "idle_arms"},
	"pina": {"body": "mulher", "dark": true, "hair": "buns", "hc": Color("#3a2630"), "parts": ["p_body", "p_arms", "p_legs", "r_boots", "k_skirt"], "c": [Color("#e0a63c"), Color("#f0e2c4"), Color("#7a5236"), BRASS], "robe": Color("#5f9e8c")},
	"ilda": {"body": "mulher", "hair": "parted", "hc": Color("#a8492c"), "parts": LEATHER + ["r_bracers", "r_knees"], "c": [Color("#5b7fb0"), Color("#d6c8a8"), Color("#8a5a36"), BRASS], "idle": "idle_arms"},
	"smith_gusmao": {"body": "homem", "hair": "", "beard": true, "hc": Color("#6a3a24"), "parts": ["p_body", "r_bracers", "p_legs", "r_boots"], "c": [Color("#9c4f38"), Color("#6f6a66"), Color("#5e3f2c"), STEEL], "weapon": "hammer_1h"},
	"smith_tiela": {"body": "mulher", "dark": true, "hair": "buns", "hc": Color("#c25a2e"), "parts": ["p_body", "p_arms", "r_bracers", "p_legs", "r_boots"], "c": [Color("#4f8f86"), Color("#e2d0a6"), Color("#6b4630"), BRASS], "weapon": "hammer_1h"},
	"armorer_amaro": {"body": "homem", "hair": "parted", "beard": true, "hc": Color("#b8b0ac"), "parts": ["r_body", "r_belts", "r_arms", "r_bracers", "r_legs", "r_boots", "r_pauldron", "r_pauldron_r"], "c": [Color("#7a5a9a"), Color("#c9b98f"), Color("#7a5236"), STEEL], "idle": "idle_arms"},
	"armorer_ines": {"body": "mulher", "hair": "long", "hc": Color("#8a3a30"), "parts": ["r_body", "r_belts", "r_arms", "r_bracers", "r_legs", "r_boots", "r_knees", "r_pauldron"], "c": [Color("#b5503c"), Color("#dcc89c"), Color("#7a4a30"), BRASS], "idle": "idle_arms"},
	"potions_resina": {"body": "mulher", "hair": "buns", "hc": Color("#d8d2d6"), "parts": ["p_body", "p_arms", "p_legs", "p_feet", "k_robe", "k_cape"], "c": [Color("#5f8f4c"), Color("#efe0b8"), Color("#7a5a3a"), BRASS], "robe": Color("#7fa866"), "cape": Color("#4f7a48")},
	"potions_lume": {"body": "homem", "hair": "", "beard": true, "hc": Color("#d8d2d6"), "parts": ["p_body", "r_arms", "r_bracers", "p_feet", "k_robe", "k_hat"], "c": [Color("#3f6fa0"), Color("#ecd9a0"), Color("#6a4a3a"), BRASS], "robe": Color("#4a7fb0"), "hat": Color("#345f90")},
	"storage_ambar": {"body": "homem", "dark": true, "hair": "buzz", "beard": true, "hc": Color("#3a2a28"), "parts": ["p_body", "p_arms", "p_legs", "r_boots", "r_belts"], "c": [Color("#c98a34"), Color("#8a6a4a"), Color("#6b4630"), BRASS], "idle": "idle_arms"},
	"storage_nacre": {"body": "mulher", "hair": "long", "hc": Color("#3f5a78"), "parts": ["p_body", "p_arms", "p_legs", "p_feet", "k_skirt"], "c": [Color("#e4dccb"), Color("#6fa7ad"), Color("#7a5a48"), STEEL], "robe": Color("#6fa7ad")},
	"traveler_capital": {"body": "homem", "hair": "parted", "hc": Color("#c99a52"), "parts": ["r_body", "r_belts", "r_arms", "r_legs", "r_boots", "k_cape"], "c": [Color("#e0c89a"), Color("#6f7fae"), Color("#7a5236"), BRASS], "cape": Color("#5e5aa0")},
	"traveler_vau": {"body": "mulher", "dark": true, "hair": "", "hc": Color("#2e2428"), "parts": ["p_body", "p_arms", "p_legs", "r_boots", "r_hood", "k_cape"], "c": [Color("#4a86a8"), Color("#ead9b4"), Color("#6b4a34"), STEEL], "hood": Color("#3f7a78"), "cape": Color("#3f7a78")},
}

## Mestres: a armadura da classe (HB.class_recipe) com corpo, cabelo e cores de quem ensina, e uma capa própria.
const MASTERS := {
	"breaker": {"hair": "", "beard": true, "hair_color": Color("#c8c0bc"), "a": Color("#8a3a2c"), "extra": ["k_cape"], "cape": Color("#6e2e2a"), "family": "axe_1h"},
	"bastion": {"body": "mulher", "hair": "buns", "beard": false, "hair_color": Color("#7a3e28"), "a": Color("#a8662e"), "extra": ["k_cape"], "cape": Color("#8a5a2a"), "family": "hammer_1h"},
	"pikeman": {"body": "mulher", "dark": true, "hair": "buzz_f", "hair_color": Color("#2e2428"), "a": Color("#35598c"), "extra": ["k_cape"], "cape": Color("#c9a24a"), "family": "spear_2h"},
	"warden": {"body": "mulher", "hair": "long", "hair_color": Color("#c9824a"), "a": Color("#477a44"), "extra": ["k_cape"], "cape": Color("#a0683a"), "family": "bow"},
	"dawnshield": {"body": "mulher", "hair": "long", "hair_color": Color("#f0dca0"), "a": Color("#f0e4c4"), "extra": ["k_cape"], "cape": Color("#b8483c"), "family": "sword_1h"},
	"windwalker": {"body": "mulher", "dark": true, "hair": "buns", "hair_color": Color("#3a3040"), "a": Color("#2f8f86"), "extra": ["k_skirt", "k_cape"], "skirt": Color("#e0d6ba"), "cape": Color("#48b0a8"), "family": "javelin"},
	"veilsinger": {"body": "mulher", "hair": "buns", "hair_color": Color("#ece6f0"), "a": Color("#8a78c8"), "b": Color("#efe6d6"), "extra": ["k_cape"], "cape": Color("#6a58a8"), "family": "scepter"},
	"emberweaver": {"body": "homem", "hair": "", "beard": true, "hair_color": Color("#d8d2d0"), "a": Color("#7a2f3c"), "b": Color("#e8b060"), "extra": ["k_hat", "k_cape"], "hat": Color("#6a2a38"), "cape": Color("#c2562e"), "family": "staff_2h"},
}

## NPC do mapa pelo dicionário de data/maps.json; weapon = nó da arma do kit (mestres) ou null.
static func build(n: Dictionary, weapon: Node3D = null) -> Node3D:
	if not HB.available():
		if weapon != null:
			weapon.free()
		return null
	var body := NpcBody.new()
	var id := str(n.get("id", ""))
	var seed := absi(hash(id))
	var cls := str(n.get("classId", ""))
	var fam := ""
	if str(n.get("role", "")) == "master" and MASTERS.has(cls):
		body.recipe_fixed = HB.class_recipe(cls, {}, MASTERS[cls])
		fam = str(MASTERS[cls]["family"]) if weapon != null else ""
	elif BY_ID.has(id):
		var k: Dictionary = BY_ID[id]
		body.recipe_fixed = _recipe(k, seed)
		body.idle_clip = str(k.get("idle", ""))
		if weapon == null and k.has("weapon"):
			fam = str(k["weapon"])
			weapon = load("res://scripts/art.gd").weapon_node(fam)
	else:
		body.recipe_fixed = HB.villager_recipe("mulher" if seed % 2 == 0 else "homem", {}, seed)
		body.idle_clip = "idle_arms" if seed % 5 < 2 else ""
	if fam == "" and weapon != null:
		weapon.free()
		weapon = null
	body.setup("", {}, fam, ["shield"] if id == "olga" or cls == "dawnshield" else [], weapon)
	return body

static func _recipe(k: Dictionary, seed: int) -> Dictionary:
	var c: Array = k["c"]
	var with := func(key: String) -> Array: return [k.get(key, c[0]), c[1], c[2], c[3]]
	return {"body": k["body"], "hair": k["hair"], "beard": k.get("beard", false), "dark": k.get("dark", false), "hair_color": k["hc"],
		"skin": Color(1.05, 1.0, 0.96).lerp(Color(1.0, 0.92, 0.86), float(seed % 100) / 100.0), "parts": k["parts"],
		"ranger": c, "peasant": c, "plate": c, "helm": c, "bracers": c, "boots": [c[0], c[1], (c[2] as Color).darkened(0.12), c[3]],
		"robe": with.call("robe"), "cape": with.call("cape"), "hat": with.call("hat"), "hood": with.call("hood")}

## O corpo de um NPC: o personagem animado do jogo com receita própria e um gesto ao abrir a conversa (greet).
class NpcBody extends "res://scripts/vrm_character.gd":
	func _init() -> void:
		name = "NpcBody"

	## Ao abrir a conversa: fala gesticulando por um instante e volta à pose.
	func greet() -> void:
		if _act.is_empty() and not is_down():
			_start_action({"name": "conversa", "dur": 2.4, "hit": -1.0, "clip": ["talk", 0.0, 0.0, 2.4], "guard": false, "kind": ""})
