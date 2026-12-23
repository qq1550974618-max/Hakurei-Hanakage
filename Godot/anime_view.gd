extends Node
# Front courtyard side-dirt strips now use the unified anime sand finish baked directly
# into court_ground.gdshader (legacy dual-shader toggle & UI button removed in V23E).
var actor
var anime_cel_mix:=1.
var enabled:=true

func install(game) -> void:
	actor=game
	RenderingServer.global_shader_parameter_set("anime_court_mix",1.0)
	var col:VBoxContainer=actor.setting_panel.get_child(0)
	var row:=HBoxContainer.new()
	col.add_child(row);col.move_child(row,col.get_child_count()-2)
	var quit_btn:=Button.new()
	quit_btn.text="退出"
	quit_btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var qstyle:=StyleBoxFlat.new()
	qstyle.bg_color=Color("#3a1e20e8")
	qstyle.border_color=Color("#b86b68")
	qstyle.border_width_left=1;qstyle.border_width_right=1
	qstyle.border_width_top=1;qstyle.border_width_bottom=1
	qstyle.content_margin_left=12;qstyle.content_margin_right=12
	qstyle.content_margin_top=5;qstyle.content_margin_bottom=5
	quit_btn.add_theme_stylebox_override("normal",qstyle)
	var qhover:=qstyle.duplicate() as StyleBoxFlat
	qhover.bg_color=Color("#552a2df2")
	quit_btn.add_theme_stylebox_override("hover",qhover)
	quit_btn.pressed.connect(func():actor.get_tree().quit())
	row.add_child(quit_btn)
