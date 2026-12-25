## Équipe-fantôme (scripts/croisement/equipe_fantome.gd) : résumé de l'équipe, petit fichier, relecture sans confiance
## du fichier d'un ami.
extends "res://tests/cas_de_test.gd"

const EquipeFantome := preload("res://scripts/croisement/equipe_fantome.gd")
const ESPECES := ["bouloche", "patatou", "bricolin", "ornisoc", "poelpe", "baobo"]


func _ids() -> PackedStringArray:
	return PackedStringArray(ESPECES)


func _equipe_de_partie() -> Array[Dictionary]:
	return [
		{"uid": 1, "espece": "bouloche", "niveau": 4, "xp": 3.5, "stade": 1, "variante": 0, "poste": "mine"},
		{"uid": 2, "espece": "patatou", "niveau": 12, "xp": 0.0, "stade": 2, "variante": 0, "poste": "ferme"},
		{"uid": 3, "espece": "bricolin", "niveau": 4, "xp": 1.0, "stade": 1, "variante": 2, "poste": "atelier"},
		{"uid": 4, "espece": "ornisoc", "niveau": 1, "xp": 0.0, "stade": 1, "variante": 0, "poste": ""},
		{"uid": 5, "espece": "poelpe", "niveau": 7, "xp": 0.0, "stade": 1, "variante": 0, "poste": "cuisine"},
		{"uid": 6, "espece": "baobo", "niveau": 9, "xp": 0.0, "stade": 1, "variante": 3, "poste": "cuisine"},
	]


func test_le_resume_garde_especes_variantes_niveaux_des_cinq_meilleures() -> void:
	var resume: Array[Dictionary] = EquipeFantome.resumer(_equipe_de_partie())
	verifier_egal(resume, [
		{"espece": "patatou", "variante": 0, "niveau": 12},
		{"espece": "baobo", "variante": 3, "niveau": 9},
		{"espece": "poelpe", "variante": 0, "niveau": 7},
		{"espece": "bouloche", "variante": 0, "niveau": 4},
		{"espece": "bricolin", "variante": 2, "niveau": 4},
	], "les 5 plus hauts niveaux (à égalité la plus ancienne), sans xp, poste ni uid")


func test_le_fichier_relu_redonne_la_meme_equipe() -> void:
	var resume: Array[Dictionary] = EquipeFantome.resumer(_equipe_de_partie())
	var octets: PackedByteArray = EquipeFantome.vers_octets(resume)
	verifier_egal(EquipeFantome.depuis_octets(octets, _ids(), 30), resume, "aller-retour sans perte")
	verifier(octets.size() < 300, "un petit fichier (%d octets)" % octets.size())
	verifier(octets.size() <= EquipeFantome.OCTETS_MAX, "sous la taille lue")


func test_meme_equipe_memes_octets() -> void:
	var a: PackedByteArray = EquipeFantome.vers_octets(EquipeFantome.resumer(_equipe_de_partie()))
	var melangee: Array[Dictionary] = _equipe_de_partie()
	melangee.reverse()
	var b: PackedByteArray = EquipeFantome.vers_octets(EquipeFantome.resumer(melangee))
	verifier_egal(a, b, "l'ordre de la partie ne change pas le fichier")
	verifier(a.get_string_from_utf8().begins_with("{\"equipe\":[{\"espece\":\"patatou\",\"niveau\":12,\"variante\":0}"),
		"clés triées, sans espaces : %s" % a.get_string_from_utf8())
	verifier(a.get_string_from_utf8().ends_with("],\"v\":1}"), "version du format")


func test_le_fichier_d_un_ami_est_relu_sans_confiance() -> void:
	var ids: PackedStringArray = _ids()
	verifier(EquipeFantome.depuis_octets(PackedByteArray(), ids, 30).is_empty(), "vide : refusé")
	verifier(EquipeFantome.depuis_octets("pas du json".to_utf8_buffer(), ids, 30).is_empty(), "illisible : refusé")
	verifier(EquipeFantome.depuis_octets("[1,2]".to_utf8_buffer(), ids, 30).is_empty(), "pas un objet : refusé")
	verifier(EquipeFantome.depuis_octets("{\"v\":2,\"equipe\":[{\"espece\":\"bouloche\",\"niveau\":3}]}".to_utf8_buffer(),
		ids, 30).is_empty(), "autre version : refusé")
	var six: Array = []
	for i: int in 6:
		six.append({"espece": "bouloche", "niveau": 3, "variante": 0})
	verifier(EquipeFantome.depuis_octets(EquipeFantome.vers_octets(six), ids, 30).is_empty(), "plus de 5 créatures : refusé")
	var gros: PackedByteArray = ("{\"v\":1,\"equipe\":[],\"x\":\"%s\"}" % "a".repeat(EquipeFantome.OCTETS_MAX)).to_utf8_buffer()
	verifier(EquipeFantome.depuis_octets(gros, ids, 30).is_empty(), "trop gros : pas lu")
	var bizarre: String = "{\"v\":1,\"equipe\":[{\"espece\":\"inconnue\",\"niveau\":3},{\"espece\":\"bouloche\",\"niveau\":999,\"variante\":7}," \
		+ "{\"espece\":\"patatou\",\"niveau\":-4,\"variante\":1},{\"espece\":12,\"niveau\":3},{\"espece\":\"ornisoc\",\"niveau\":\"5\"}]}"
	verifier_egal(EquipeFantome.depuis_octets(bizarre.to_utf8_buffer(), ids, 30), [
		{"espece": "bouloche", "variante": 0, "niveau": 30},
		{"espece": "patatou", "variante": 1, "niveau": 1},
	], "espèce inconnue ou niveau qui n'est pas un nombre : ignorés ; niveau borné ; variante inconnue = normale")


func test_le_fichier_d_un_ami_au_bord_des_bornes_passe() -> void:
	# Jumeau du refus : exactement 5 créatures, niveaux 1 et niveau_max, variantes 0 et 3.
	var cinq: Array = [{"espece": "bouloche", "niveau": 1, "variante": 0}, {"espece": "baobo", "niveau": 30, "variante": 3},
		{"espece": "poelpe", "niveau": 2, "variante": 1}, {"espece": "ornisoc", "niveau": 3, "variante": 2},
		{"espece": "patatou", "niveau": 4, "variante": 0}]
	verifier_egal(EquipeFantome.depuis_octets(EquipeFantome.vers_octets(cinq), _ids(), 30), cinq, "5 créatures aux bornes : relues telles quelles")


## Boss de la semaine (scripts/croisement/boss_semaine.gd) : la part du joueur voyage dans le même petit fichier.
func test_la_part_du_boss_de_la_semaine_voyage_dans_le_fichier() -> void:
	var cinq: Array = []
	for espece: String in ["bouloche", "patatou", "bricolin", "ornisoc", "baobo"]:
		cinq.append({"espece": espece, "niveau": 30, "variante": 3, "accessoires": {"tete": "casque_chantier",
			"cou": "echarpe_arc_en_ciel"}})
	var part := {"d": EquipeFantome.BOSS_MAX, "s": 10000000}
	var octets := EquipeFantome.vers_octets(cinq, part)
	verifier(octets.size() <= EquipeFantome.OCTETS_MAX, "cas 24 : 5 créatures, accessoires et part tiennent (%d octets)" % octets.size())
	var lu := EquipeFantome.lire(octets, _ids(), 30)
	verifier_egal(lu.boss, part, "la part revient telle quelle")
	verifier_egal(EquipeFantome.depuis_octets(octets, _ids(), 30), EquipeFantome.depuis_octets(EquipeFantome.vers_octets(cinq),
		_ids(), 30), "cas 24 : un ancien lecteur relit la même équipe, champ ignoré")
	verifier_egal(EquipeFantome.vers_octets(cinq, {}), EquipeFantome.vers_octets(cinq), "sans part : les octets d'avant")
	verifier_egal(EquipeFantome.lire(EquipeFantome.vers_octets(cinq), _ids(), 30).boss, {}, "fichier d'avant : aucune part")


func test_une_part_mal_formee_est_ignoree_sans_refuser_l_equipe() -> void:
	var ids := _ids()
	var equipe := "[{\"espece\":\"bouloche\",\"niveau\":3,\"variante\":0}]"
	for champ: String in ["\"texte\"", "12", "[1,2]", "{\"d\":\"5\",\"s\":2973}", "{\"d\":-5,\"s\":2973}",
			"{\"d\":5.5,\"s\":2973}", "{\"d\":5}", "{\"s\":2973}"]:
		var lu := EquipeFantome.lire(("{\"v\":1,\"equipe\":%s,\"boss\":%s}" % [equipe, champ]).to_utf8_buffer(), ids, 30)
		verifier(lu.boss.is_empty() and (lu.equipe as Array).size() == 1, "part %s ignorée, équipe gardée" % champ)
	var enorme := EquipeFantome.lire(("{\"v\":1,\"equipe\":%s,\"boss\":{\"d\":1e300,\"s\":2973}}" % equipe).to_utf8_buffer(), ids, 30)
	verifier_egal(enorme.boss, {"d": EquipeFantome.BOSS_MAX, "s": 2973}, "part énorme bornée")
	var refusee := EquipeFantome.lire("{\"v\":2,\"equipe\":[],\"boss\":{\"d\":5,\"s\":2973}}".to_utf8_buffer(), ids, 30)
	verifier(refusee.boss.is_empty() and (refusee.equipe as Array).is_empty(), "fichier refusé : sa part aussi")
