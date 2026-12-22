@tool
extends EditorScript
## Crea un .tres por bioma en res://biomes/overrides/ para editarlo en el Inspector.
## Ábrelo en el editor de scripts y usa Archivo > Ejecutar (Ctrl+Mayús+X).
## A partir de ahí manda el .tres: bórralo para volver a los valores del JSON.
## No pisa los que ya existan.

func _run() -> void:
	var database: BiomeDatabase = BiomeDatabase.load_default()
	for biome: BiomeData in database.biomes:
		var path: String = "%s%s.tres" % [BiomeDatabase.OVERRIDES_DIR, biome.id]
		if ResourceLoader.exists(path):
			print("Ya existe, no se toca: ", path)
			continue
		print("%s -> %s" % [error_string(ResourceSaver.save(biome, path)), path])
	EditorInterface.get_resource_filesystem().scan()
