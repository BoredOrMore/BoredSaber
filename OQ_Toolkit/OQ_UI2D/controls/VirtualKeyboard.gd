extends Panel
class_name VirtualKeyboard


@onready var _reference_button := $ReferenceButton as Button
@onready var _container_letters := $Container_Letters as Container
@onready var _container_symbols := $Container_Symbols as Container

@export var allow_newline := false

const B_SIZE := 48

var NUMBER_LAYOUT := PackedStringArray(["1","2","3","4","5","6","7","8","9","0"])

var BUTTON_LAYOUT_ENGLISH: Array[PackedStringArray] = [
	PackedStringArray(["q","w","e","r","t","y","u","i","o","p"]),
	PackedStringArray(["a","s","d","f","g","h","j","k","l",":"]),
	PackedStringArray(["@","z","x","c","v","b","n","m","!","."]),
	PackedStringArray(["/"])
]

var BUTTON_LAYOUT_SYMBOLS: Array[PackedStringArray] = [
	PackedStringArray(["!","@","#","$","%","^","&","*","(",")"]),
	PackedStringArray([".",'"',"'",",","-","?",":",";","{","}"]),
	PackedStringArray(["+","_","=","|","/","\\","<",">","[","]"])
]


signal enter_pressed
signal cancel_pressed


var _all_letter_buttons: Array[Button] = []

## Label of the key that switches to symbols, and back to letters (phone keyboards' convention).
const SYMBOLS_KEY_TEXT := "#+="
const LETTERS_KEY_TEXT := "ABC"
## Its letters are smaller than the other keys': at their 24 the key grew over its neighbours, which couldn't be pressed.
const SYMBOLS_KEY_FONT_SIZE := 20

func _toggle_symbols(show_symbols: bool) -> void:
	_container_letters.visible = not show_symbols
	_container_symbols.visible = show_symbols
	_toggle_symbols_button.text = LETTERS_KEY_TEXT if show_symbols else SYMBOLS_KEY_TEXT

func _create_input_event(b: Button, pressed: bool) -> InputEventKey:
	var keycode := KEY_NONE
	var key := b.text
	var unicode := 0

	if (b == _toggle_symbols_button):
		_toggle_symbols(b.button_pressed)
		return
	elif (b == _cancel_button):
		if (!pressed): cancel_pressed.emit()
		return
	elif (b == _shift_button):
		if (pressed): 
			set_upper_case(!b.button_pressed) # button event is created before it is actually toggled
		keycode = KEY_SHIFT
	elif (b == _backspace_button):
		keycode = KEY_BACKSPACE
	elif (b == _enter_button):
		keycode = KEY_ENTER
		if (!pressed): enter_pressed.emit()
		if (!allow_newline): return # no key event for enter in this case
	elif (b == _space_button):
		keycode = KEY_SPACE
		key = " "
		unicode = " ".unicode_at(0)
	else:
		keycode = OS.find_keycode_from_string(b.text)
		unicode = key.unicode_at(0)
	

	#print("  Event for " + key + ": scancode = " + str(scancode));
	
	var ev := InputEventKey.new();
	ev.keycode = keycode
	ev.unicode = unicode
	ev.pressed = pressed

	return ev;


# not sure what causes this yet but it happens that a button press
# triggers twice the down without up
var _last_button_down_hack: Button

func _on_button_down(b: Button) -> void:
	if (b == _last_button_down_hack): return
	_last_button_down_hack = b
	
	var ev := _create_input_event(b, true)
	if (!ev): return
	Input.parse_input_event(ev)


func _on_button_up(b: Button) -> void:
	_last_button_down_hack = null
	
	var ev := _create_input_event(b, false)
	if (!ev): return
	Input.parse_input_event(ev)


func _create_button(parent: Node, text: String, x: float, y: float, w: float = 1.0, h: float = 1.0) -> Button:
	var b := _reference_button.duplicate() as Button
	b.text = text
	
	if (b.text.length() == 1):
		var c := b.text.unicode_at(0)
		if (c >= 97 && c <= 122):
			_all_letter_buttons.append(b)
	
	b.position = Vector2(x, y) * B_SIZE
	b.custom_minimum_size = Vector2(w, h) * B_SIZE
	
	b.name = "button_"+text
	
	@warning_ignore("return_value_discarded")
	b.button_down.connect(_on_button_down.bind(b))
	@warning_ignore("return_value_discarded")
	b.button_up.connect(_on_button_up.bind(b))
	
	b.draw.connect(queue_redraw)
	b.visibility_changed.connect(queue_redraw)
	_keys.append(b)
	
	parent.add_child(b)
	return b

## Every key. The buttons themselves are see-through (ReferenceButton's modulate) and only take the pointer: _draw
## draws them all.
var _keys: Array[Button] = []

## The theme's style, text colour and icon colour for each Button.DrawMode.
const KEY_STYLES := {
	BaseButton.DRAW_NORMAL: [&"normal", &"font_color", &"icon_normal_color"],
	BaseButton.DRAW_HOVER: [&"hover", &"font_hover_color", &"icon_hover_color"],
	BaseButton.DRAW_PRESSED: [&"pressed", &"font_pressed_color", &"icon_pressed_color"],
	BaseButton.DRAW_HOVER_PRESSED: [&"hover_pressed", &"font_hover_pressed_color", &"icon_hover_pressed_color"],
	BaseButton.DRAW_DISABLED: [&"disabled", &"font_disabled_color", &"icon_disabled_color"],
}

## Draws the keys layer by layer, all boxes, then all letters, then the icons: neighbours with the same texture go to
## the GPU in one draw call, where a button drawing its own box and letter took two each (95 for the keyboard).
func _draw() -> void:
	var shown := _keys.filter(func(b: Button) -> bool: return b.is_visible_in_tree())
	for b: Button in shown:
		draw_style_box(b.get_theme_stylebox(KEY_STYLES[b.get_draw_mode()][0]), Rect2(b.position, b.size))
	for b: Button in shown:
		if b.text != "":
			var font := b.get_theme_font(&"font")
			var font_size := b.get_theme_font_size(&"font_size")
			var baseline := floorf((b.size.y - font.get_height(font_size)) * 0.5) + font.get_ascent(font_size)
			draw_string(font, b.position + Vector2(0.0, baseline), b.text, HORIZONTAL_ALIGNMENT_CENTER,
					b.size.x, font_size, b.get_theme_color(KEY_STYLES[b.get_draw_mode()][1]))
	for b: Button in shown:
		if b.icon != null:
			draw_texture(b.icon, (b.position + (b.size - b.icon.get_size()) * 0.5).round(),
					b.get_theme_color(KEY_STYLES[b.get_draw_mode()][2]))

const SHIFT_ICON := preload("res://game/ui/icons/arrow-big-up.svg")
const BACKSPACE_ICON := preload("res://game/ui/icons/delete.svg")
const ENTER_ICON := preload("res://game/ui/icons/corner-down-left.svg")
const CANCEL_ICON := preload("res://game/ui/icons/x.svg")

## Shows an icon in place of a key's text, centred.
func _icon_key(b: Button, icon: Texture2D) -> Button:
	b.text = ""
	b.icon = icon
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.expand_icon = false
	return b

var _toggle_symbols_button: Button
var _shift_button: Button
var _backspace_button: Button
var _enter_button: Button
var _space_button: Button
var _cancel_button: Button

## The side keys are tall and upright with an icon each; their labels used to be written sideways ("BckSp.").
func _create_keyboard_buttons() -> void:
	_toggle_symbols_button = _create_button(self, SYMBOLS_KEY_TEXT, 0, 1, 1, 2)
	_toggle_symbols_button.toggle_mode = true
	_toggle_symbols_button.add_theme_font_size_override(&"font_size", SYMBOLS_KEY_FONT_SIZE)
	
	_shift_button = _icon_key(_create_button(self, "Shift", 0, 3, 1, 2), SHIFT_ICON)
	_shift_button.toggle_mode = true
	
	_backspace_button = _icon_key(_create_button(self, "Backspace", 11, 1, 1, 2), BACKSPACE_ICON)
	_enter_button = _icon_key(_create_button(self, "Enter", 11, 3, 1, 2), ENTER_ICON)
	
	_space_button = _create_button(self, "Space", 2, 4, 9, 1)

	_cancel_button = _icon_key(_create_button(self, "Cancel", 11, 0, 1, 1), CANCEL_ICON)
	
	var x := 1.0
	var y := 0.0
	
	for k in NUMBER_LAYOUT:
		@warning_ignore("return_value_discarded")
		_create_button(self, k, x, y)
		x += 1.0
	
	x = 1.0
	y = 1.0
	# standard buttons
	for line in BUTTON_LAYOUT_ENGLISH:
		for k in line:
			@warning_ignore("return_value_discarded")
			_create_button(_container_letters, k, x, y)
			x += 1.0
		y += 1.0
		x = 1.0
	
	x = 1.0
	y = 1.0
	# standard buttons
	for line in BUTTON_LAYOUT_SYMBOLS:
		for k in line:
			@warning_ignore("return_value_discarded")
			_create_button(_container_symbols, k, x, y)
			x += 1.0
		y += 1.0
		x = 1.0
	
	_reference_button.visible = false
	_toggle_symbols(_toggle_symbols_button.button_pressed)

func set_cancelable(cancelable: bool) -> void:
	if _cancel_button != null:
		_cancel_button.visible = cancelable

func enter_button_disabled(disabled: bool) -> void:
	if _enter_button != null:
		_enter_button.disabled = disabled
		
func set_upper_case(upper_case: bool) -> void:
	if (upper_case):
		for b in _all_letter_buttons:
			b.text = b.text.to_upper()
	else:
		for b in _all_letter_buttons:
			b.text = b.text.to_lower()

func _ready() -> void:
	_create_keyboard_buttons()
	_toggle_symbols(false)
