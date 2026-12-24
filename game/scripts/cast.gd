class_name Cast
extends RefCounted
## The main cast's looks, matched to the user's turnaround sheets
## (production/qa/reference/characters). Faces are the photo faces made from the
## head sheets (tools/creatures/refmodel/heads.py), clothes the costumes cut from
## the full-length sheets (tools/creatures/refmodel/costumes.py).

const ROWAN := {
	"model": "male", "costume": "rowan", "kit": "peasant", "hair_style": "parted", "skin": 1, "face": 0, "photo_face": "rowan",
	"jacket": Color(0.6, 0.53, 0.42), "sleeves": Color(0.6, 0.53, 0.42), "pants": Color(0.52, 0.45, 0.35),
	"boots": Color(0.27, 0.18, 0.12), "hair": Color(0.5, 0.36, 0.24),
	"accessories": [],
}

const ELARA := {
	"model": "female", "costume": "elara", "kit": "peasant", "hair_style": "long", "skin": 0, "face": 0, "photo_face": "elara",
	"jacket": Color(0.68, 0.61, 0.5), "sleeves": Color(0.68, 0.61, 0.5), "pants": Color(0.24, 0.18, 0.13),
	"boots": Color(0.33, 0.19, 0.12), "hair": Color(0.58, 0.26, 0.12),
	"accessories": [],
}

## A travelling scholar with a staff, who knows what the mark on your hand is.
const ALDRIC := {
	"model": "male", "costume": "aldric", "kit": "peasant", "hair_style": "parted", "skin": 1, "face": 0, "photo_face": "aldric",
	"jacket": Color(0.22, 0.17, 0.14), "pants": Color(0.16, 0.14, 0.12), "boots": Color(0.24, 0.17, 0.12), "hair": Color(0.5, 0.42, 0.37),
	"accessories": [],
}

## The old king's granddaughter, brought up by his falconer.
const MAELIS := {
	"model": "female", "costume": "maelis_caldor", "kit": "peasant", "hair_style": "long", "skin": 0, "face": 0, "photo_face": "maelis_caldor",
	"jacket": Color(0.28, 0.29, 0.16), "pants": Color(0.2, 0.16, 0.13), "boots": Color(0.24, 0.17, 0.12), "hair": Color(0.32, 0.16, 0.11),
	"accessories": [],
}

## Lord of Valcourt, once the old king's marshal, in the iron crown he had made for himself.
const ODRAN := {
	"model": "male", "costume": "odran_valcourt", "kit": "ranger", "hair_style": "buzzed", "skin": 1, "face": 0, "photo_face": "odran_valcourt",
	"jacket": Color(0.3, 0.06, 0.06), "pants": Color(0.16, 0.16, 0.17), "boots": Color(0.2, 0.15, 0.12), "hair": Color(0.4, 0.4, 0.4),
	"accessories": [],
}

## A soldier of Valcourt's guard: the same red and charcoal, no gold. (Armour puts the kettle hat on.)
const GUARD := {
	"model": "male", "costume": "valcourt_guard", "kit": "ranger", "hair_style": "buzzed", "jacket": Color(0.3, 0.06, 0.06),
	"pants": Color(0.16, 0.16, 0.17), "boots": Color(0.2, 0.15, 0.12), "hair": Color(0.25, 0.18, 0.12), "accessories": [],
}

const ALL := {"rowan": ROWAN, "elara": ELARA, "aldric": ALDRIC, "maelis_caldor": MAELIS, "odran_valcourt": ODRAN}
