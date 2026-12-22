extends SceneTree
## Crea las dos texturas del terreno, que se repiten sin costuras. Solo hace falta volver a
## ejecutarlo para cambiar su aspecto:
##   godot --headless --path . --script res://shaders/textures/generar_texturas.gd

const LADO := 512


func _init() -> void:
	# Un canal por superficie. 0.5 = no cambia el color.
	var tierra := _ruido(11, 0.02, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 5)
	var arena := _ruido(12, 0.012, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 2)
	var nieve := _ruido(13, 0.008, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 3)
	var grietas := _ruido(14, 0.018, FastNoiseLite.TYPE_CELLULAR, 1)
	var detalle := Image.create_empty(LADO, LADO, false, Image.FORMAT_RGBA8)
	for y in LADO:
		for x in LADO:
			# Rizos del viento: un número entero de ondas para que casen los bordes.
			var rizo := sin(TAU * (y * 14.0 / LADO + arena.get_pixel(x, y).r * 1.6)) * 0.5 + 0.5
			var grieta := smoothstep(0.02, 0.2, grietas.get_pixel(x, y).r)
			detalle.set_pixel(x, y, Color(
				_contraste(tierra.get_pixel(x, y).r, 1.1),
				0.42 + rizo * 0.16,
				0.5 + (nieve.get_pixel(x, y).r - 0.5) * 0.3,
				lerpf(0.12, 0.5 + (tierra.get_pixel(x, y).r - 0.5) * 0.35, grieta)))
	detalle.save_png("res://shaders/textures/terrain_detail.png")

	# Roca: capas horizontales rotas por ruido. GB guarda la pendiente (normal).
	var basta := _ruido(21, 0.01, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 5)
	var placas := _ruido(22, 0.014, FastNoiseLite.TYPE_CELLULAR, 2)
	var alturas := PackedFloat32Array()
	for y in LADO:
		for x in LADO:
			var b := basta.get_pixel(x, y).r
			var capa := sin(TAU * (y * 9.0 / LADO + b * 1.3)) * 0.5 + 0.5
			alturas.append(capa * 0.4 + b * 0.35 + placas.get_pixel(x, y).r * 0.25)
	var roca := Image.create_empty(LADO, LADO, false, Image.FORMAT_RGB8)
	for y in LADO:
		for x in LADO:
			var h := alturas[y * LADO + x]
			var dx := alturas[y * LADO + (x + 1) % LADO] - alturas[y * LADO + posmod(x - 1, LADO)]
			var dy := alturas[((y + 1) % LADO) * LADO + x] - alturas[posmod(y - 1, LADO) * LADO + x]
			roca.set_pixel(x, y, Color(_contraste(h, 0.9), clampf(0.5 - dx * 4.0, 0.0, 1.0), clampf(0.5 - dy * 4.0, 0.0, 1.0)))
	roca.save_png("res://shaders/textures/terrain_rock.png")
	quit()


func _ruido(semilla: int, frecuencia: float, tipo: FastNoiseLite.NoiseType, octavas: int) -> Image:
	var r := FastNoiseLite.new()
	r.seed = semilla
	r.noise_type = tipo
	r.frequency = frecuencia
	r.fractal_octaves = octavas
	if tipo == FastNoiseLite.TYPE_CELLULAR:
		r.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		r.fractal_type = FastNoiseLite.FRACTAL_NONE
	return r.get_seamless_image(LADO, LADO)


func _contraste(v: float, cuanto: float) -> float:
	return clampf(0.5 + (v - 0.5) * cuanto, 0.0, 1.0)
