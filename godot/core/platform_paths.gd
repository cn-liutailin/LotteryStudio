extends RefCounted
const HELPER = "camera/LotteryCamera.exe"
static func helper_path() -> String:
	if OS.has_feature("editor"):
		return ProjectSettings.globalize_path("res://../" + HELPER).simplify_path()
	return OS.get_executable_path().get_base_dir().path_join(HELPER)

