extends RefCounted

const ICONS := preload("res://assets/open_mine/mine_ui_icons.png")
const SYMBOLS := {
	"copper":0, "vault":1, "acid":2, "crystal":3, "venom_gland":4, "iron_marrow":5,
	"overclock_core":6, "blast_core":7, "talent":8, "jaw":9, "sonar":10, "lock":11,
	"vanguard":12, "resonance":13, "tail":14, "breach":15,
	"close":16, "mid":17, "far":18, "deploy":19, "shield":20, "focus":21, "mouse_left":22, "mouse_right":23
}
static var icons := {}

static func texture(key: String) -> AtlasTexture:
	if not icons.has(key):
		var slot: int = SYMBOLS[key]
		var icon := AtlasTexture.new()
		icon.atlas = ICONS
		icon.region = Rect2(4 + 64 * (slot % 4), 4 + 64 * floori(slot / 4.0), 56, 56)
		icon.filter_clip = true
		icons[key] = icon
	return icons[key]

static func badge(parent: Control, key: String, rect: Rect2) -> TextureRect:
	var image := TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.texture = texture(key)
	image.position = rect.position
	image.size = rect.size
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	parent.add_child(image)
	return image
