extends Control
## ByteDance IconPark Outline • Apache-2.0. See IconPark-NOTICE.txt.
## Embedded SVG keeps the vector source in the exported PCK. White masks are
## tinted by the current button state and rasterized once per physical size.
const NAMES := {
	"stage":"gift",
	"calendar":"calendar-three",
	"users":"peoples",
	"cup":"trophy",
	"scan":"scanning",
	"display":"computer",
	"pool":"target",
	"done":"check-one",
	"ticket":"ticket",
	"replay":"replay-music",
	"next":"right-one",
	"join":"two-dimensional-code",
	"plus":"plus",
	"minus":"minus",
	"arrow":"arrow-right",
	"down":"down-one",
	"check":"check",
}
const SVG := {
	"gift":'<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48"><g fill="none" stroke="#ffffff" stroke-linejoin="round" stroke-width="4"><path stroke-linecap="round" d="M41 44V20H7v24zm-17 0V20m17 24H7"/><path d="M4 12h40v8H4z"/><path stroke-linecap="round" d="m16 4l8 8l8-8"/></g></svg>',
	"calendar-three":'<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48"><g fill="none" stroke="#ffffff" stroke-linecap="round" stroke-linejoin="round" stroke-width="4"><rect width="40" height="36" x="4" y="8" rx="2"/><path d="M4 20h40M4 32h40M17 4v8m14-8v8m-14 8v24m14-24v24m13-31v26M4 13v26m10 5h20"/></g></svg>',
	"peoples":'<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48"><path fill="none" stroke="#ffffff" stroke-linecap="round" stroke-linejoin="round" stroke-width="4" d="M19 20a7 7 0 1 0 0-14a7 7 0 0 0 0 14M32.608 7A7 7 0 0 1 36 13a7 7 0 0 1-3.392 6M4 40.8V42h30v-1.2c0-4.48 0-6.72-.872-8.432a8 8 0 0 0-3.496-3.496C27.92 28 25.68 28 21.2 28h-4.4c-4.48 0-6.72 0-8.432.872a8 8 0 0 0-3.496 3.496C4 34.08 4 36.32 4 40.8M44 42v-1.2c0-4.48 0-6.72-.872-8.432a8 8 0 0 0-3.496-3.496"/></svg>',
	"trophy":'<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48"><g fill="none" stroke="#ffffff" stroke-linejoin="round" stroke-width="4"><path d="M24 30c6.627 0 12-5.53 12-12.353V4H12v13.647C12 24.47 17.373 30 24 30Z"/><path stroke-linecap="round" d="M12 21V11H4c0 6.667 4 10 8 10m24 0V11h8c0 6.667-4 10-8 10" clip-rule="evenodd"/><path stroke-linecap="round" d="M24 32v4"/><path d="m15 42l3.69-6h10.353L33 42z"/></g></svg>',
	"scanning":'<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48"><path fill="none" stroke="#ffffff" stroke-linecap="round" stroke-linejoin="round" stroke-width="4" d="M16 6H8a2 2 0 0 0-2 2v8m10 26H8a2 2 0 0 1-2-2v-8m26 10h8a2 2 0 0 0 2-2v-8M32 6h8a2 2 0 0 1 2 2v8m-8 8H14m13-8h-6m6 16h-6"/></svg>',
	"computer":'<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48"><g fill="none" stroke="#ffffff" stroke-width="4"><path stroke-linecap="round" stroke-linejoin="round" d="M19 32h10v9H19z"/><rect width="38" height="24" x="5" y="8" rx="2"/><path stroke-linecap="round" stroke-linejoin="round" d="M22 27h4M14 41h20"/></g></svg>',
	"target":'<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48"><g fill="none" stroke="#ffffff" stroke-linecap="round" stroke-linejoin="round" stroke-width="4"><path d="M21.417 18.583a6 6 0 1 0 8 8"/><path d="M28.28 11.72C26.94 11.255 25.5 11 24 11c-7.18 0-13 5.82-13 13s5.82 13 13 13s13-5.82 13-13c0-1.5-.254-2.94-.72-4.28"/><path d="M33.568 6.433A19.9 19.9 0 0 0 24 4C12.954 4 4 12.954 4 24s8.954 20 20 20s20-8.954 20-20a19.9 19.9 0 0 0-2.432-9.567M44 4L24 24"/></g></svg>',
	"check-one":'<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48"><g fill="none" stroke="#ffffff" stroke-linejoin="round" stroke-width="4"><path d="M24 44a19.94 19.94 0 0 0 14.142-5.858A19.94 19.94 0 0 0 44 24a19.94 19.94 0 0 0-5.858-14.142A19.94 19.94 0 0 0 24 4A19.94 19.94 0 0 0 9.858 9.858A19.94 19.94 0 0 0 4 24a19.94 19.94 0 0 0 5.858 14.142A19.94 19.94 0 0 0 24 44Z"/><path stroke-linecap="round" d="m16 24l6 6l12-12"/></g></svg>',
	"ticket":'<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48"><g fill="none" stroke="#ffffff" stroke-linecap="round" stroke-width="4"><path stroke-linejoin="round" d="M9 16L34 6l4 10M4 16h40v6c-3 0-6 2-6 5.5s3 6.5 6 6.5v6H4v-6c3 0 6-2 6-6s-3-6-6-6z"/><path d="M17 25.385h6m-6 6h14"/></g></svg>',
	"replay-music":'<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48"><g fill="none" stroke="#ffffff" stroke-linejoin="round" stroke-width="4"><path d="M21 24v-6l5 3l5 3l-5 3l-5 3z"/><path stroke-linecap="round" d="M11.272 36.728A17.94 17.94 0 0 0 24 42c9.941 0 18-8.059 18-18S33.941 6 24 6c-4.97 0-9.47 2.015-12.728 5.272C9.614 12.93 6 17 6 17"/><path stroke-linecap="round" d="M6 9v8h8"/></g></svg>',
	"right-one":'<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48"><path fill="none" stroke="#ffffff" stroke-linejoin="round" stroke-width="4" d="m20 12l12 12l-12 12z"/></svg>',
	"two-dimensional-code":'<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48"><g fill="none" stroke="#ffffff" stroke-width="4"><path stroke-linejoin="round" d="M20 6H6v14h14zm0 22H6v14h14zM42 6H28v14h14z"/><path stroke-linecap="round" d="M29 28v14m12-14v14"/></g></svg>',
	"plus":'<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48"><path fill="none" stroke="#ffffff" stroke-linecap="round" stroke-linejoin="round" stroke-width="4" d="m24.06 10l-.036 28M10 24h28"/></svg>',
	"minus":'<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48"><path fill="none" stroke="#ffffff" stroke-linecap="round" stroke-linejoin="round" stroke-width="4" d="M10.5 24h28"/></svg>',
	"arrow-right":'<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48"><path fill="none" stroke="#ffffff" stroke-linecap="round" stroke-linejoin="round" stroke-width="4" d="M42 24H6m24-12l12 12l-12 12"/></svg>',
	"down-one":'<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48"><path fill="none" stroke="#ffffff" stroke-linejoin="round" stroke-width="4" d="M36 19L24 31L12 19z"/></svg>',
	"check":'<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48"><path fill="none" stroke="#ffffff" stroke-linecap="round" stroke-linejoin="round" stroke-width="4" d="M43 11L16.875 37L5 25.182"/></svg>',
}

static var cache:Dictionary={}
var kind:="stage"
var tint:=Color("44345c")

func _ready():
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter=MOUSE_FILTER_IGNORE
	set_notify_transform(true)

func _notification(what:int):
	if what==NOTIFICATION_TRANSFORM_CHANGED:
		queue_redraw()

static func texture_for(id:String,pixels:int) -> Texture2D:
	var key:=id+str(pixels)
	if not cache.has(key):
		var image:=Image.new()
		var error:=image.load_svg_from_string(SVG[NAMES[id]],pixels/48.0)
		if error!=OK:
			push_error("Invalid IconPark SVG "+id)
			return null
		if cache.size()>=160: cache.clear()
		cache[key]=ImageTexture.create_from_image(image)
	return cache[key]

static func paint(surface:Control,id:String,center:Vector2,side:float,color:Color,flip:=false):
	var tr:=surface.get_screen_transform()
	var dim:=clampi(roundi(side*tr.x.length()),1,512)
	var icon:=texture_for(id,dim)
	if not icon: return
	var pos:=(tr*center-Vector2.ONE*dim*0.5).round()
	var square:=tr.affine_inverse()*Rect2(pos,Vector2.ONE*dim)
	if flip: square.size.y=-square.size.y
	surface.draw_texture_rect(icon,square,false,color)

func _draw():
	paint(self,kind,size*0.5,minf(size.x,size.y),tint)
