extends "res://tests/balance.gd"
## % de victorias del bot de balance.gd con un reto activo (VDM_CHAL=id; sin él, igual que balance.gd).
## Uso: VDM_CHAL=breve godot --headless --path . --script tests/challenges_sim.gd -- 100 0 all 1


func _favor(G) -> void:
	if G.act == 1 and not G.has("chal"):
		Challenges.start(G, OS.get_environment("VDM_CHAL"))
	super(G)


## Mecenazgo (id bolsa_llena): el mazo solo crece en la tienda, así que el bot compra cartas antes que reliquias.
func _shop(G) -> void:
	if Challenges.active(G) == "bolsa_llena":
		var sh := RunGen.gen_shop(G)
		var items: Array = sh.cards.duplicate()
		while not items.is_empty() and G.deck.size() < 28:
			var best := _better_card(G, items.map(func(x): return x.id))
			var it: Dictionary = items.filter(func(x): return x.id == best)[0]
			items.erase(it)
			if G.gold >= it.price:
				G.gold -= it.price
				Eng.gain_card(G, it.id)
		for it in sh.relics:
			if G.gold >= it.price:
				G.gold -= it.price
				Eng.add_relic(G, it.id)
		return
	super(G)


func _report(_nm: int, _ms: int) -> void:
	var line := "%-13s" % OS.get_environment("VDM_CHAL")
	var w := 0
	var n := 0
	for ch in out:
		line += "  %s %.0f%%" % [ch, 100.0 * out[ch].wins / out[ch].runs]
		w += out[ch].wins
		n += out[ch].runs
	print("%s  | global %.1f%% · topes de turno %d" % [line, 100.0 * w / n, turn_cap_hits])
