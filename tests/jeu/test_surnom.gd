## Le petit nom d'un Mon : gardé avec la partie, montré partout au joueur, jamais envoyé aux amis.
extends "res://tests/cas_de_test.gd"

const Partie := preload("res://scripts/jeu/partie.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const FicheMon := preload("res://scripts/interface/fiche_mon.gd")
const Panneau := preload("res://scripts/interface/panneau.gd")
const Souris := preload("res://tests/interface/test_village.gd")
const EquipeFantome := preload("res://scripts/croisement/equipe_fantome.gd")


func _partie() -> Partie:
	Langues.choisir("fr")
	var p := Partie.new()
	p.hasard.seed = 5
	p.nouvelle()
	return p


func test_texte_nettoye_et_borne() -> void:
	var cas := {"  Rex  ": "Rex", "Petit   Rex": "Petit Rex", "a\nb\tc": "abc", "   ": "", "\u202eRex\u200b": "Rex",
		"ABCDEFGHIJKLMNOP": "ABCDEFGHIJKL", "Élodie 小熊": "Élodie 小熊"}
	for saisi: String in cas:
		verifier_egal(Partie.surnom_propre(saisi), cas[saisi], var_to_str(saisi))
	for autre: Variant in [null, 12, {}, []]:
		verifier_egal(Partie.surnom_propre(autre), "", "valeur étrangère " + str(autre))


func test_garde_avec_la_partie_et_retire_si_vide() -> void:
	var p := _partie()
	var mon: Dictionary = p.creatures[0]
	verifier(p.surnommer(mon.uid, " Rex "), "nom donné")
	verifier(not p.surnommer(mon.uid, "Rex"), "le même nom ne change rien")
	verifier(not p.surnommer(99999, "Rex"), "Mon inconnu")
	var relue := Partie.new()
	relue.depuis_dict(JSON.parse_string(JSON.stringify(p.vers_dict())))
	verifier_egal(relue.trouver(mon.uid).get("surnom"), "Rex", "relu depuis le JSON")
	verifier(relue.surnommer(mon.uid, "  "), "vidé")
	verifier(not relue.vers_dict().creatures[0].has("surnom"), "plus aucune trace")
	var abimee: Dictionary = p.vers_dict()
	abimee.creatures[0].surnom = 42
	relue.depuis_dict(abimee)
	verifier(not relue.creatures[0].has("surnom"), "une valeur abîmée est ignorée")
	verifier_egal(relue.creatures.size(), p.creatures.size(), "le Mon reste")


func test_jamais_envoye_aux_amis() -> void:
	var p := _partie()
	for c: Dictionary in p.creatures:
		p.surnommer(c.uid, "SECRET")
	var octets := EquipeFantome.vers_octets(EquipeFantome.resumer(p.steam.parees(p.creatures)))
	verifier(octets.size() > 20 and not octets.get_string_from_utf8().contains("SECRET"), "fichier partagé sans petit nom")
	verifier(not EquipeFantome.vers_octets(p.creatures).get_string_from_utf8().contains("SECRET"), "même sans résumé")


func test_le_combinateur_garde_un_nom_donne() -> void:
	for meilleur_nomme: bool in [true, false]:
		var p := _partie()
		var uids: Array[int] = []
		for niveau: int in [2, 9, 3]:
			var c := p.ajouter_creature("bouloche", niveau, 0, "eclosion")
			p.deplacer(c.uid, Partie.Village.RESERVE)
			uids.append(c.uid)
		p.surnommer(uids[0], "Un")
		if meilleur_nomme:
			p.surnommer(uids[1], "Deux")
		p.aventuriers.clear()
		for uid: int in uids:
			p.trouver(uid).poste = ""
		var sorti := p.combiner(uids)
		verifier_egal([sorti.get("niveau"), sorti.get("surnom")], [9, "Deux" if meilleur_nomme else "Un"],
			"nom du meilleur, sinon le seul donné")


func test_champ_de_la_fiche() -> void:
	var p := _partie()
	p.ajouter_creature("bouloche", 1, 0, "eclosion")
	var arbre := Engine.get_main_loop() as SceneTree
	var fiche := FicheMon.new(p)
	arbre.root.add_child(fiche)
	fiche.montrer()
	fiche.montrer_propriete()
	var vue := fiche.detaillee
	var mon := p.trouver(fiche.uid)
	var espece := Langues.nom_espece(p.especes[mon.espece])
	var enregistrements := [0]
	fiche.modification.connect(func() -> void: enregistrements[0] += 1)
	verifier(vue.renommer.is_visible_in_tree() and not vue.surnom.visible, "un crayon, pas de champ ouvert")
	verifier(vue.renommer.get_rect().position.x >= vue.nom.get_rect().end.x \
		and vue.renommer.get_rect().end.x <= vue.niveau.position.x, "le crayon tient entre le nom et le niveau")
	vue.renommer.pressed.emit()
	verifier(vue.surnom.visible and vue.surnom.has_focus() and not vue.nom.visible, "le champ remplace le nom et prend le clavier")
	verifier_egal([vue.surnom.placeholder_text, vue.surnom.max_length], [espece, Partie.SURNOM_MAX], "espèce en repère")
	vue.surnom.text = "Rex"
	fiche.rafraichir()
	verifier_egal([vue.surnom.text, vue.surnom.visible], ["Rex", true], "un rafraîchissement garde la saisie")
	vue.surnom.text_submitted.emit("Rex")
	verifier_egal([mon.get("surnom"), enregistrements[0], vue.surnom.visible], ["Rex", 1, false], "Entrée garde une fois")
	verifier(vue.renommer.has_focus(), "le clavier revient au crayon")
	verifier(vue.nom.text.begins_with("Rex #%d" % mon.uid), "titre " + vue.nom.text)
	var ligne: Button = fiche._boutons[mon.uid]
	verifier(ligne.text.begins_with("Rex #") and ligne.tooltip_text.contains(espece), "liste, et espèce au survol")
	# Échap abandonne, un clic ailleurs garde.
	vue.renommer.pressed.emit()
	vue.surnom.text = "Autre"
	var echap := InputEventKey.new()
	echap.keycode = KEY_ESCAPE
	echap.pressed = true
	vue.surnom.gui_input.emit(echap)
	verifier_egal([mon.surnom, vue.surnom.visible], ["Rex", false], "Échap ne change rien")
	vue.renommer.pressed.emit()
	vue.surnom.text = "Max"
	vue.surnom.release_focus()
	verifier_egal([mon.surnom, enregistrements[0]], ["Max", 2], "un clic ailleurs garde")
	vue.renommer.pressed.emit()
	vue.surnom.text = "Bob"
	var autre: int = p.creatures[1].uid
	fiche.choisir(autre)
	verifier(not p.trouver(autre).has("surnom"), "changer de Mon ne nomme pas le voisin")
	verifier_egal(mon.surnom, "Bob", "le Mon nommé reçoit son nom")
	verifier(vue.nom.visible and vue.nom.text.ends_with("#%d" % autre), "la fiche montre le voisin")
	fiche.free()


## Retour arrière et Échap ferment d'habitude la fiche : dans le champ, ils servent à écrire.
func test_les_touches_du_champ_ne_ferment_pas_la_fiche() -> void:
	var cas := Souris.new()
	cas._monter()
	cas.panneau.ouvrir_fiche(cas.p.creatures[0].uid)
	cas.panneau.fiche_mon.montrer_propriete()
	var vue := cas.panneau.fiche_mon.detaillee
	vue.renommer.pressed.emit()
	for touche: Array in [[KEY_R, 82], [KEY_X, 120], [KEY_BACKSPACE, 0], [KEY_BACKSPACE, 0], [KEY_BACKSPACE, 0],
			[KEY_B, 66], [KEY_ENTER, 0], [KEY_ENTER, 0], [KEY_BACKSPACE, 0], [KEY_ESCAPE, 0]]:
		if touche[0] == KEY_ESCAPE:
			verifier_egal(vue.surnom.text, "", "champ rouvert au clavier et vidé")
		var evt := InputEventKey.new()
		evt.keycode = touche[0]
		evt.unicode = touche[1]
		evt.pressed = true
		vue.get_viewport().push_input(evt)
		evt = evt.duplicate()
		evt.pressed = false
		vue.get_viewport().push_input(evt)
	verifier_egal(cas.p.creatures[0].get("surnom"), "B", "écrit au clavier, Échap garde l'ancien")
	verifier(vue.is_visible_in_tree() and not vue.surnom.visible, "la fiche reste ouverte")
	cas._demonter()


func test_un_nom_tres_large_reste_dans_son_cadre() -> void:
	var langue := TranslationServer.get_locale()
	Langues.choisir("fr")
	var cas := Souris.new()
	cas._monter()
	for c: Dictionary in cas.p.creatures:
		cas.p.surnommer(c.uid, "W".repeat(Partie.SURNOM_MAX))
	var panneau := cas.panneau
	panneau.montrer_onglet(Panneau.Onglet.EQUIPE)
	var equipe := panneau.mon_equipe
	var vues: Array[Control] = [equipe._textes.nom0, equipe._textes.identite, equipe._boutons.composer]
	panneau.montrer_onglet(Panneau.Onglet.EXPEDITION)
	vues.append(panneau.expedition._textes.nom0)
	panneau.ouvrir_fiche(cas.p.creatures[0].uid)
	panneau.fiche_mon.montrer_propriete()
	vues.append(panneau.fiche_mon.detaillee.nom)
	vues.append(panneau.fiche_mon._boutons[cas.p.creatures[0].uid])
	for vue: Control in vues:
		verifier(str(vue.get("text")).contains("WWW"), "%s montre le nom : %s" % [vue.name, vue.get("text")])
		var parent := (vue.get_parent() as Control).size.x if vue.get_parent() is Control else 1200.0
		verifier(vue.get_combined_minimum_size().x <= vue.size.x and vue.position.x + vue.size.x <= parent + 1,
			"%s reste dans son cadre : %s sur %s" % [vue.name, vue.size, parent])
		verifier(vue.get_theme_font_size("font_size") >= 11, "%s se lit encore" % vue.name)
	cas._demonter()
	TranslationServer.set_locale(langue)
