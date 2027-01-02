extends SceneTree
## Monta client/assets/characters/weapons/armas.res (MeshLibrary) a partir dos pacotes CC0 já importados num projeto
## de conversão: w/ = "Medieval Weapons Pack" e r/ = armas do "RPG Characters" (Quaternius); k/ = "Adventurers"
## (KayKit). Uso: godot --headless --path <projeto de conversão> -s montar_armas.gd -- <saída.res>
## Cada item é uma ArrayMesh com uma superfície por região (o nome da superfície), pintada no jogo pelas cores da
## faixa do item (skins.gd). Eixo +Y para a ponta, gume/frente em +X (arco: tiro em +Z), origem na mão.

const REG := {"Steel": "metal", "LightSteel": "edge", "DarkSteel": "metal_dark", "LightWood": "wood", "DarkWood": "leather", "DarkBrown": "leather",
	"Gold": "trim", "LightGold": "trim2", "Black": "wrap", "White": "string", "LightRed": "edge", "Red": "metal", "LightBlue": "cloth", "Green": "gem"}

## nome -> [arquivo, malha ("" = todas), comprimento (m), ponto da mão (0 = embaixo, 1 = ponta), troca de regiões, giro em Y (graus)]
const ITEMS := {
	"sword_a": ["w/Sword.fbx", "", 0.98, -1.0, {}, 0.0], "sword_b": ["w/Sword_2.fbx", "", 0.98, -1.0, {}, 0.0],
	"sword_c": ["r/Warrior_Sword.fbx", "", 0.98, 0.12, {}, 0.0], "sword_gold": ["w/Sword_Golden.fbx", "", 1.02, -1.0, {"trim": "metal", "trim2": "trim"}, 0.0],
	"great_a": ["w/Sword_Big.fbx", "", 1.34, -1.0, {}, 0.0], "great_b": ["w/Claymore.fbx", "", 1.36, -1.0, {}, 0.0],
	"great_c": ["k/Knight.glb", "2H_Sword", 1.32, 0.15, {}, 0.0],
	"axe_a": ["w/Axe_Small.fbx", "", 0.78, 0.2, {}, 0.0], "axe_b": ["w/Axe.fbx", "", 0.92, 0.2, {}, 0.0], "axe_c": ["k/Barbarian.glb", "1H_Axe", 0.82, 0.2, {"gem": "trim"}, 180.0],
	"gaxe_a": ["w/Axe_Double.fbx", "", 1.28, 0.3, {}, 0.0], "gaxe_b": ["k/Barbarian.glb", "2H_Axe", 1.24, 0.26, {"gem": "trim"}, 0.0],
	"hammer_a": ["w/Hammer_Small.fbx", "", 0.82, 0.18, {}, 0.0], "hammer_b": ["w/Hammer_Double.fbx", "", 0.86, 0.18, {}, 0.0],
	"spear": ["w/Spear.fbx", "", 1.95, 0.42, {}, 0.0], "scythe": ["w/Scythe.fbx", "", 1.6, 0.42, {}, 0.0],
	"dagger": ["w/Dagger.fbx", "", 0.42, -1.0, {}, 0.0], "dagger_b": ["w/Dagger_2.fbx", "", 0.42, -1.0, {}, 0.0],
	"bow_a": ["w/Bow_Wooden.fbx", "", 1.16, -2.0, {}, 90.0], "bow_b": ["w/Bow_Wooden2.fbx", "", 1.16, -2.0, {}, 90.0],
	"bow_c": ["w/Bow_Golden.fbx", "", 1.2, -2.0, {}, 90.0], "bow_d": ["w/Bow_Evil.fbx", "", 1.22, -2.0, {"metal": "metal"}, 90.0],
	"arrow": ["w/Arrow.fbx", "", 0.74, -3.0, {}, 0.0],
	"wand": ["k/Mage.glb", "1H_Wand", 0.5, 0.2, {"gem": "trim"}, 0.0], "staff_a": ["k/Mage.glb", "2H_Staff", 1.6, 0.5, {}, 0.0],
	"staff_b": ["r/Wizard_Staff.fbx", "", 1.65, 0.5, {}, 0.0], "staff_c": ["r/Cleric_Staff.fbx", "", 1.7, 0.5, {"cabeca": "0.8"}, 0.0],
	"scepter": ["r/Cleric_Staff.fbx", "", 0.8, 0.2, {"curto": "0.62", "cabeca": "0.8"}, 0.0],
	"shield_a": ["w/Shield_Heater.fbx", "", 0.62, 0.5, {}, 0.0], "shield_b": ["w/Shield_Heater_2.fbx", "", 0.62, 0.5, {}, 0.0],
	"shield_gold": ["w/Shield_Celtic_Golden.fbx", "", 0.78, 0.5, {}, 0.0], "shield_c": ["k/Knight.glb", "Spike_Shield", 0.62, 0.5, {}, 0.0],
	"round_a": ["w/Shield_Round.fbx", "", 0.46, 0.5, {}, 0.0], "round_b": ["w/Shield_Round_2.fbx", "", 0.46, 0.5, {"string": "cloth"}, 0.0],
	"round_c": ["k/Knight.glb", "Round_Shield", 0.46, 0.5, {}, 0.0],
	"quiver": ["k/quiver.gltf", "", 0.62, 0.5, {"gem": "cloth"}, 0.0], "book": ["k/Mage.glb", "Spellbook", 0.3, 0.5, {"gem": "cloth"}, 0.0],
	"flask": ["f/Potion_2.gltf", "", 0.2, 0.35, {"rolha": "0.84"}, 0.0],
}
const TEX := {"r/Cleric_Staff.fbx": "r/Cleric_Staff_Texture.png", "r/Wizard_Staff.fbx": "r/Wizard_Staff_Texture.png", "r/Warrior_Sword.fbx": "r/Warrior_Sword_Texture.png"}

func _initialize() -> void:
	var out := OS.get_cmdline_user_args()[0]
	var lib := MeshLibrary.new()
	var id := 0
	for nm in ITEMS:
		var it: Array = ITEMS[nm]
		if not ResourceLoader.exists("res://" + it[0]):
			print("falta ", it[0])
			continue
		var tris := {}
		_collect(load("res://" + it[0]).instantiate(), it, tris)
		var mesh := _finish(nm, it, tris)
		lib.create_item(id)
		lib.set_item_name(id, nm)
		lib.set_item_mesh(id, mesh)
		id += 1
		var names := []
		for i in mesh.get_surface_count():
			names.append(mesh.surface_get_name(i))
		print("%s caixa %s %s %s" % [nm, mesh.get_aabb().position.snappedf(0.01), mesh.get_aabb().end.snappedf(0.01), names])
	print("gravado: ", error_string(ResourceSaver.save(lib, out, ResourceSaver.FLAG_COMPRESS)), " ", id)
	quit()

## Triângulos por região: região -> [posições, normais] (três por triângulo).
func _collect(root: Node, it: Array, tris: Dictionary) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or (it[1] != "" and String(mi.name) != it[1]):
			continue
		var xf := Transform3D.IDENTITY
		if it[1] == "":
			var p: Node = mi
			while p != null:
				if p is Node3D:
					xf = (p as Node3D).transform * xf
				p = p.get_parent()
		var nb := xf.basis.inverse().transposed()
		for s in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(s)
			var mat := mi.mesh.surface_get_material(s)
			var img: Image = null
			var fixed: String = REG.get(mat.resource_name if mat else "", "")
			if fixed == "":
				if TEX.has(it[0]):
					img = load("res://" + TEX[it[0]]).get_image()
				elif mat is BaseMaterial3D and (mat as BaseMaterial3D).albedo_texture:
					img = (mat as BaseMaterial3D).albedo_texture.get_image()
				if img and img.is_compressed():
					img.decompress()
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var uv = arr[Mesh.ARRAY_TEX_UV]
			var cs = arr[Mesh.ARRAY_COLOR]
			var ix = arr[Mesh.ARRAY_INDEX]
			var cnt: int = ix.size() if ix != null else vs.size()
			for t in range(0, cnt - 2, 3):
				var tri := [t, t + 1, t + 2] if ix == null else [ix[t], ix[t + 1], ix[t + 2]]
				var reg := fixed
				if reg == "":
					var c := Color(0, 0, 0)
					for v in tri:
						if img:
							var u: Vector2 = uv[v]
							c += img.get_pixel(clampi(int(fposmod(u.x, 1.0) * img.get_width()), 0, img.get_width() - 1), clampi(int(fposmod(u.y, 1.0) * img.get_height()), 0, img.get_height() - 1))
						elif cs != null:
							c += cs[v]
					reg = _region(Color(c.r / 3.0, c.g / 3.0, c.b / 3.0), it[0])
				reg = str(it[4].get(reg, reg))
				if not tris.has(reg):
					tris[reg] = [PackedVector3Array(), PackedVector3Array()]
				for v in tri:
					tris[reg][0].append(xf * vs[v])
					tris[reg][1].append((nb * ns[v]).normalized())

## Região pela cor pintada: cinza e azul-acinzentado = metal; amarelo claro = guarnição; quente = madeira ou couro; frio vivo = pedra.
func _region(c: Color, file: String) -> String:
	if c.s < 0.24 or (file.begins_with("r/Wizard") and c.h > 0.5 and c.h < 0.68 and c.v < 0.45):
		return "edge" if c.v > 0.72 else ("metal" if c.v > 0.35 else "metal_dark")
	if c.h < 0.17 or c.h > 0.94:
		if c.h > 0.09 and c.v > 0.62:
			return "trim"
		return "leather" if c.v < 0.45 else "wood"
	return "gem" if c.s > 0.45 or c.v > 0.5 else "cloth"

func _finish(nm: String, it: Array, tris: Dictionary) -> ArrayMesh:
	var spin := Basis(Vector3.UP, deg_to_rad(float(it[5])))
	if nm == "arrow":
		spin = Basis(Vector3.RIGHT, PI * 0.5) * spin   # a flecha do pacote fica deitada em Z
	var box := AABB()
	var first := true
	for r in tris:
		var pv: PackedVector3Array = tris[r][0]
		for i in pv.size():
			pv[i] = spin * pv[i]
			box = AABB(pv[i], Vector3.ZERO) if first else box.expand(pv[i])
			first = false
		tris[r][0] = pv
	# a cabeça de sol do cajado do clérigo é guarnição, com a pedra no meio; o frasco é líquido com rolha
	if it[4].has("cabeca") or it[4].has("rolha"):
		var cut2 := box.position.y + box.size.y * float(it[4].get("cabeca", it[4].get("rolha")))
		var nt := {}
		var mid := Vector3(box.get_center().x, box.end.y - box.size.x * 0.5, box.get_center().z)
		for r in tris:
			for i in range(0, tris[r][0].size(), 3):
				var ce: Vector3 = (tris[r][0][i] + tris[r][0][i + 1] + tris[r][0][i + 2]) / 3.0
				var to: String = r
				if it[4].has("rolha"):
					to = "wood" if ce.y > cut2 else "gem"
				elif ce.y > cut2:
					to = "gem" if Vector2(ce.x - mid.x, ce.y - mid.y).length() < box.size.x * 0.17 else "trim"
				if not nt.has(to):
					nt[to] = [PackedVector3Array(), PackedVector3Array()]
				for j in 3:
					nt[to][0].append(tris[r][0][i + j])
					nt[to][1].append(tris[r][1][i + j])
		tris = nt
	# cetro: o cajado do clérigo com o cabo encurtado (só o trecho de baixo encolhe)
	if it[4].has("curto"):
		var cut: float = box.position.y + box.size.y * float(it[4]["curto"])
		for r in tris:
			var pv: PackedVector3Array = tris[r][0]
			for i in pv.size():
				if pv[i].y < cut:
					pv[i].y = cut - (cut - pv[i].y) * 0.36
			tris[r][0] = pv
		var bottom := cut - (cut - box.position.y) * 0.36
		box = AABB(Vector3(box.position.x, bottom, box.position.z), Vector3(box.size.x, box.end.y - bottom, box.size.z))
	var k: float = float(it[2]) / box.size.y
	var o := box.get_center()
	var g := float(it[3])
	if g >= 0.0:
		o.y = box.position.y + box.size.y * g
	elif g == -1.0:
		o = Vector3(o.x, 0.0, o.z)          # espadas do pacote: a origem já está no punho
	elif g == -2.0:
		o = Vector3(o.x, o.y, _bow_grip(tris, o.y, box))
	elif g == -3.0:
		o.y = box.position.y
	var mesh := ArrayMesh.new()
	for r in tris:
		if (tris[r][0] as PackedVector3Array).is_empty() or (nm.begins_with("bow") and r == "string"):
			continue   # a corda é do jogo (é puxada pela mão)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in tris[r][0].size():
			st.set_normal(spin * tris[r][1][i])
			st.add_vertex((tris[r][0][i] - o) * k)
		st.index()
		mesh = st.commit(mesh)
		mesh.surface_set_name(mesh.get_surface_count() - 1, r)
		mesh.surface_set_material(mesh.get_surface_count() - 1, null)
	return mesh

## O punho do arco: o meio da madeira na altura do centro.
func _bow_grip(tris: Dictionary, y: float, box: AABB) -> float:
	var s := 0.0
	var n := 0
	for r in tris:
		if r == "string":
			continue
		for p in tris[r][0]:
			if absf(p.y - y) < box.size.y * 0.06:
				s += p.z
				n += 1
	return s / maxi(n, 1)
