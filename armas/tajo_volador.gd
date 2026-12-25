class_name TajoVolador
extends Node3D
## Un corte que sale volando del arma: atraviesa a los enemigos, pierde fuerza con cada uno y se deshace.
## Lo sueltan los golpes con `tajo_dano` (ver DatosAtaque). También dibuja los de otros jugadores (`solo_visual`)
## y los del visor de Maestrías.

## Lo que conserva después de atravesar a cada enemigo.
const PIERDE := 0.8
## Los árboles y las rocas lo paran: esto es la parte del daño que se llevan.
const A_RECURSOS := 0.6
## Más inclinado que esto contra el suelo, choca; menos, resbala por encima.
const RESBALA := 0.75
const CADA_POLVO := 1.3

static var _mallas := {}
static var _sombreador: Shader

var jugador
var arma: DatosArma
var atk: DatosAtaque
var dano := 10.0
var alcance := 10.0
var rapidez := 24.0
var ancho := 1.5
var color := Color(0.75, 1.0, 0.55)
var solo_visual := false
## A quién ya le ha dado (también los que ha tocado el arma en el mismo golpe).
var tocados: Array = []

var _dir := Vector3.FORWARD
## A lo largo del corte.
var _eje := Vector3.RIGHT
var _recorrido := 0.0
var _t := 0.0
var _fin := false
var _capas: Array[MeshInstance3D] = []
var _polvo := 0.4
var _luz: OmniLight3D


## `giro` en grados: 0 = llano, 90 = de arriba abajo.
static func crear(escena: Node, desde: Vector3, hacia: Vector3, giro: float, datos: DatosAtaque) -> TajoVolador:
	var t := TajoVolador.new()
	t.atk = datos
	t.dano = datos.tajo_dano
	t.alcance = datos.tajo_alcance
	t.rapidez = datos.tajo_rapidez
	t.ancho = datos.tajo_ancho
	t.color = datos.tajo_color
	t._lanzar(escena, desde, hacia, giro)
	return t


## El de otro jugador: solo se ve.
static func crear_visto(escena: Node, desde: Vector3, hacia: Vector3, giro: float, medio_largo: float, llega: float, corre: float, tinte: Color) -> TajoVolador:
	var t := TajoVolador.new()
	t.solo_visual = true
	t.ancho = medio_largo
	t.alcance = llega
	t.rapidez = corre
	t.color = tinte
	t._lanzar(escena, desde, hacia, giro)
	return t


func _lanzar(escena: Node, desde: Vector3, hacia: Vector3, giro: float) -> void:
	_dir = hacia.normalized()
	var derecha := _dir.cross(Vector3.UP)
	derecha = derecha.normalized() if derecha.length() > 0.01 else Vector3.RIGHT
	_eje = derecha.rotated(_dir, deg_to_rad(giro))
	escena.add_child(self)
	global_position = desde
	_orientar()


func _ready() -> void:
	# El corte y dos copias que se quedan atrás: es lo que da la sensación de velocidad. Cada uno lleva
	# la media luna (se ve de lado y desde arriba) y su frente, que tiene alto (se ve desde atrás).
	for i in 3:
		var mi := MeshInstance3D.new()
		mi.mesh = _malla()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 2.0
		var mat := ShaderMaterial.new()
		mat.shader = _shader()
		mat.set_shader_parameter("color", Color(color, 1.0 if i == 0 else 0.5 / i))
		mat.set_shader_parameter("semilla", randf() * 20.0)
		mat.render_priority = 2 - i
		mi.material_override = mat
		mi.position = Vector3(0.0, 0.0, 0.5 * i)
		add_child(mi)
		_capas.append(mi)
	_luz = OmniLight3D.new()
	_luz.light_color = color
	_luz.light_energy = 2.4
	_luz.omni_range = 3.0 + ancho
	add_child(_luz)
	_chispas()
	_crecer()


func _orientar() -> void:
	# -Z hacia delante y X a lo largo del corte.
	global_basis = Basis(_eje, (-_dir).cross(_eje), -_dir).orthonormalized()


## Sale pequeño y se abre de golpe; al final se afina hasta borrarse.
func _crecer() -> void:
	var parte := clampf(_recorrido / alcance, 0.0, 1.0)
	var abre := lerpf(0.45, 1.0, 1.0 - pow(1.0 - clampf(_t / 0.09, 0.0, 1.0), 3.0)) * lerpf(1.0, 1.18, parte)
	var queda := 1.0 - smoothstep(0.62, 1.0, parte)
	for i in _capas.size():
		_capas[i].scale = Vector3.ONE * ancho * abre * (1.0 - 0.10 * i)
		_capas[i].position.z = (0.18 + 0.42 * i) * clampf(_t / 0.12, 0.0, 1.0) * ancho * 0.6 if i > 0 else 0.0
		(_capas[i].material_override as ShaderMaterial).set_shader_parameter("vida", queda)
	_luz.light_energy = 2.4 * queda


func _physics_process(delta: float) -> void:
	if _fin:
		return
	_t += delta
	# Sale disparado y va perdiendo fuerza.
	var paso := rapidez * lerpf(1.25, 0.7, clampf(_recorrido / alcance, 0.0, 1.0)) * delta
	var desde := global_position
	var hasta := desde + _dir * paso
	if is_instance_valid(jugador):
		var golpe := Punteria.rayo(jugador, desde - _dir * 0.2, hasta + _dir * 0.35)
		if not solo_visual:
			_cortar(desde, paso)
		if not golpe.is_empty() and not _de_paso(golpe["collider"]):
			var normal: Vector3 = golpe["normal"]
			if not solo_visual and golpe["collider"] is Recurso:
				_dar_a_recurso(golpe["collider"])
				_chocar(golpe["position"], normal)
				return
			if normal.dot(-_dir) > RESBALA:
				_chocar(golpe["position"], normal)
				return
			# Sigue la ladera en vez de meterse en ella.
			_dir = _dir.slide(normal).normalized()
			hasta = (golpe["position"] as Vector3) + normal * 0.5
			_eje = (_eje - _dir * _eje.dot(_dir)).normalized()
			_orientar()
		_levantar_polvo(paso)
	global_position = hasta
	_recorrido += paso
	_crecer()
	if _recorrido >= alcance:
		_fin = true
		queue_free()


## Enemigos y jugadores no lo paran.
func _de_paso(que: Object) -> bool:
	return que is Node and ((que as Node).is_in_group("enemigos") or (que as Node).is_in_group("rivales") or (que as Node).is_in_group("jugadores"))


## Da a todo lo que barre el corte entero, no solo el centro.
func _cortar(desde: Vector3, paso: float) -> void:
	var normal := _eje.cross(_dir)
	var medio := ancho * 0.95
	for nodo in Punteria.blancos(get_tree()):
		if nodo in tocados or not jugador._objetivo_valido(nodo):
			continue
		var e := nodo as Node3D
		var alto := Punteria.alto(e)
		var gordo := 0.25 + alto * 0.14
		for k: float in [0.15, 0.5, 0.85]:
			var d := e.global_position + Vector3.UP * alto * k - desde
			var delante := d.dot(_dir)
			if delante > -gordo - 0.3 and delante < paso + gordo + 0.2 and absf(d.dot(_eje)) < medio + gordo and absf(d.dot(normal)) < 0.45 + maxf(alto * 0.18, gordo):
				_dar(e)
				break


func _dar(e: Node3D) -> void:
	tocados.append(e)
	var total: float = dano * jugador.dominio.multiplicador(arma)
	var critico: bool = e.get("expuesto") == true
	if critico:
		total *= arma.multiplicador_critico
	jugador.dominio.ganar(arma, 0.5)
	jugador._dar_efectos(e, atk)
	e.call("recibir_dano", total, Vector3(_dir.x, 0.0, _dir.z).normalized() * atk.empuje * 0.7 + Vector3.UP * 0.8, jugador)
	dano *= PIERDE
	Destello.chispazo(get_parent(), Punteria.centro(e), _eje, color, ancho)
	jugador.agregar_trauma(0.28)
	jugador._hitstop(0.035)
	if critico and jugador.hud:
		jugador.hud.mostrar_golpe("¡CRÍTICO!")


func _dar_a_recurso(r: Recurso) -> void:
	if r in tocados:
		return
	jugador.dominio.ganar(arma, 0.15)
	r.call("recibir_dano", dano * A_RECURSOS * jugador.dominio.multiplicador(arma), _dir * 2.0, jugador)


## Contra una pared o un árbol revienta en chispas.
func _chocar(donde: Vector3, normal: Vector3) -> void:
	_fin = true
	Destello.chispazo(get_parent(), donde + normal * 0.1, _eje, color, ancho * 1.2)
	Polvo.crear(get_parent(), donde + normal * 0.2, 0.7, true)
	queue_free()


## El suelo por el que pasa rozando se levanta.
func _levantar_polvo(paso: float) -> void:
	_polvo -= paso
	if _polvo > 0.0:
		return
	_polvo = CADA_POLVO
	var golpe := Punteria.rayo(jugador, global_position, global_position + Vector3.DOWN * 2.1)
	if not golpe.is_empty() and (golpe["collider"] as Node).is_in_group("terreno"):
		Polvo.crear(get_parent(), golpe["position"], 0.35 + 0.35 * absf(_eje.y))


func _chispas() -> void:
	var p := CPUParticles3D.new()
	var raya := BoxMesh.new()
	raya.size = Vector3(0.025, 0.025, 0.26)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color.lerp(Color.WHITE, 0.4)
	raya.material = mat
	p.mesh = raya
	p.amount = 18
	p.lifetime = 0.3
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(ancho * 0.85, 0.03, 0.05)
	p.direction = Vector3(0, 0, 1)
	p.spread = 14.0
	p.gravity = Vector3.DOWN * 2.0
	p.initial_velocity_min = -6.0
	p.initial_velocity_max = -2.0
	p.particle_flag_align_y = false
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var baja := Curve.new()
	baja.add_point(Vector2(0, 1))
	baja.add_point(Vector2(1, 0))
	p.scale_amount_curve = baja
	add_child(p)


# =========================================================
# FORMA
# =========================================================

## Medio alto del frente, con el corte de medio largo 1.
const ALTO_FRENTE := 0.36


## Media luna de radio 1, con las puntas afiladas y echadas hacia atrás. UV.x va de punta a punta y UV.y de dentro a fuera.
## El frente es una cinta de pie sobre el filo: UV.y va de 2 a 3 para que el sombreado la distinga.
static func _malla() -> ArrayMesh:
	if _mallas.has("luna"):
		return _mallas["luna"]
	var puntos := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	const N := 28
	const M := 4
	for i in N + 1:
		var u := float(i) / N
		var a := lerpf(-1.25, 1.25, u)
		# El borde de fuera es un arco; el de dentro, otro más cerrado: se juntan en las puntas.
		var fuera := Vector3(sin(a) / sin(1.25), 0.0, -(cos(a) - cos(1.25)) * 0.78)
		var grueso := 0.52 * pow(maxf(cos(a * 1.2566), 0.0), 0.7)
		for k in M + 1:
			var v := float(k) / M
			puntos.append(fuera + Vector3(0.0, 0.0, grueso * (1.0 - v)))
			uvs.append(Vector2(u, v))
	for i in N:
		for k in M:
			var p := i * (M + 1) + k
			indices.append_array([p, p + 1, p + M + 1, p + 1, p + M + 2, p + M + 1])
	var desde := puntos.size()
	for i in N + 1:
		var u := float(i) / N
		var a := lerpf(-1.25, 1.25, u)
		var filo := Vector3(sin(a) / sin(1.25), 0.0, -(cos(a) - cos(1.25)) * 0.78)
		var alto := ALTO_FRENTE * pow(maxf(cos(a * 1.2566), 0.0), 0.8)
		for k in M + 1:
			var v := float(k) / M
			# Se comba hacia atrás por arriba y por abajo, como la ola de una proa.
			puntos.append(filo + Vector3(0.0, (v * 2.0 - 1.0) * alto, pow(v * 2.0 - 1.0, 2.0) * 0.22))
			uvs.append(Vector2(u, 2.0 + v))
	for i in N:
		for k in M:
			var p := desde + i * (M + 1) + k
			indices.append_array([p, p + 1, p + M + 1, p + 1, p + M + 2, p + M + 1])
	var datos := []
	datos.resize(Mesh.ARRAY_MAX)
	datos[Mesh.ARRAY_VERTEX] = puntos
	datos[Mesh.ARRAY_TEX_UV] = uvs
	datos[Mesh.ARRAY_INDEX] = indices
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, datos)
	_mallas["luna"] = m
	return m


static func _shader() -> Shader:
	if _sombreador == null:
		_sombreador = Shader.new()
		_sombreador.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 color : source_color = vec4(0.75, 1.0, 0.55, 1.0);
uniform float vida = 1.0;
uniform float semilla = 0.0;
float azar(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float ruido(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(azar(i), azar(i + vec2(1, 0)), f.x), mix(azar(i + vec2(0, 1)), azar(i + vec2(1, 1)), f.x), f.y);
}
void fragment() {
	// Filo casi blanco por fuera y una cola a rayas que se deshilacha hacia dentro.
	bool frente = UV.y > 1.5;
	float v = frente ? 1.0 - abs(UV.y - 2.5) * 2.0 : UV.y;
	float rayas = ruido(vec2(UV.x * 34.0 + semilla, v * 1.6 + TIME * 7.0)) * 0.6 + ruido(vec2(UV.x * 11.0 - semilla, v * 3.0 + TIME * 11.0)) * 0.4;
	float puntas = smoothstep(0.0, 0.12, UV.x) * smoothstep(1.0, 0.88, UV.x);
	float filo = frente ? smoothstep(0.62, 0.92, v) : smoothstep(0.72, 0.97, v);
	float cola = pow(v, frente ? 0.8 : 1.5) * smoothstep(0.18, 0.62, rayas + v * 0.35);
	float a = max(filo, cola * 0.85) * puntas;
	// Al acabar se come a sí mismo por las rayas en vez de apagarse entero.
	a *= smoothstep(1.0 - vida - 0.12, 1.0 - vida + 0.22, rayas * 0.55 + v * 0.55);
	// El color va más cargado lejos del filo: así se distingue también a pleno sol.
	vec3 fuerte = color.rgb * color.rgb;
	ALBEDO = mix(mix(fuerte * 0.9, color.rgb, v), vec3(1.0), filo * 0.85) * (1.0 + filo * 2.2);
	ALPHA = clamp(a * 1.15, 0.0, 1.0) * color.a;
}
"""
	return _sombreador
