extends "res://tools/essai_duo.gd"
## Essai « --net=hote » et « --net=invite » : la partie à deux par Internet, avec les codes (scripts/internet.gd).
## À lancer derrière deux fausses box (espaces réseau séparés) ; ZMB_STUN donne les adresses du serveur STUN d'essai.
func lancer_net(q: String) -> void:
	qui = q; dos = OS.get_environment("ZMB_DUO")
	var N = G.reseau.net
	for x in [["8.8.8.8", 47654, true], ["255.255.255.255", 65535, false], ["1.0.0.1", 1, true]]:
		var c: String = N.en_code(x[0], x[1], x[2])
		var d: Dictionary = N.lire(c.to_lower().replace("0", "o"))
		dit("code " + c, d.get("ip") == x[0] and d.get("port") == x[1] and d.get("hote") == x[2], str(d))
	dit("faute de frappe vue", N.lire("ABCD-1234-XYZ").is_empty())
	var t0 := Time.get_ticks_msec()
	if q == "hote":
		N.ouvrir()
		await attend("j'ai un code", func(): return N.code != "", 12.0, func(): return N.texte)
		print("  ", N.code, " ", N._moi.get("ip"), ":", N._moi.get("port"), " · ", N.texte)
		poste("code", N.code)
		var autre = await lit("code", 40.0)
		if autre is String and autre != "":
			await sec(1.0)
			N.valider(autre)
		await attend("il est connecté", func(): return G.reseau.id_ami != 0, 40.0, func(): return N.texte)
		print("  relié en %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
		await rdv("relie")
		G.main.start_game("normal", false)
	else:
		N.valider(await lit("code", 60.0))
		t0 = Time.get_ticks_msec()
		await attend("relié ou un code à donner", func(): return N.code != "" or G.reseau.id_ami != 0, 20.0, func(): return N.texte)
		poste("code", N.code)
		print("  ", N.code if N.code != "" else "entré directement", " · ", N.texte)
		await attend("je suis connecté", func(): return G.reseau.id_ami != 0, 40.0, func(): return N.texte)
		print("  relié en %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
		await rdv("relie")
	await attend("on joue ensemble", func(): return G.reseau.ami_la() and G.mode != "title", 40.0, func(): return G.reseau.etat)
	await sec(12.0)                                     # le passage reste ouvert
	dit("toujours ensemble", G.reseau.ami_la() and G.reseau._t - G.reseau.ami.vu < 1.0)
	await rdv("fin")
	await sec(0.5)
	print("DUO-%s BILAN %d ok, %d ratés %s" % [qui, ok, rates.size(), rates])
	get_tree().quit()
