extends RefCounted
## Ícones das habilidades e selos dos NPCs: pinturas de artistas, uma por habilidade (assets/ui/habilidades/<id>.webp) e
## uma por papel de NPC (assets/ui/selos/<papel>.webp). Montadas por tools/interface/montar_icones.py; autores e
## licenças em assets/ui/LICENCA.txt.

const Icons := preload("res://scripts/icons.gd")
const DIR := "res://assets/ui/"

## Cor de cada classe (a mesma do fundo dos ícones das habilidades dela).
const CLASS_COLORS := {
	"breaker": Color("#b5563c"), "bastion": Color("#3f8f8a"), "pikeman": Color("#4a76b0"), "warden": Color("#5f9a48"),
	"dawnshield": Color("#d19a35"), "windwalker": Color("#4aa3b5"), "veilsinger": Color("#8465c4"), "emberweaver": Color("#d0672f"),
}

static func skill_color(s: Dictionary) -> Color:
	return CLASS_COLORS.get(str(s.get("classId", "")), Color("#9a7a4e"))

## Ícone da habilidade. Habilidade nova sem pintura: o livro do mestre.
static func skill_texture(skill_id: String, _s: Dictionary) -> Texture2D:
	var t := Icons._load(DIR + "habilidades/%s.webp" % skill_id)
	return t if t != null else Icons.seal("tome")

## Emblema de cada classe (retrato, cartões da seleção e da criação): a pintura mais marcante das habilidades dela.
const CLASS_EMBLEM := {"breaker": "deep_cut", "bastion": "living_bastille", "pikeman": "moat_wheel", "warden": "trail_mark",
	"dawnshield": "oath", "windwalker": "tailwind", "veilsinger": "vigil_chant", "emberweaver": "glass_spark"}

static func class_texture(class_id: String) -> Texture2D:
	return Icons._load(DIR + "habilidades/%s.webp" % CLASS_EMBLEM[class_id]) if CLASS_EMBLEM.has(class_id) else null

## Selo do papel do NPC (vê-se de longe sobre a cabeça).
static func role_texture(role: String) -> Texture2D:
	var t := Icons.seal(role)
	return t if t != null else Icons.seal("letter")
