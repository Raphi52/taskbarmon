## Position de la bande calculée à partir de la zone utile de l'écran (scripts/bande.gd).
extends "res://tests/cas_de_test.gd"

const Bande := preload("res://scripts/bande.gd")
const Reglages := preload("res://scripts/interface/reglages.gd")

const ECRAN := Rect2i(0, 0, 1920, 1080)
const UTILE := Rect2i(0, 0, 1920, 1032)
const BARRE := {"hauteur": 48, "dpi": 96, "occupes": [[550, 1600], [0, 150], [1610, 1920]]}


func test_illustrations_limitees_a_la_vue_et_rechargees_au_retour() -> void:
	var cas := preload("res://tests/interface/test_bande_compacte.gd").new()
	cas._monter_neuve()
	cas._vue("aventure")
	verifier(cas.jeu._illustrations.is_empty(), "pas de village chargé en aventure")
	for tour: int in 2:
		cas._vue("village")
		for id: String in ["mine", "ferme", "atelier", "cuisine", "oeuf", "socle"]:
			var fichier := ("caravane/%s" if id in ["oeuf", "socle"] else "village/facade-%s1") % id
			var image := cas.jeu._illustration(id)
			verifier(image != null and image == load("res://assets/%s.png" % fichier), "dessin du village " + id)
		cas._vue("aventure")
		verifier(cas.jeu._illustrations.is_empty(), "images du village relâchées au retour %d" % tour)
		var vue := cas.jeu.affichage
		verifier(vue._image_poste("mine") == load("res://assets/caravane/mine.png"), "image du gisement")
		verifier(vue._image_poste("ferme") == load("res://assets/caravane/ferme.png"), "gisement suivant")
		cas._vue("village")
		verifier(vue._gisement == null, "gisement relâché quand la bande change de vue")
	cas._demonter()


func test_compacte_dans_le_vide_mesure_ou_au_dessus() -> void:
	var r := Reglages.new()
	verifier_egal(Bande.position_compacte(UTILE, ECRAN, BARRE, r, 96), Rect2i(154, 1032, 365, 48), "entre widgets et Démarrer")
	verifier_egal(Bande.position_compacte(UTILE, ECRAN, {}, r, 96), Rect2i(0, 984, 365, 48), "sans Explorer")
	r.largeur = 445
	r.decalage = 1870
	verifier_egal(Bande.position_compacte(UTILE, ECRAN, BARRE, r, 96), Rect2i(1475, 984, 445, 48), "pas de place, bord droit")
	r.vue = "deux"
	verifier_egal(Bande.position_compacte(UTILE, ECRAN, BARRE, r, 96).size, Vector2i(445, 96), "deux rangées")
	r.largeur = 365
	verifier_egal(Bande.position_compacte(UTILE, ECRAN, BARRE, r, 96), Rect2i(181, 984, 365, 96), "aventure sur la barre et village au-dessus")
	r.vue = "village"
	verifier_egal(Bande.position_compacte(UTILE, ECRAN, BARRE, r, 96), Rect2i(181, 1032, 365, 48), "calé avant Démarrer")
	r.au_dessus = true
	verifier_egal(Bande.position_compacte(UTILE, ECRAN, BARRE, r, 96).end.y, UTILE.end.y, "ancrage forcé")


func test_365_pixels_libres_marges_comprises_et_retour_a_la_largeur_normale() -> void:
	var r := Reglages.new()
	for dpi: int in [96, 120, 144, 192]:
		var barre := {"dpi": dpi, "hauteur": 48, "largeur": 1920, "occupes": [[0, 150], [515, 1920]]}
		var marge: int = {96: 4, 120: 5, 144: 6, 192: 8}[dpi]
		for vue: String in ["aventure", "village", "deux"]:
			r.vue = vue
			var h := 96 if vue == "deux" else 48
			verifier_egal(Bande.position_compacte(UTILE, ECRAN, barre, r, dpi),
				Rect2i(150 + marge, 1080 - h, 365 - 2 * marge, h), "%s à %d ppp" % [vue, dpi])
		r.vue = "aventure"
		verifier_egal(r.largeur, 365, "l'ajustement reste local à la fenêtre")
		barre.occupes[1][0] = 515 + 2 * marge
		verifier_egal(Bande.position_compacte(UTILE, ECRAN, barre, r, dpi),
			Rect2i(150 + marge, 1032, 365, 48), "les boutons s'éloignent")


func test_limites_du_placement_automatique_et_choix_manuel() -> void:
	var r := Reglages.new()
	var barre := {"dpi": 96, "hauteur": 48, "occupes": [[0, 150], [478, 1920]]}
	var repli := Rect2i(0, 984, 365, 48)
	verifier_egal(Bande.position_compacte(UTILE, ECRAN, barre, r, 96), Rect2i(154, 1032, 320, 48), "minimum exact")
	barre.occupes[1][0] -= 1
	verifier_egal(Bande.position_compacte(UTILE, ECRAN, barre, r, 96), repli, "un pixel manque")
	barre.occupes[1][0] = 515
	# Mesure de la barre périmée : repli au-dessus, mais à l'échelle de Godot (125 % → 60 px, 365 × 1,25 = 456).
	verifier_egal(Bande.position_compacte(UTILE, ECRAN, barre, r, 120), Rect2i(0, 972, 456, 60), "mesure périmée")
	r.au_dessus = true
	verifier_egal(Bande.position_compacte(UTILE, ECRAN, barre, r, 96), repli, "repli forcé")
	r.au_dessus = false
	r.largeur = 350
	verifier_egal(Bande.position_compacte(UTILE, ECRAN, barre, r, 96), Rect2i(154, 1032, 350, 48), "choix plus petit")
	r.largeur = 360
	verifier_egal(Bande.position_compacte(UTILE, ECRAN, barre, r, 96), Rect2i(0, 984, 360, 48), "choix trop large")
	r.largeur = 365
	verifier_egal(Bande.position_compacte(UTILE, ECRAN, barre, r, 96), repli, "365 choisis à la main")


func test_choix_du_meilleur_espace_puis_du_plus_proche() -> void:
	var r := Reglages.new()
	var barre := {"dpi": 96, "hauteur": 48, "occupes": [[0, 150], [515, 600], [980, 1920]]}
	verifier_egal(Bande.position_compacte(UTILE, ECRAN, barre, r, 96), Rect2i(604, 1032, 365, 48), "365 si possible")
	barre.occupes[2][0] = 965
	verifier_egal(Bande.position_compacte(UTILE, ECRAN, barre, r, 96), Rect2i(154, 1032, 357, 48), "premier espace")
	r.decalage = 650
	verifier_egal(Bande.position_compacte(UTILE, ECRAN, barre, r, 96), Rect2i(604, 1032, 357, 48), "déplacé à droite")


func test_largeur_automatique_ou_manuelle_apres_relance_et_anciens_reglages() -> void:
	var chemin := "user://tests/largeur-%d.cfg" % Time.get_ticks_usec()
	var barre := {"dpi": 96, "hauteur": 48, "occupes": [[0, 150], [515, 1920]]}
	var r := Reglages.new()
	var relus := Reglages.new()
	for manuel: bool in [false, true]:
		if manuel:
			r.largeur = 365
		r.vue = "village"
		verifier(r.enregistrer(chemin), "sauvegarde")
		relus.charger(chemin)
		verifier_egal(Bande.position_compacte(UTILE, ECRAN, barre, relus, 96),
			Rect2i(0, 984, 365, 48) if manuel else Rect2i(154, 1032, 357, 48), "relance, manuel = %s" % manuel)
	var ancien := ConfigFile.new()
	for largeur: int in [365, 480]:
		ancien.set_value("joueur", "largeur", largeur)
		verifier_egal(ancien.save(chemin), OK, "ancien fichier")
		relus.charger(chemin)
		verifier_egal(Bande.position_compacte(UTILE, ECRAN, barre, relus, 96),
			Rect2i(154, 1032, 357, 48) if largeur == 365 else Rect2i(0, 984, 480, 48), "ancienne largeur %d" % largeur)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(chemin))


func test_changement_ecran_barre_ou_dpi() -> void:
	var r := Reglages.new()
	r.decalage = 2500
	var barre := {"dpi": 96, "hauteur": 40, "largeur": 1920, "occupes": [[0, 130], [575, 1920]]}
	verifier_egal(Bande.position_compacte(Rect2i(0, 0, 1920, 1040), ECRAN, barre, r, 96),
		Rect2i(206, 1040, 365, 40), "barre de 40 px")
	for dpi: int in [96, 120, 144, 192]:
		var ecran := Rect2i(2560, 0, 1280, 720)
		var hauteur := dpi >> 1
		var utile := Rect2i(2560, 0, 1280, 720 - hauteur)
		barre = {"dpi": dpi, "hauteur": hauteur, "occupes": [[0, 225], [700, 1280]]}
		var rect := Bande.position_compacte(utile, ecran, barre, r, dpi)
		verifier(ecran.encloses(rect) and rect.end.x < 3260 and rect.position.x > 2785, "dans la portion libre à %d" % dpi)
		verifier_egal(rect.end.y, 720, "bas sur la barre")
		verifier(utile.encloses(Bande.position_compacte(utile, ecran, barre, r, 96 + dpi)), "mesures périmées")
	for utile: Rect2i in [Rect2i(0, 48, 1920, 1032), Rect2i(52, 0, 1868, 1080), ECRAN, Rect2i(0, 0, 290, 40)]:
		verifier(utile.encloses(Bande.position_compacte(utile, ECRAN, BARRE, r, 96)), "repli dans %s" % utile)


func test_barre_en_bas_la_bande_se_pose_juste_au_dessus() -> void:
	# 1920 x 1080, barre des tâches de 48 px en bas : zone utile 1920 x 1032.
	var rect: Rect2i = Bande.calculer_rect_bande(Rect2i(0, 0, 1920, 1032), Rect2i(0, 0, 1920, 1080), 64)
	verifier_egal(rect, Rect2i(0, 968, 1920, 64), "bande collée au-dessus de la barre, toute la largeur")
	verifier_egal(rect.end.y, 1032, "le bas de la bande touche le haut de la barre")


func test_barre_en_haut_la_bande_se_pose_juste_en_dessous() -> void:
	var rect: Rect2i = Bande.calculer_rect_bande(Rect2i(0, 48, 1920, 1032), Rect2i(0, 0, 1920, 1080), 64)
	verifier_egal(rect, Rect2i(0, 48, 1920, 64), "bande collée sous la barre du haut")


func test_barre_a_gauche_la_bande_suit_la_zone_utile_en_bas() -> void:
	var rect: Rect2i = Bande.calculer_rect_bande(Rect2i(62, 0, 1858, 1080), Rect2i(0, 0, 1920, 1080), 64)
	verifier_egal(rect, Rect2i(62, 1016, 1858, 64), "bande en bas, sur la largeur de la zone utile seulement")


func test_barre_masquee_la_bande_va_au_bas_de_l_ecran() -> void:
	var rect: Rect2i = Bande.calculer_rect_bande(Rect2i(0, 0, 1920, 1080), Rect2i(0, 0, 1920, 1080), 64)
	verifier_egal(rect, Rect2i(0, 1016, 1920, 64), "bande au bas de l'écran")


func test_ecran_principal_decale_dans_le_bureau_virtuel() -> void:
	# Écran principal à droite d'un autre écran : Godot le place en x = 2560.
	var rect: Rect2i = Bande.calculer_rect_bande(Rect2i(2560, 0, 3840, 2088), Rect2i(2560, 0, 3840, 2160), 64)
	verifier_egal(rect, Rect2i(2560, 2024, 3840, 64), "bande sur l'écran principal, pas à l'origine")


func test_zone_utile_plus_basse_que_la_bande() -> void:
	var rect: Rect2i = Bande.calculer_rect_bande(Rect2i(0, 0, 800, 40), Rect2i(0, 0, 800, 88), 64)
	verifier_egal(rect, Rect2i(0, 0, 800, 40), "la bande ne déborde pas de la zone utile")


func test_hauteur_suit_l_echelle_windows_150_et_200_pour_cent() -> void:
	verifier_egal(Bande.hauteur_ligne(96), 48, "100 %")
	verifier_egal(Bande.hauteur_ligne(144), 72, "150 %")
	verifier_egal(Bande.hauteur_ligne(192), 96, "200 %")
	verifier_egal(Bande.hauteur_ligne(72), 48, "jamais sous 48 px")
	var r := Reglages.new()
	var ecran := Rect2i(0, 0, 3840, 2160)
	# Barre Windows à 200 % : 96 px de haut, la bande la remplit au lieu de rester à 48 px.
	var barre := {"dpi": 192, "hauteur": 96, "largeur": 3840, "occupes": [[0, 300], [1100, 3840]]}
	var utile := Rect2i(0, 0, 3840, 2064)
	var rect := Bande.position_compacte(utile, ecran, barre, r, 192)
	verifier_egal(rect.size.y, 96, "pleine hauteur de la barre à 200 %")
	verifier_egal(rect.end.y, 2160, "posée dans la barre")
	verifier_egal(rect.size.x, 730, "largeur choisie à l'échelle : 365 × 2")
	# 150 % : barre de 72 px.
	barre = {"dpi": 144, "hauteur": 72, "largeur": 3840, "occupes": [[0, 300], [1100, 3840]]}
	utile = Rect2i(0, 0, 3840, 2088)
	rect = Bande.position_compacte(utile, ecran, barre, r, 144)
	verifier_egal(rect.size, Vector2i(548, 72), "150 %")
	verifier_egal(r.largeur, 365, "la préférence reste en pixels logiques")


func test_ecart_entre_l_echelle_reelle_et_celle_de_godot() -> void:
	verifier_egal(Bande.dpi_sonde({"dpi_principal": 96}), 96, "lu dans la sonde")
	verifier_egal(Bande.dpi_sonde({"barre": {"dpi": 144}}), 144, "repli sur la barre")
	verifier_egal(Bande.dpi_sonde({}), 0, "sonde muette")
	verifier_egal(Bande.dpi_sonde({"dpi_principal": 5}), 0, "valeur absurde ignorée")
	verifier(Bande.echelle_decalee({"dpi_principal": 96}, 192), "PC à 100 %, Godot figé à 200 % (retour de RDP)")
	verifier(not Bande.echelle_decalee({"dpi_principal": 192}, 192), "même échelle")
	verifier(not Bande.echelle_decalee({}, 192), "sans mesure, aucun décalage supposé")
