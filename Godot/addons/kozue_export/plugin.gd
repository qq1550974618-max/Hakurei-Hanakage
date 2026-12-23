@tool
extends EditorPlugin
# Include only Godot-generated shader bytecode recorded from this game on
# the same renderer. Exclude all driver pipeline caches and all user files.
class ObservedShaders extends EditorExportPlugin:
	func _get_name()->String:
		return "HanakageObservedVulkanShaders"

	func _export_begin(features:PackedStringArray,_debug:bool,_path:String,_flags:int)->void:
		const STAGE:="res://.godot/kozue_shader_stage/"
		if !"windows" in features or !FileAccess.file_exists(STAGE+"files.json"):return
		var data=JSON.parse_string(FileAccess.get_file_as_string(STAGE+"files.json"))
		if !(data is Dictionary):return
		var added:=0
		for item:String in data:
			if !item.ends_with(".vulkan.cache") or item.count("/")!=2 or ".." in item or ":" in item or "\\" in item:continue
			if !item.begins_with("SceneForwardClusteredShaderRD/") and !item.begins_with("CanvasShaderRD/") and !item.begins_with("SkyShaderRD/"):continue
			var source:=STAGE+item
			if !FileAccess.file_exists(source) or FileAccess.get_sha256(source)!=data[item]:continue
			var raw:=FileAccess.get_file_as_bytes(source)
			if raw.size()<12 or raw.slice(0,4).get_string_from_ascii()!="GDSC":continue
			add_file("res://.godot/shader_cache/"+item,raw,false)
			added+=1
		print("KOZUE_PREBAKED ",added)

var observed:ObservedShaders
func _enter_tree():
	observed=ObservedShaders.new()
	add_export_plugin(observed)

func _exit_tree():
	if observed:remove_export_plugin(observed)
