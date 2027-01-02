extends SceneTree
## Converte os atlas PNG de montar_herois.py em texturas .res comprimidas para a placa de vídeo, com mipmaps
## (PortableCompressedTexture2D, Basis Universal: BC7 no computador). Uso:
##   godot --headless --path client --script ../tools/personagens/empacotar_texturas.gd -- <pasta dos PNG> <destino res://> [prefixo...]

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(a[1])
	var total := 0
	for f in DirAccess.get_files_at(a[0]):
		if not f.ends_with(".png") or (a.size() > 2 and not Array(a.slice(2)).any(func(p): return f.begins_with(p + "_"))):
			continue
		var img := Image.load_from_file(a[0].path_join(f))
		var alfa := img.detect_alpha() != Image.ALPHA_NONE
		if not alfa:
			img.convert(Image.FORMAT_RGB8)
		img.generate_mipmaps()
		var t := PortableCompressedTexture2D.new()
		t.keep_compressed_buffer = true
		# rosto e cabelo: BC7 direto, sem a perda do Basis, para o traço e a íris ficarem nítidos
		var fino := (f.contains("_rosto") or f.contains("_cabelo")) and not f.contains("regioes")
		if fino:
			img.convert(Image.FORMAT_RGBA8)
		t.create_from_image(img, PortableCompressedTexture2D.COMPRESSION_MODE_BPTC if fino else PortableCompressedTexture2D.COMPRESSION_MODE_BASIS_UNIVERSAL)
		var out := a[1].path_join(f.get_basename() + ".res")
		ResourceSaver.save(t, out, ResourceSaver.FLAG_COMPRESS)
		var n := FileAccess.get_file_as_bytes(out).size()
		total += n
		print(f, " ", img.get_size(), " alfa ", alfa, " -> ", n / 1024, " KB formato ", t.get_format(), " mip ", t.get_image().get_mipmap_count())
	print("total ", total / 1024, " KB")
	quit()
