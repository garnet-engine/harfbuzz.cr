# Windows has no pkg-config; vcpkg's x64-windows import library is found on
# CRYSTAL_LIBRARY_PATH instead (see the README).
{% if flag?(:win32) %}
  @[Link("harfbuzz")]
{% else %}
  @[Link("harfbuzz", pkg_config: "harfbuzz")]
{% end %}
lib LibHarfBuzz
  alias Handle = Void*
  alias Destroy = Void* ->
  alias PointCallback = Handle, Void*, Void*, Float32, Float32, Void* ->
  alias CurveCallback = Handle, Void*, Void*, Float32, Float32, Float32, Float32, Float32, Float32, Void* ->
  alias CloseCallback = Handle, Void*, Void*, Void* ->

  struct GlyphInfo
    codepoint : UInt32
    mask : UInt32
    cluster : UInt32
    var1 : UInt32
    var2 : UInt32
  end

  struct GlyphPosition
    x_advance : Int32
    y_advance : Int32
    x_offset : Int32
    y_offset : Int32
    var : UInt32
  end

  struct Feature
    tag : UInt32
    value : UInt32
    start : UInt32
    finish : UInt32
  end

  struct FontExtents
    ascender : Int32
    descender : Int32
    line_gap : Int32
    reserved : Int32[9]
  end

  fun version_atleast = hb_version_atleast(major : UInt32, minor : UInt32, micro : UInt32) : Int32
  fun blob_create = hb_blob_create_or_fail(data : UInt8*, length : UInt32, mode : Int32, user_data : Void*, destroy : Destroy) : Handle
  fun blob_destroy = hb_blob_destroy(blob : Handle)
  fun face_count = hb_face_count(blob : Handle) : UInt32
  fun face_create = hb_face_create(blob : Handle, index : UInt32) : Handle
  fun face_destroy = hb_face_destroy(face : Handle)
  fun face_get_upem = hb_face_get_upem(face : Handle) : UInt32
  fun face_get_glyph_count = hb_face_get_glyph_count(face : Handle) : UInt32
  fun font_create = hb_font_create(face : Handle) : Handle
  fun font_reference = hb_font_reference(font : Handle) : Handle
  fun font_destroy = hb_font_destroy(font : Handle)
  fun font_set_scale = hb_font_set_scale(font : Handle, x : Int32, y : Int32)
  fun ot_font_set_funcs = hb_ot_font_set_funcs(font : Handle)
  fun font_make_immutable = hb_font_make_immutable(font : Handle)
  fun font_get_h_extents = hb_font_get_h_extents(font : Handle, extents : FontExtents*) : Int32
  fun font_get_nominal_glyph = hb_font_get_nominal_glyph(font : Handle, unicode : UInt32, glyph : UInt32*) : Int32
  fun font_draw_glyph = hb_font_draw_glyph_or_fail(font : Handle, glyph : UInt32, funcs : Handle, data : Void*) : Int32
  fun buffer_create = hb_buffer_create : Handle
  fun buffer_destroy = hb_buffer_destroy(buffer : Handle)
  fun buffer_add_utf8 = hb_buffer_add_utf8(buffer : Handle, text : UInt8*, length : Int32, offset : UInt32, item_length : Int32)
  fun buffer_set_direction = hb_buffer_set_direction(buffer : Handle, direction : Int32)
  fun buffer_set_script = hb_buffer_set_script(buffer : Handle, script : UInt32)
  fun buffer_set_language = hb_buffer_set_language(buffer : Handle, language : Handle)
  fun buffer_guess_segment_properties = hb_buffer_guess_segment_properties(buffer : Handle)
  fun buffer_allocation_successful = hb_buffer_allocation_successful(buffer : Handle) : Int32
  fun buffer_get_glyph_infos = hb_buffer_get_glyph_infos(buffer : Handle, length : UInt32*) : GlyphInfo*
  fun buffer_get_glyph_positions = hb_buffer_get_glyph_positions(buffer : Handle, length : UInt32*) : GlyphPosition*
  fun script_from_string = hb_script_from_string(text : UInt8*, length : Int32) : UInt32
  fun language_from_string = hb_language_from_string(text : UInt8*, length : Int32) : Handle
  fun feature_from_string = hb_feature_from_string(text : UInt8*, length : Int32, feature : Feature*) : Int32
  fun unicode_funcs = hb_unicode_funcs_get_default : Handle
  fun unicode_script = hb_unicode_script(funcs : Handle, codepoint : UInt32) : UInt32
  fun tag_to_string = hb_tag_to_string(tag : UInt32, output : UInt8*)
  fun shape_full = hb_shape_full(font : Handle, buffer : Handle, features : Feature*, count : UInt32, shapers : UInt8**) : Int32
  fun draw_funcs_create = hb_draw_funcs_create : Handle
  fun draw_funcs_destroy = hb_draw_funcs_destroy(funcs : Handle)
  fun draw_funcs_set_move_to_func = hb_draw_funcs_set_move_to_func(funcs : Handle, callback : PointCallback, data : Void*, destroy : Destroy)
  fun draw_funcs_set_line_to_func = hb_draw_funcs_set_line_to_func(funcs : Handle, callback : PointCallback, data : Void*, destroy : Destroy)
  fun draw_funcs_set_cubic_to_func = hb_draw_funcs_set_cubic_to_func(funcs : Handle, callback : CurveCallback, data : Void*, destroy : Destroy)
  fun draw_funcs_set_close_path_func = hb_draw_funcs_set_close_path_func(funcs : Handle, callback : CloseCallback, data : Void*, destroy : Destroy)
end
