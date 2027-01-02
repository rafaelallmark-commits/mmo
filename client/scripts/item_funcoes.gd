extends RefCounted
## Funções dos itens (D193): linhas da dica do item, comparação com o equipado e totais na ficha (C).
## Os números chegam prontos do servidor (data/items.json e charView.stats); aqui só se escreve em pt-BR.

const VERDE := "#8fd16f"

# [campo, rótulo, sufixo]
const CAMPOS := [
	["attackPower", "Poder de ataque", ""],
	["critPct", "Chance de crítico", "%"],
	["absorbPct", "Absorção de dano", "%"],
	["moveSpeedPct", "Velocidade de movimento", "%"],
	["attackSpeedPct", "Velocidade de ataque", "%"],
]

static func linhas(d: Dictionary) -> String:
	var t := ""
	for c in CAMPOS:
		var v := int(d.get(c[0], 0))
		if v == 0:
			continue
		if c[0] == "absorbPct":
			t += "[color=%s]%s: %d%%[/color]\n" % [VERDE, c[1], v]
		else:
			t += "[color=%s]%s: +%d%s[/color]\n" % [VERDE, c[1], v, c[2]]
	return t

static func deltas(d: Dictionary, e: Dictionary) -> String:
	var t := ""
	for c in CAMPOS + [["accuracy", "Precisão", ""], ["evasion", "Evasão", ""], ["mres", "Resistência mágica", ""]]:
		var a := float(d.get(c[0], 0))
		var b := float(e.get(c[0], 0))
		if a == 0.0 and b == 0.0:
			continue
		var diff := a - b
		var col := "#6fd06a" if diff > 0 else ("#ff5a4f" if diff < 0 else "#cfc8b8")
		t += "[color=%s]%s: %+d%s[/color]\n" % [col, c[1], int(diff), c[2]]
	return t

static func ficha(s: Dictionary) -> String:
	return "\nPoder de ataque +%d · Absorção de dano %d%% (teto 40%%)\nVelocidade de movimento %+d%% · Velocidade de ataque %+d%% (teto dos itens 25%%)" % [
		int(s.get("attackPower", 0)), int(s.get("absorbPct", 0)), int(s.get("moveSpeedPct", 0)), int(s.get("attackSpeedPct", 0))]
