## Carillon du village. Le premier événement audible fabrique son motif une fois,
## sans fichier audio externe ni synthèse continue quand la bande est au repos.
extends AudioStreamPlayer

const FREQUENCE := 22050
const MOTIFS := {
	"activation": [659.26, 880.0],
	"naissance": [523.25, 659.26, 783.99, 1046.50],
	"capture": [783.99, 659.26, 987.77],
	"evolution": [587.33, 880.0, 1174.66],
}

var actif := false
var _sons: Dictionary[String, AudioStreamWAV] = {}


func regler(audible: bool, confirmer := false) -> void:
	actif = audible
	if not actif:
		stop()
	elif confirmer:
		jouer("activation")


func arrivee(_mon: Dictionary, origine: String) -> void:
	if origine in ["eclosion", "reproduction", "combinaison"]:
		jouer("naissance")
	elif origine in ["boss", "capture", "rare"]:
		jouer("capture")


func jouer(motif: String) -> void:
	if not actif:
		return
	if not _sons.has(motif):
		_sons[motif] = _carillon(MOTIFS[motif])
	stream = _sons[motif]
	play()


static func _carillon(notes: Array) -> AudioStreamWAV:
	var duree := roundi(FREQUENCE * 0.32)
	var pas := roundi(FREQUENCE * 0.105)
	var piste := PackedFloat32Array()
	piste.resize(duree + pas * (notes.size() - 1))
	for i: int in notes.size():
		var phase: float = TAU * notes[i] / FREQUENCE
		for j: int in duree:
			var t := float(j) / duree
			var enveloppe := minf(1, t * 50) * pow(1 - t, 3)
			piste[i * pas + j] += enveloppe * (sin(phase * j) + 0.18 * sin(phase * 2.01 * j))
	var donnees := PackedByteArray()
	donnees.resize(piste.size() * 2)
	for i: int in piste.size():
		donnees.encode_s16(2 * i, roundi(piste[i] * 6400))
	var son := AudioStreamWAV.new()
	son.format = AudioStreamWAV.FORMAT_16_BITS
	son.mix_rate = FREQUENCE
	son.data = donnees
	return son
