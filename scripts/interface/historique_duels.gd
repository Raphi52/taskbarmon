## Relecture locale. Seules les données des manches enregistrées font avancer les jauges.
## En tête de la liste, le boss de la semaine entre amis (scripts/croisement/boss_semaine.gd) : ses points de vie, les
## dégâts de chacun et les paliers déjà crédités. Montré à la place du duel quand il est choisi, ou s'il n'y a aucun duel.
extends Control

signal retour

const Partie := preload("res://scripts/jeu/partie.gd")
const Portrait := preload("res://scripts/jeu/creature_jeu.gd")
const Style := preload("res://scripts/interface/style.gd")
const Langues := preload("res://scripts/interface/langues.gd")
const Pose := preload("res://scripts/interface/pose.gd")
const Village := preload("res://scripts/interface/village.gd")
const DUREE := 0.85
const ISSUES := {"joueur": "CROISEMENT_VICTOIRE", "fantome": "CROISEMENT_DEFAITE", "egalite": "CROISEMENT_EGALITE"}
## Lignes de la liste : le boss de la semaine, puis les derniers duels.
const HAUT_LIGNE := 66
const PAS_LIGNE := 73
const PARTS_MONTREES := 5
const PALIERS_MONTRES := 4

var partie: Partie
var lignes: Array[Button] = []
var camps := {}
var manche := 0
var duel := {}
var lecture: Button
var precedent: Button
var suivant: Button
var fermer: Button
var _titre: Label
var _vide: Label
var _scene := Control.new()
var _issue: Label
var _compteur: Label
var _butin: Label
var _temps := 0.0
var _frappe: Tween
var ligne_boss: Button
## Vrai quand le joueur a choisi le boss : un duel qui arrive ne le remplace pas. Montré faute de duel, il cède la place.
var _boss_choisi := false
var _vue_boss := Control.new()
var _boss_titre: Label
var _boss_portrait: Portrait
var _boss_aide: Label
var _boss_fin: Label
var _boss_pv: Label
var _boss_jauge := ProgressBar.new()
var _boss_parts_titre: Label
var _boss_parts: Label
var _boss_paliers: Array[Label] = []


func _init(p: Partie) -> void:
	partie = p
	set_process(false)
	fermer = Pose.bouton(self, Rect2(24, 18, 123, 43), retour.emit, 15)
	_titre = Pose.texte(self, Rect2(147, 16, 212, 47), 19, Style.OR)
	ligne_boss = _ligne(0, _choisir_boss.bind(true))
	for i: int in Partie.JournalDuels.LIMITE:
		lignes.append(_ligne(i + 1, _choisir.bind(i)))
	_vide = Pose.texte(self, Rect2(24, 75 + PAS_LIGNE, 324, 110), 18, Style.CREME)
	_vide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_vide.add_theme_stylebox_override("normal", Style.cuir())
	_poser_boss()
	add_child(_scene)
	_scene.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_scene.mouse_filter = MOUSE_FILTER_IGNORE
	_issue = Pose.texte(_scene, Rect2(469, 11, 590, 54), 23, Style.CREME)
	_issue.add_theme_stylebox_override("normal", Style.capsule())
	_camp("joueur", 567)
	_camp("fantome", 964)
	var vs := Pose.texte(_scene, Rect2(724, 193, 84, 56), 24, Style.CONTOUR)
	vs.add_theme_stylebox_override("normal", Style.dore())
	vs.text = Langues.texte("CROISEMENT_VS")
	_butin = Pose.texte(_scene, Rect2(391, 388, 750, 49), 17, Style.CONTOUR)
	_butin.add_theme_stylebox_override("normal", Style.dore())
	_compteur = Pose.texte(_scene, Rect2(405, 459, 225, 48), 19, Style.OR)
	precedent = Pose.bouton(_scene, Rect2(650, 457, 72, 51), _pas.bind(-1), 23)
	precedent.text = "←"
	lecture = Pose.bouton(_scene, Rect2(734, 457, 262, 51), _lire, 19, Style.OR)
	suivant = Pose.bouton(_scene, Rect2(1008, 457, 72, 51), _pas.bind(1), 23)
	suivant.text = "→"
	partie.duels.ajoute.connect(_ajout)
	partie.boss_semaine.modifie.connect(_sur_boss)


func _draw() -> void:
	draw_style_box(Style.cuir(), Rect2(10, 7, 352, 524))
	if _scene.visible or _vue_boss.visible:
		draw_style_box(Style.cuir(), Rect2(374, 371, 785, 160))


func _ligne(rang: int, rappel: Callable) -> Button:
	var b := Pose.bouton(self, Rect2(24, 75 + rang * PAS_LIGNE, 324, HAUT_LIGNE), rappel, 17)
	b.toggle_mode = true
	for etat: String in ["normal", "pressed", "hover", "hover_pressed"]:
		b.get_theme_stylebox(etat).content_margin_left = 82
	_portrait(b, Vector2(49, 61), 1.35)
	return b


## La vue du boss occupe la place du duel : portrait sur son socle, points de vie, dégâts de chacun, paliers.
func _poser_boss() -> void:
	add_child(_vue_boss)
	_vue_boss.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_vue_boss.mouse_filter = MOUSE_FILTER_IGNORE
	_vue_boss.hide()
	_boss_titre = Pose.texte(_vue_boss, Rect2(469, 11, 590, 54), 23, Style.CREME)
	_boss_titre.add_theme_stylebox_override("normal", Style.capsule())
	_boss_aide = Pose.texte(_vue_boss, Rect2(386, 72, 356, 80), 14, Style.CREME, false)
	_boss_aide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var fond: StyleBoxTexture = Style.cuir().duplicate()
	fond.content_margin_left = 14
	fond.content_margin_right = 14
	_boss_aide.add_theme_stylebox_override("normal", fond)
	Pose.image(_vue_boss, Rect2(438, 274, 258, 69), Style.illustration("socle"))
	_boss_portrait = _portrait(_vue_boss, Vector2(567, 309), 4.1)
	_boss_fin = Pose.texte(_vue_boss, Rect2(412, 322, 310, 39), 17, Style.CONTOUR)
	_boss_fin.add_theme_stylebox_override("normal", Style.dore())
	_boss_pv = Pose.texte(_vue_boss, Rect2(750, 76, 392, 38), 18, Style.CREME)
	_boss_pv.add_theme_stylebox_override("normal", Style.cuir())
	Village.jauge(_boss_jauge)
	_boss_jauge.position = Vector2(762, 116)
	_boss_jauge.size = Vector2(368, 15)
	_vue_boss.add_child(_boss_jauge)
	_boss_parts_titre = Pose.texte(_vue_boss, Rect2(750, 138, 392, 36), 17, Style.CREME)
	_boss_parts_titre.add_theme_stylebox_override("normal", Style.capsule())
	_boss_parts = Pose.texte(_vue_boss, Rect2(750, 174, 392, 172), 16, Style.CREME)
	_boss_parts.add_theme_stylebox_override("normal", Style.cuir())
	for i: int in PALIERS_MONTRES:
		var palier := Pose.texte(_vue_boss, Rect2(388 + i * 192, 382, 182, 138), 15, Style.CREME)
		palier.clip_text = true
		_boss_paliers.append(palier)


func _portrait(parent: Control, pied: Vector2, taille: float) -> Portrait:
	var v := Portrait.new()
	v.process_mode = PROCESS_MODE_DISABLED
	v.sauvage = true
	v.position = pied
	v.scale = Vector2.ONE * taille
	parent.add_child(v)
	return v


func _camp(id: String, x: int) -> void:
	var nom := Pose.texte(_scene, Rect2(x - 160, 76, 320, 38), 18, Style.CREME)
	nom.add_theme_stylebox_override("normal", Style.cuir())
	var vie := ProgressBar.new()
	Village.jauge(vie)
	vie.position = Vector2(x - 148, 116)
	vie.size = Vector2(296, 15)
	_scene.add_child(vie)
	Pose.image(_scene, Rect2(x - 129, 274, 258, 69), Style.illustration("socle"))
	var v := _portrait(_scene, Vector2(x, 309), 4.1)
	var degats := Pose.texte(_scene, Rect2(x + 76, 158, 66, 42), 21, Style.CREME)
	degats.add_theme_stylebox_override("normal", Style.boite(Style.ROSE, Style.CONTOUR, 2, 16, 0, 0))
	var mon := Pose.texte(_scene, Rect2(x - 155, 322, 310, 39), 17, Style.CONTOUR)
	mon.add_theme_stylebox_override("normal", Style.dore())
	camps[id] = {"nom": nom, "vie": vie, "portrait": v, "degats": degats, "mon": mon, "x": x}


func _habiller(v: Portrait, membre: Dictionary, seuil: int) -> void:
	var fiche: Dictionary = partie.especes[membre.espece]
	var taille := v.scale
	v.configurer(fiche, {"stade": 2 if membre.niveau >= seuil else 1, "variante": membre.variante},
		partie.decalage_teinte(fiche, membre.variante), false)
	v.scale = taille


func ouvrir() -> void:
	show()
	fermer.text = Langues.texte("CARNET_RETOUR")
	_titre.text = Langues.texte("DUELS_TITRE")
	_vide.text = Langues.texte("DUELS_VIDE")
	precedent.tooltip_text = Langues.texte("DUELS_AVANT")
	suivant.tooltip_text = Langues.texte("DUELS_APRES")
	ligne_boss.tooltip_text = Langues.texte("BOSS_SEMAINE_AIDE")
	_boss_choisi = false
	_vide.visible = partie.duels.entrees.is_empty()
	if not _vide.visible:
		_choisir(0)
		lecture.grab_focus()
	else:
		_choisir_boss()
		fermer.grab_focus()
	queue_redraw()


func _ajout() -> void:
	if not visible:
		return
	_vide.visible = partie.duels.entrees.is_empty()
	if _vue_boss.visible and _boss_choisi:
		_choisir_boss(true)
		return
	if duel.is_empty() or not partie.duels.entrees.any(func(d: Dictionary) -> bool: return is_same(d, duel)):
		ouvrir()
	else:
		_liste()


## Le boss a changé (coup d'un passage, part d'un ami, palier crédité) : sa ligne et sa vue suivent sans clic.
func _sur_boss() -> void:
	if not visible:
		return
	_liste()
	if _vue_boss.visible:
		_montrer_boss()


func _liste() -> void:
	var boss := partie.boss_semaine
	ligne_boss.set_pressed_no_signal(_vue_boss.visible)
	ligne_boss.text = "%s\n%s" % [Langues.texte("BOSS_SEMAINE_TITRE"),
		Langues.texte("BOSS_SEMAINE_LIGNE", [floori(boss.total() * 100.0 / boss.pv_max)])]
	ligne_boss.clip_text = true
	_habiller_boss(ligne_boss.get_child(0))
	for i: int in lignes.size():
		var b := lignes[i]
		b.visible = i < partie.duels.entrees.size()
		if b.visible:
			var d := partie.duels.entrees[i]
			b.set_pressed_no_signal(is_same(duel, d))
			b.text = "%s\n%s" % [d.nom, Langues.texte(ISSUES[d.vainqueur])]
			b.clip_text = true
			b.tooltip_text = d.nom
			_habiller(b.get_child(0), d.fantome[d.manches[0].fantome], d.seuil)


func _choisir(index: int) -> void:
	set_process(false)
	_boss_choisi = false
	duel = partie.duels.entrees[index]
	_vue_boss.hide()
	_scene.show()
	queue_redraw()
	_liste()
	var gains: PackedStringArray = [Langues.texte("DUELS_GAINS")]
	for id: String in duel.gains:
		gains.append("+%s %s" % [str(duel.gains[id]).trim_suffix(".0"), Langues.ressource(id)])
	_butin.text = "   ·   ".join(gains)
	Pose.ajuster(_butin, 17)
	_montrer(0)


func _choisir_boss(par_le_joueur := false) -> void:
	_boss_choisi = _boss_choisi or par_le_joueur
	set_process(false)
	duel = {}
	_scene.hide()
	_vue_boss.show()
	queue_redraw()
	partie.boss_semaine.actualiser()
	_liste()
	_montrer_boss()


func _habiller_boss(v: Portrait) -> void:
	var espece := partie.boss_semaine.boss()
	v.visible = partie.especes.has(espece)
	if v.visible:
		_habiller(v, {"espece": espece, "niveau": 1, "variante": 0}, 1)


func _montrer_boss() -> void:
	var boss := partie.boss_semaine
	var espece := boss.boss()
	var nom := Langues.nom_espece(partie.especes[espece], 2) if partie.especes.has(espece) else ""
	_boss_titre.text = "%s   ·   %s" % [Langues.texte("BOSS_SEMAINE_TITRE"), nom] if nom != "" \
		else Langues.texte("BOSS_SEMAINE_TITRE")
	Pose.ajuster(_boss_titre, 23)
	_boss_aide.text = Langues.texte("BOSS_SEMAINE_AIDE")
	_habiller_boss(_boss_portrait)
	_boss_fin.text = Langues.texte("BOSS_SEMAINE_FIN", [_duree(boss.secondes_restantes())])
	Pose.ajuster(_boss_fin, 17)
	_boss_pv.text = Langues.texte("BOSS_SEMAINE_PV", [boss.restants(), boss.pv_max])
	Pose.ajuster(_boss_pv, 18)
	_boss_jauge.max_value = boss.pv_max
	_boss_jauge.value = boss.restants()
	_boss_parts_titre.text = Langues.texte("BOSS_SEMAINE_PARTS")
	Pose.ajuster(_boss_parts_titre, 17)
	var classement := boss.classement()
	var montres: Array[Dictionary] = classement.slice(0, PARTS_MONTREES)
	if not montres.any(func(l: Dictionary) -> bool: return l.moi):
		montres = classement.slice(0, PARTS_MONTREES - 1)
		montres.append(classement.filter(func(l: Dictionary) -> bool: return l.moi)[0])
	var textes := PackedStringArray()
	for ligne: Dictionary in montres:
		textes.append("%s   ·   %d" % [Langues.texte("CROISEMENT_TOI") if ligne.moi else str(ligne.nom), ligne.degats])
	if classement.size() > montres.size():
		textes.append(Langues.texte("BOSS_SEMAINE_AUTRES", [classement.size() - montres.size()]))
	_boss_parts.text = "\n".join(textes)
	Pose.ajuster(_boss_parts, 16)
	for i: int in _boss_paliers.size():
		var etiquette := _boss_paliers[i]
		etiquette.visible = i < boss.paliers.size()
		if not etiquette.visible:
			continue
		var palier: Dictionary = boss.paliers[i]
		var gains := PackedStringArray([Langues.texte("BOSS_SEMAINE_PALIER", [palier.pourcent])])
		for id: String in palier.gains:
			gains.append("+%s %s" % [str(palier.gains[id]).trim_suffix(".0"), Langues.ressource(id)])
		etiquette.text = "\n".join(gains)
		var atteint: bool = boss.donnes.has(int(palier.pourcent))
		etiquette.add_theme_stylebox_override("normal", Style.dore() if atteint else Style.cuir())
		etiquette.add_theme_color_override("font_color", Style.CONTOUR if atteint else Style.CREME)
		# Tient en largeur (Pose.ajuster) et en hauteur : un palier peut donner jusqu'à cinq ressources.
		_ajuster_dans(etiquette, mini(15, floori(112.0 / (gains.size() * 1.35))))


## Comme Pose.ajuster, en laissant au texte la marge du cadre de chaque côté.
static func _ajuster_dans(l: Label, taille: int, marge := 12.0) -> void:
	var largeur := l.get_theme_font("font").get_multiline_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
	l.add_theme_font_size_override("font_size", mini(taille, floori(taille * (l.size.x - 2.0 * marge) / maxf(1.0, largeur))))


## « 2 j 5 h » jusqu'au prochain boss, ou heures et minutes le dernier jour.
static func _duree(secondes: int) -> String:
	if secondes >= 86400:
		return Langues.texte("BOSS_SEMAINE_JOURS", [floori(secondes / 86400.0), floori((secondes % 86400) / 3600.0)])
	return Langues.duree(maxi(60, secondes - secondes % 60))


func _lire() -> void:
	_temps = 0.0
	set_process(not is_processing())
	_montrer(0 if manche == duel.manches.size() else manche)


func _pas(sens: int) -> void:
	set_process(false)
	_montrer(clampi(manche + sens, 0, duel.manches.size()))


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not is_processing():
		return
	_temps += delta
	if _temps >= DUREE:
		_temps = 0.0
		_montrer(manche + 1)
		_frappe = create_tween()
		_frappe.tween_method(_animer_coup, 0.0, 1.0, 0.32)


## Le coup appartient aux deux portraits de la manche affichée, même pour le dernier K.-O.
func _animer_coup(t: float) -> void:
	var choc := sin(PI * t)
	for id: String in camps:
		var vue: Dictionary = camps[id]
		vue.portrait.position = Vector2(vue.x + (28 if id == "joueur" else -28) * choc, 309 - 13 * choc)


func _montrer(numero: int) -> void:
	if _frappe != null:
		_frappe.kill()
	manche = numero
	var fin: bool = manche == duel.manches.size()
	if fin:
		set_process(false)
	var m: Dictionary = duel.manches[maxi(0, manche - 1)]
	for id: String in camps:
		var vue: Dictionary = camps[id]
		var c: Dictionary = duel[id][m[id]]
		var equipe := Langues.texte("CROISEMENT_TOI") if id == "joueur" else str(duel.nom)
		var total: int = duel["pv_max_" + id]
		var pv: int = total if manche == 0 else m["pv_" + id]
		vue.nom.text = "%s   ·   %d/%d" % [equipe, pv, total]
		Pose.ajuster(vue.nom, 18)
		vue.vie.max_value = total
		vue.vie.value = pv
		vue.portrait.position = Vector2(vue.x, 309)
		_habiller(vue.portrait, c, duel.seuil)
		vue.mon.text = "%s   ·   %s" % [Langues.nom_espece(partie.especes[c.espece], vue.portrait.stade),
			Langues.texte("FICHE_NIVEAU", [c.niveau])]
		vue.degats.visible = manche > 0
		vue.degats.text = "−%d" % m["degats_au_" + id]
	_issue.text = Langues.texte(ISSUES[duel.vainqueur]) if fin or manche == 0 else Langues.texte("DUELS_TITRE")
	_compteur.text = Langues.texte("DUELS_MANCHE", [manche, duel.manches.size()])
	lecture.text = Langues.texte("DUELS_PAUSE" if is_processing() else
		("DUELS_REVOIR" if manche == 0 or fin else "DUELS_REPRENDRE"))
	Style.desactiver(precedent, manche == 0)
	Style.desactiver(suivant, fin)
