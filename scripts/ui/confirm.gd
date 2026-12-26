extends Screen
## A question with two answers. The safe answer has the focus.

var _safe: Button


func setup(args: Dictionary) -> void:
	$Center/Card/Column/Title.text = args.title
	$Center/Card/Column/Text.text = args.text
	var buttons: HBoxContainer = $Center/Card/Column/Buttons
	_safe = Ui.button(buttons, args.no, func() -> void:
		interface.back()
		if args.other.is_valid():
			args.other.call())
	Ui.button(buttons, args.yes, func() -> void:
		interface.back()
		args.action.call(), "Primary")


func first_focus() -> Control:
	return _safe
