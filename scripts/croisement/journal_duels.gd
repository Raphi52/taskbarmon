## Archives locales, sans identifiant Steam. La lecture utilise les coups effectivement joués,
## y compris après un changement d'équipe, de règles ou de plafond des ressources.
extends RefCounted

signal ajoute

const Duel := preload("res://scripts/croisement/duel.gd")
const Equipe := preload("res://scripts/croisement/equipe_fantome.gd")
const LIMITE := 5

var entrees: Array[Dictionary] = []


func enregistrer(nom: String, joueur: Array, fantome: Array, seuil: int, resultat: Dictionary, gains: Dictionary) -> void:
	if resultat.get("manches", []).is_empty():
		return
	entrees.push_front({"nom": nom.strip_edges().left(32), "joueur": joueur.duplicate(true),
		"fantome": fantome.duplicate(true), "seuil": seuil, "vainqueur": resultat.vainqueur,
		"pv_max_joueur": resultat.pv_max_joueur, "pv_max_fantome": resultat.pv_max_fantome,
		"manches": resultat.manches.duplicate(true), "gains": gains.duplicate()})
	if entrees.size() > LIMITE:
		entrees.pop_back()
	ajoute.emit()


## Une archive abîmée ne doit ni bloquer la partie ni décaler les indices des combattants.
func restaurer(liste: Variant, especes: Dictionary, ressources: Dictionary) -> void:
	entrees.clear()
	if not liste is Array:
		return
	for d: Variant in liste.slice(0, LIMITE):
		if d is Dictionary:
			var copie: Dictionary = d.duplicate(true)
			if _relire(copie, especes, ressources):
				entrees.append(copie)


static func _entier(n: Variant, minimum := 0) -> bool:
	return (n is int or n is float) and is_finite(n) and n >= minimum and n == int(n)


## Le lecteur JSON rend des flottants, même pour les indices et les niveaux.
static func _relire(d: Dictionary, especes: Dictionary, ressources: Dictionary) -> bool:
	if not d.get("nom") is String or d.nom.length() > 32 or not _entier(d.get("seuil"), 1) \
			or d.get("vainqueur") not in [Duel.VAINQUEUR_JOUEUR, Duel.VAINQUEUR_FANTOME, Duel.EGALITE]:
		return false
	if not d.get("gains") is Dictionary or not d.get("manches") is Array \
			or d.manches.is_empty() or d.manches.size() > Duel.MANCHES_MAX:
		return false
	for id: Variant in d.gains:
		var n: Variant = d.gains[id]
		if not ressources.has(id) or not (n is float or n is int) or not is_finite(n) or n < 0:
			return false
	for camp: String in ["joueur", "fantome"]:
		if not d.get(camp) is Array or d[camp].is_empty() or d[camp].size() > Equipe.TAILLE_EQUIPE:
			return false
		for c: Variant in d[camp]:
			if not c is Dictionary or not especes.has(c.get("espece")) or not _entier(c.get("niveau"), 1) \
					or not _entier(c.get("variante")) or c.variante > Equipe.VARIANTE_MAX:
				return false
			c.niveau = int(c.niveau)
			c.variante = int(c.variante)
		var pv: Variant = d.get("pv_max_" + camp)
		if not _entier(pv, 1):
			return false
		d["pv_max_" + camp] = int(pv)
		for m: Variant in d.manches:
			if not m is Dictionary or not _entier(m.get(camp)) or m[camp] >= d[camp].size() \
					or not _entier(m.get("degats_au_" + camp), 1) or not _entier(m.get("pv_" + camp)) \
					or pv - m["degats_au_" + camp] != m["pv_" + camp]:
				return false
			for cle: String in [camp, "degats_au_" + camp, "pv_" + camp]:
				m[cle] = int(m[cle])
			pv = m["pv_" + camp]
	d.seuil = int(d.seuil)
	return true
