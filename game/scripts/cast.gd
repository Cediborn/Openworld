class_name Cast
extends RefCounted
## The main cast's looks, matched to the user's turnaround sheets
## (production/qa/reference/characters). Faces are the photo faces made from the
## head sheets (tools/creatures/refmodel/faces.py); clothes use the modular kit
## plus the vest, bodice, skirt, belt and shoulder bag in ExplorerBody.

const ROWAN := {
	"model": "male", "kit": "peasant", "hair_style": "parted", "skin": 1, "face": 0, "photo_face": "rowan",
	"jacket": Color(0.6, 0.53, 0.42), "sleeves": Color(0.6, 0.53, 0.42), "pants": Color(0.52, 0.45, 0.35),
	"boots": Color(0.27, 0.18, 0.12), "hair": Color(0.5, 0.36, 0.24), "vest_color": Color(0.3, 0.17, 0.1),
	"accessories": ["vest", "belt"],
}

const ELARA := {
	"model": "female", "kit": "peasant", "hair_style": "long", "skin": 0, "face": 0, "photo_face": "elara",
	"jacket": Color(0.68, 0.61, 0.5), "sleeves": Color(0.68, 0.61, 0.5), "pants": Color(0.24, 0.18, 0.13),
	"boots": Color(0.33, 0.19, 0.12), "hair": Color(0.58, 0.26, 0.12), "vest_color": Color(0.17, 0.25, 0.15),
	"skirt_color": Color(0.36, 0.25, 0.18), "braid_tie": Color(0.35, 0.25, 0.12),
	"accessories": ["bodice", "skirt", "belt", "shoulder_bag", "braid"],
}
