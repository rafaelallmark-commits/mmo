extends RefCounted
## Créditos e licenças (D151): créditos do jogo e dos modelos, a licença do Godot Engine e os componentes
## de terceiros que vêm com ele, lidos do próprio motor (Engine.get_license_text, get_copyright_info e
## get_license_info). A tela "Créditos e licenças" do título mostra estes textos, e a release grava o mesmo
## conteúdo em LICENCAS-TERCEIROS.txt, que vai dentro de cada pacote (--licenses=arquivo).
## Os textos do jogo são parágrafos de uma linha só: na tela o RichTextLabel quebra as linhas sozinho, e no
## arquivo _wrap os quebra em 100 colunas. Os textos das licenças vão como o motor os entrega.

const FILE_NAME := "LICENCAS-TERCEIROS.txt"
const FILE_WIDTH := 100

## Créditos do jogo (resumo de docs/CREDITOS.md).
static func game_text(version: String) -> String:
	var v: Dictionary = Engine.get_version_info()
	return "\n".join(PackedStringArray([
		"CINZAS DO MERIDIANO · versão %s" % version,
		"",
		"Um MMORPG original: o mundo, a história e os personagens dela, as missões, o código e o ícone foram criados para o jogo. Os modelos 3D, as imagens da interface, as músicas e os sons são de autores diversos, com licenças livres (abaixo).",
		"",
		"PERSONAGENS, NPCs E ANIMAÇÕES",
		"Os corpos, os cabelos e as roupas dos personagens e dos NPCs vêm dos pacotes Universal Base Characters e Modular Character Outfits - Fantasy de Quaternius (quaternius.com); o elmo, o chapéu, a capa e as saias, do KayKit: Adventurers de Kay Lousberg (www.kaylousberg.com). As armas são de Quaternius (Medieval Weapons Pack, RPG Characters e Fantasy Props MegaKit) e do KayKit: Adventurers. As animações são da Universal Animation Library 1 e 2 e do RPG Characters (Quaternius) e dos KayKit: Adventurers e Skeletons (Kay Lousberg), transferidas para o esqueleto do jogo. Tudo com licença CC0 (domínio público), recolorido pelo jogo.",
		"",
		"MODELOS DO CENÁRIO",
		"Árvores, arbustos, flores, relva, pedras, casas, bancas, barris, caixas e lampiões vêm dos kits Stylized Nature MegaKit, Medieval Village MegaKit e Fantasy Props MegaKit de Quaternius (quaternius.com), licença CC0 (domínio público). Muralhas, troncos, barraca, fonte e colunas são peças dos kits de Kenney (kenney.nl), CC0. Os cristais são do Lowpoly Crystals Pack de iPoly3D (OpenGameArt), CC0. Tudo recolorido pelo jogo.",
		"",
		"MODELOS DOS MONSTROS",
		"Os monstros usam modelos animados de Quaternius (quaternius.com), de Kay Lousberg — KayKit (kaylousberg.com) — e, do OpenGameArt.org, de tehbucket, br-n518, CDmir, Cethiel, Drummyfish e Lamoot, licença CC0 (domínio público), recoloridos pelo jogo.",
		"  • Besouro-Brasa, Perseguidor de Prova e Morcego de Eco: 3D Characters, de GDQuest (github.com/gdquest-demos/godot-4-3D-Characters), alterados — licença CC-BY 4.0 (https://creativecommons.org/licenses/by/4.0/).",
		"  • Rato de Sulco e Draga Viva: Animated Rat e Animated Crab, de CoinCoin (opengameart.org/content/animated-rat-0, opengameart.org/content/animated-crab), alterados — licença CC-BY 4.0.",
		"  • Soldador Cego: Robo Welder, de Bartheinz (opengameart.org/content/robo-welder), alterado — licença CC-BY 3.0 (https://creativecommons.org/licenses/by/3.0/).",
		"  • Sanguessuga Fervente: Space Worm, de Benji Smith (opengameart.org/content/space-worm), alterado — licença CC-BY 3.0.",
		"",
		"EFEITOS DAS HABILIDADES",
		"As texturas pintadas dos efeitos são do Particle Pack de Kenney (kenney.nl), e os círculos de runas, do 4 summoning circles de Luke.RUSTLTD (opengameart.org/content/4-summoning-circles), licença CC0 (domínio público), tingidos pelo jogo.",
		"",
		"TEXTURAS DO TERRENO",
		"Relva: \"Hand painted materials\", de Oiva Kahri (https://opengameart.org/content/hand-painted-materials), licença Creative Commons Attribution 3.0 (https://creativecommons.org/licenses/by/3.0/), reduzida e recolorida pelo jogo. As outras texturas pintadas do chão e da água são CC0 (domínio público), do OpenGameArt.org: Starry Skydancer, MELLE, Drummyfish e PamNawi.",
		"",
		"INTERFACE",
		"Painéis, molduras, ícones e fontes, recortados, recoloridos e montados pelo jogo:",
		"  • Painterly Spell Icons, partes 1 a 4 — J. W. Bjerk (eleazzaar) — CC BY 3.0 — https://opengameart.org/content/painterly-spell-icons-part-1",
		"  • Fantasy Icon Pack e Golden Items (Rip/Upgrade) — Ravenmore (dycha.net, ravenmore.itch.io) — CC BY 3.0 — https://opengameart.org/content/fantasy-icon-pack-by-ravenmore-0",
		"  • Some modified assets from Fantasy Icon Pack — mold, sobre os de Ravenmore — CC BY 3.0 — https://opengameart.org/content/some-modified-assets-from-fantasy-icon-pack-by-ravenmore",
		"  • Handpainted RPG Icons — LudicArts — CC BY 4.0 — https://opengameart.org/content/handpainted-rpg-icons",
		"  • Weapon Icons 32x32px Painterly — Scrittl — CC BY 3.0 — https://opengameart.org/content/weapon-icons-32x32px-painterly",
		"  • Drawn RPG Inventory Icons (Ardentryst) — Elle Trudgett (c) 2008, github.com/elle-trudgett — CC BY 3.0 — https://opengameart.org/content/drawn-rpg-inventory-icons-ardentryst",
		"  • Basic RPG Item Icons (remix) — AntumDeluge, sobre os de yinakoSGA — CC BY 3.0 — https://opengameart.org/content/basic-rpg-item-icons-remix",
		"  • Random RPG Icons, parte 1 — HorrorPen — CC BY 3.0 — https://opengameart.org/content/random-rpg-icons-part-1",
		"  • Game Icons Knight Armor; Fantasy Mage Outfit; Fantasy Things; Staves 2D Weapon — CraftPix.net 2D Game Assets — OGA-BY 3.0 — https://opengameart.org/content/game-icons-knight-armor",
		"  • Armor Icons by Equipment Slot — Clint Bellanger, Blarumyrran, crowline, Justin Nichol — CC0 — https://opengameart.org/content/armor-icons-by-equipment-slot-with-transparency",
		"  • CC0 Headgear Icons — AntumDeluge — CC0 — https://opengameart.org/content/cc0-headgear-icons",
		"  • Fantasy Parchment Set; Fantasy GUI — MELLE — CC0 — https://opengameart.org/content/fantasy-gui-0",
		"  • Fantasy UI Box — StumpyStrust — CC0 — https://opengameart.org/content/fantasy-ui-box",
		"  • Health Orb — itsmars — CC0 — https://opengameart.org/content/health-orb-11",
		"  • Free Fantasy Game UI, versão 2 — SunGraphica — CC BY 4.0 — https://sungraphica.itch.io/",
		"  • Lora — The Lora Project Authors — SIL OFL 1.1 — https://github.com/cyrealtype/Lora-Cyrillic",
		"  • Almendra — Ana Sanfelippo — SIL OFL 1.1 — https://fonts.google.com/specimen/Almendra",
		"",
		"MÚSICA E SONS",
		"Músicas, ambientes e efeitos, cortados, misturados e igualados em volume pelo jogo:",
		"  • Fantasy Orchestral Theme — Joth — CC0 — https://opengameart.org/content/fantasy-orchestral-theme",
		"  • Town Theme RPG; Battle Theme A; Crystal Cave (song18) — cynicmusic (The Cynic Project, pixelsphere.org) — CC0 — https://opengameart.org/content/town-theme-rpg",
		"  • Medieval: Market Day, The Old Tower Inn, Exploration, The Bard's Tale, Battle — RandomMind — CC0 — https://opengameart.org/content/medieval-market-day",
		"  • Dungeon Ambience — yd — CC0 — https://opengameart.org/content/dungeon-ambience",
		"  • Epic Boss Battle — Juhani Junkala (SubspaceAudio) — CC0 — https://opengameart.org/content/boss-battle-music",
		"  • Forest Ambience — TinyWorlds — CC0 — https://opengameart.org/content/forest-ambience",
		"  • Swamp Environment Audio — LokiF — CC0 — https://opengameart.org/content/swamp-environment-audio",
		"  • Wind — IgnasD — CC0 — https://opengameart.org/content/wind",
		"  • 30 CC0 SFX Loops; 80 CC0 RPG SFX — rubberduck — CC0 — https://opengameart.org/content/80-cc0-rpg-sfx",
		"  • RPG Audio; Impact Sounds — Kenney (kenney.nl) — CC0 — https://kenney.nl/assets/impact-sounds",
		"  • RPG Sound Pack; Swishes Sound Pack — artisticdude — CC0 — https://opengameart.org/content/rpg-sound-pack",
		"  • Monster Sound Pack; Battle Sound Effects — Ogrebane — CC0 — https://opengameart.org/content/monster-sound-pack-volume-1",
		"  • Magic Spell SFX — JaggedStone — CC0 — https://opengameart.org/content/magic-spell-sfx",
		"  • Level up, power up, coin — wobbleboxx — CC0 — https://opengameart.org/content/level-up-power-up-coin-get-13-sounds",
		"  • Fantasy Sound Effects Library — Little Robot Sound Factory (littlerobotsoundfactory.com) — CC BY 3.0 — https://opengameart.org/content/fantasy-sound-effects-library",
		"  • Footsteps on different surfaces — congusbongus, a partir de gravações de swuing (grama) e Eelke (metal), freesound.org — CC BY 3.0 — https://opengameart.org/content/footsteps-on-different-surfaces",
		"  • Magic SFX Sample — ViRiX Dreamcore (soundcloud.com/virix) — CC BY 3.0 — https://opengameart.org/content/magic-sfx-sample",
		"",
		"Licenças: CC0 creativecommons.org/publicdomain/zero/1.0 · CC BY 3.0 creativecommons.org/licenses/by/3.0 · CC BY 4.0 creativecommons.org/licenses/by/4.0 · OGA-BY 3.0 static.opengameart.org/OGA-BY-3.0.txt · SIL OFL 1.1 openfontlicense.org",
		"",
		"MOTOR",
		"Feito com o Godot Engine %d.%d (https://godotengine.org), licença MIT. A licença do motor, os componentes de terceiros que vêm com ele e os textos das licenças estão nesta tela (abas Godot Engine, Terceiros e Licenças) e no arquivo %s, que acompanha cada pacote do jogo." % [int(v.get("major", 4)), int(v.get("minor", 3)), FILE_NAME],
		"",
		"AUTORIDADES CERTIFICADORAS",
		"Para conferir o certificado do servidor, o jogo usa a lista de autoridades certificadoras da Mozilla (Mozilla Contributors, Mozilla Public License 2.0; texto completo em Licenças), a mesma \"CA certificates\" do Godot listada em Terceiros, numa versão mais nova que vai junto do jogo (certs/ca-certificates.crt).",
	]))

## Licença do Godot Engine (MIT/Expat), com o aviso de direitos que ela exige, e a frase de atribuição que a
## licença do FreeType (FTL) pede na documentação de quem o distribui.
static func engine_text() -> String:
	var ft_years := _first_copyright("The FreeType Project", "1996-2023, ").get_slice(",", 0).strip_edges()
	return "\n".join(PackedStringArray([
		"Este jogo usa o Godot Engine (https://godotengine.org), disponível sob a licença MIT (Expat):",
		"",
		Engine.get_license_text().strip_edges(),
		"",
		"O Godot inclui bibliotecas de terceiros, todas listadas com os direitos e a licença de cada uma em Terceiros e com os textos completos em Licenças. Entre elas:",
		"",
		"Portions of this software are copyright © %s The FreeType Project (www.freetype.org). All rights reserved." % ft_years,
		"",
		"ENet: Copyright (c) %s, licença MIT (Expat)." % _first_copyright("ENet", "2002-2024, Lee Salzman"),
		"",
		"Mbed TLS: Copyright The Mbed TLS Contributors. Licensed under the Apache License, Version 2.0 (the \"License\"); you may not use this file except in compliance with the License. You may obtain a copy of the License at http://www.apache.org/licenses/LICENSE-2.0 (texto completo em Licenças).",
	]))

## Primeira linha de direitos de um componente do motor ("anos, titular"), ou o padrão se ele não existir.
static func _first_copyright(component: String, fallback: String) -> String:
	for c in Engine.get_copyright_info():
		if str(c.get("name", "")) == component:
			var parts: Array = c.get("parts", [])
			var lines: Array = parts[0].get("copyright", []) if not parts.is_empty() else []
			if not lines.is_empty():
				return str(lines[0])
	return fallback

## Componentes de terceiros do motor: nome, direitos e licença de cada parte (e os arquivos, quando o
## componente tem partes com licenças diferentes).
static func components_text() -> String:
	var out := PackedStringArray([
		"Componentes de terceiros incluídos no Godot Engine e, portanto, neste jogo, com os direitos e a licença de cada parte. Os textos completos das licenças estão em Licenças.",
	])
	for c in Engine.get_copyright_info():
		var parts: Array = c.get("parts", [])
		out.append("")
		out.append(str(c.get("name", "")))
		for part in parts:
			if parts.size() > 1:
				out.append("    Arquivos: " + ", ".join(PackedStringArray(part.get("files", []))))
			for line in part.get("copyright", []):
				out.append("    Copyright © " + str(line))
			out.append("    Licença: " + str(part.get("license", "")))
	return "\n".join(out)

## Textos completos das licenças citadas pelos componentes, em ordem alfabética.
static func licenses_text() -> String:
	var info: Dictionary = Engine.get_license_info()
	var names := info.keys()
	names.sort()
	var out := PackedStringArray()
	for n in names:
		out.append("==== %s ====" % n)
		out.append("")
		out.append(str(info[n]).strip_edges())
		out.append("")
	return "\n".join(out)

## Tudo junto, para o arquivo que vai nos pacotes (as seções 2, 3 e 4 são as abas Godot Engine, Terceiros e
## Licenças da tela).
static func full_text(version: String) -> String:
	return "\n".join(PackedStringArray([
		"CINZAS DO MERIDIANO %s — créditos e licenças de terceiros" % version,
		"(o mesmo conteúdo da tela \"Créditos e licenças\" do menu inicial do jogo)",
		"",
		"1. CRÉDITOS DO JOGO",
		"",
		_wrap(game_text(version)),
		"",
		"2. GODOT ENGINE",
		"",
		_wrap(engine_text()),
		"",
		"3. COMPONENTES DE TERCEIROS DO GODOT ENGINE (Terceiros)",
		"",
		_wrap(components_text()),
		"",
		"4. TEXTOS DAS LICENÇAS (Licenças)",
		"",
		licenses_text(),
	]))

## Quebra as linhas com mais de `width` colunas nos espaços, mantendo o recuo (e o dos itens com •).
static func _wrap(text: String, width := FILE_WIDTH) -> String:
	var out := PackedStringArray()
	for line in text.split("\n"):
		var indent := ""
		while indent.length() < line.length() and line[indent.length()] == " ":
			indent += " "
		var cont := indent + ("  " if line.strip_edges().begins_with("•") else "")
		var cur := line
		while cur.length() > width:
			var cut := cur.rfind(" ", width)
			if cut <= cont.length():
				break
			out.append(cur.substr(0, cut))
			cur = cont + cur.substr(cut + 1)
		out.append(cur)
	return "\n".join(out)

## Grava o arquivo de licenças (UTF-8 com BOM, para o Bloco de Notas e o TextEdit acertarem os acentos).
static func write_file(path: String, version: String) -> Error:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		var err := FileAccess.get_open_error()
		printerr("não foi possível gravar %s: %s" % [path, error_string(err)])
		return err
	f.store_buffer(PackedByteArray([0xEF, 0xBB, 0xBF]))
	f.store_string(full_text(version) + "\n")
	f.close()
	return OK
