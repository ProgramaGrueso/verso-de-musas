extends "res://tests/balance.gd"
## Dureza de cada variante de élite con el bot de balance.gd (mismos argumentos). Añade una tabla por variante.
## Uso: godot --headless --path . --script tests/elite_variants_sim.gd -- 200 0 all 1

var variants := {}


func _fight(G, ids: Array, tier: String) -> bool:
	var won := super(G, ids, tier)
	var t = G.get("eliteTrait")
	if tier == "elite" and t is Dictionary and t.enc == "+".join(ids):
		for k in ["%d · %s" % [G.act, t.id if t.id != "" else "(normal)"], "%d · %s · %s" % [G.act, t.enc, t.id if t.id != "" else "(normal)"]]:
			if not variants.has(k):
				variants[k] = [0, 0]
			variants[k][0] += 1
			variants[k][1] += 0 if won else 1
	return won


func _report(nm: int, ms: int) -> void:
	super(nm, ms)
	print("\n-- Variantes de élite (combates · % derrotas) --")
	var ks := variants.keys()
	ks.sort()
	for k in ks:
		print("  %-44s %5d  %5.1f%%" % [k, variants[k][0], 100.0 * variants[k][1] / variants[k][0]])
