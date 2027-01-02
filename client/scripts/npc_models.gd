extends RefCounted
## NPCs dos mapas: corpos e cabeças de moradores (hero_body.gd, modelos VRoid CC0 e livres) com roupa, cabelo e cores próprias.
## Quem tem nome tem uma receita fixa pelo id (ferreiro de barba, sentinelas de casaca e capa, mestres com a
## roupa da classe e outra cabeça...); os outros saem do sorteio de moradores pela semente do id.
## build() devolve null se os modelos faltarem: o mundo monta então o personagem de reserva.

const HB := preload("res://scripts/hero_body.gd")

## Por id: corpo e cabeça (hero_body.gd), cabelo, tinta dos dois panos (alfa = força), pele, arma na mão e pose parada.
const BY_ID := {
	"teodoro": {"corpo": "fidalgo", "cabeca": "cab_velho", "hc": Color("#a8a2a4"), "a": Color("#7d8f4a", 0.85), "b": Color("#a8743a", 0.6), "idle": "idle_arms"},
	"ruy": {"corpo": "guarda", "cabeca": "cab_barbado", "hc": Color("#5a3a28"), "partes": ["capa"], "weapon": "spear_2h"},
	"olga": {"corpo": "guarda", "cabeca": "cab_rosa", "hc": Color("#c0803a"), "partes": ["capa"], "weapon": "sword_1h"},
	"mara": {"corpo": "aldea", "cabeca": "cab_iris", "hc": Color("#5a342c"), "a": Color("#c2566a", 0.8), "b": Color("#d98a86", 0.75)},
	"joca": {"corpo": "campones", "cabeca": "cab_nuno", "hc": Color("#3a2a28"), "a": Color("#d8963c", 0.75), "b": Color("#5f7480", 0.7), "pele": 0.75, "idle": "idle_arms"},
	"pina": {"corpo": "aldea", "cabeca": "cab_nina", "hc": Color("#4a2e34"), "a": Color("#e0a63c", 0.8), "b": Color("#5f9e8c", 0.8), "pele": 0.7},
	"ilda": {"corpo": "viajante", "cabeca": "cab_clara", "hc": Color("#a8492c"), "a": Color("#5b7fb0", 0.85), "b": Color("#d6c8a8", 0.5), "idle": "idle_arms"},
	"smith_gusmao": {"corpo": "campones", "cabeca": "cab_barbado", "hc": Color("#7a4028"), "a": Color("#9c4f38", 0.8), "b": Color("#5e4a40", 0.7), "weapon": "hammer_1h_t9"},
	"smith_tiela": {"corpo": "viajante", "cabeca": "cab_nina", "hc": Color("#c25a2e"), "a": Color("#4f8f86", 0.85), "b": Color("#8a5a36", 0.6), "pele": 0.6, "weapon": "hammer_1h_t9"},
	"armorer_amaro": {"corpo": "casaca", "cabeca": "cab_velho", "hc": Color("#c8c0bc"), "a": Color("#7a5a9a", 0.85), "b": Color("#6e6458", 0.6), "idle": "idle_arms"},
	"armorer_ines": {"corpo": "casaca", "cabeca": "cab_rosa", "hc": Color("#8a3a30"), "a": Color("#b5503c", 0.85), "b": Color("#5a4a44", 0.6), "idle": "idle_arms"},
	"potions_resina": {"corpo": "dama", "cabeca": "cab_iris", "hc": Color("#dcd4dc"), "a": Color("#7fa866", 0.85), "b": Color("#efe0b8", 0.5)},
	"potions_lume": {"corpo": "casaca", "cabeca": "cab_nuno", "hc": Color("#d8d2d6"), "a": Color("#4a7fb0", 0.85), "b": Color("#ecd9a0", 0.5)},
	"storage_ambar": {"corpo": "campones", "cabeca": "cab_leo", "hc": Color("#4a3430"), "a": Color("#c98a34", 0.8), "b": Color("#7a5a44", 0.7), "pele": 0.7, "idle": "idle_arms"},
	"storage_nacre": {"corpo": "dama", "cabeca": "cab_lia", "hc": Color("#5a4a5c"), "a": Color("#6fa7ad", 0.85), "b": Color("#e4dccb", 0.5)},
	"traveler_capital": {"corpo": "fidalgo", "cabeca": "cab_tomas", "hc": Color("#c99a52"), "a": Color("#5e5aa0", 0.85), "b": Color("#e0c89a", 0.6)},
	"traveler_vau": {"corpo": "viajante", "cabeca": "cab_iris", "hc": Color("#3a3038"), "a": Color("#3f7a88", 0.85), "b": Color("#ead9b4", 0.5), "pele": 0.7},
}

## Mestres: o corpo da classe (HB.class_recipe) com outra cabeça, cabelo grisalho ou vivo, a capa e a arma do ofício.
const MASTERS := {
	"breaker": {"cabeca": "cab_velho", "cabelo": Color("#d0c8c4", 0.9), "capa": Color("#8a3a2c", 0.6), "family": "axe_1h"},
	"bastion": {"cabeca": "cab_rosa", "cabelo": Color("#7a3e28", 0.9), "capa": Color("#c08a3a", 0.8), "family": "hammer_1h"},
	"pikeman": {"cabeca": "cab_tomas", "cabelo": Color("#b8b0b0", 0.9), "capa": Color("#c9a24a", 0.8), "family": "spear_2h"},
	"warden": {"cabeca": "cab_leo", "cabelo": Color("#c9824a", 0.9), "capa": Color("#a0683a", 0.7), "family": "bow"},
	"dawnshield": {"cabeca": "cab_clara", "cabelo": Color("#f0dca0", 0.9), "capa": Color("#b8483c", 0.8), "family": "sword_1h"},
	"windwalker": {"cabeca": "cab_iris", "cabelo": Color("#5a4238", 0.9), "capa": Color("#48b0a8", 0.7), "pele": 0.7, "family": "javelin"},
	"veilsinger": {"cabeca": "cab_lia", "cabelo": Color("#f0eaf4", 0.9), "capa": Color("#8a78c8", 0.6), "family": "scepter"},
	"emberweaver": {"cabeca": "cab_nina", "cabelo": Color("#d8925a", 0.9), "capa": Color("#c2562e", 0.7), "family": "staff_2h"},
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
		body.recipe_fixed = _mestre(cls)
		fam = str(MASTERS[cls]["family"]) if weapon != null else ""
	elif BY_ID.has(id):
		var k: Dictionary = BY_ID[id]
		body.recipe_fixed = _recipe(k, seed)
		body.idle_clip = str(k.get("idle", ""))
		if weapon == null and k.has("weapon"):
			fam = HB.Skins.family_of(str(k["weapon"]))
			weapon = load("res://scripts/art.gd").weapon_node(str(k["weapon"]))
	else:
		body.recipe_fixed = HB.villager_recipe("mulher" if seed % 2 == 0 else "homem", {}, seed)
		body.idle_clip = "idle_arms" if seed % 5 < 2 else ""
	if fam == "" and weapon != null:
		weapon.free()
		weapon = null
	body.setup("", {}, fam, ["shield"] if id == "olga" or cls == "dawnshield" else [], weapon)
	return body

static func _recipe(k: Dictionary, seed: int) -> Dictionary:
	var pele := HB.pele(float(k.get("pele", float(seed % 100) / 250.0)))
	return {"modelo": k["corpo"], "cabeca": k["cabeca"], "partes": k.get("partes", []),
		"tinta": {"a": k.get("a", Color(0, 0, 0, 0)).darkened(0.2), "b": k.get("b", Color(0, 0, 0, 0)).darkened(0.2), "c": HB.pele_corpo(pele)}, "cabelo": Color(k["hc"], 0.9), "pele": pele}

static func _mestre(cls: String) -> Dictionary:
	var k: Dictionary = MASTERS[cls]
	return HB.class_recipe(cls, {}, {"cabeca": k["cabeca"], "cabelo": k["cabelo"], "partes": ["capa"], "tinta_capa": k["capa"], "pele": HB.pele(float(k.get("pele", 0.1)))})

## O corpo de um NPC: o personagem animado do jogo com receita própria e um gesto ao abrir a conversa (greet).
class NpcBody extends "res://scripts/vrm_character.gd":
	func _init() -> void:
		name = "NpcBody"

	## Ao abrir a conversa: fala gesticulando por um instante e volta à pose.
	func greet() -> void:
		if _act.is_empty() and not is_down():
			_start_action({"name": "conversa", "dur": 2.4, "hit": -1.0, "clip": ["talk", 0.0, 0.0, 2.4], "guard": false, "kind": ""})
