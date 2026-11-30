require "./lib_harf_buzz"

module HarfBuzz
  class Error < Exception
  end

  enum Direction
    LTR = 4
    RTL
    TTB
    BTT
  end

  enum Verb
    Move
    Line
    Cubic
    Close
  end

  alias Point = Tuple(Float32, Float32)
  record Command, verb : Verb, a : Point = {0_f32, 0_f32}, b : Point = {0_f32, 0_f32}, c : Point = {0_f32, 0_f32}
  record Glyph, id : UInt32, cluster : UInt32, x_advance : Int32, y_advance : Int32, x_offset : Int32, y_offset : Int32
  record Metrics, ascender : Int32, descender : Int32, line_gap : Int32

  def self.script(char : Char) : String
    output = uninitialized UInt8[5]
    LibHarfBuzz.tag_to_string(LibHarfBuzz.unicode_script(LibHarfBuzz.unicode_funcs, char.ord.to_u32), output.to_unsafe)
    output[4] = 0
    String.new(output.to_unsafe)
  end

  private class OutlineCollector
    getter commands = [] of Command
    getter? overflow = false

    def initialize(@limit : Int32)
    end

    # Returns nil so the draw callbacks that call it return void: WebAssembly
    # traps when a callback's signature differs from HarfBuzz's.
    def append(command : Command) : Nil
      if @commands.size >= @limit
        @overflow = true
      else
        @commands << command
      end
    end
  end

  # An immutable native font owns its face and copied font tables by reference.
  # Results are ordinary copied Crystal values. to_unsafe is a borrowed handle.
  class Font
    @handle = Pointer(Void).null
    getter units_per_em : UInt32
    getter glyph_count : UInt32

    # Reads the font from *io* and selects the zero-based *face_index*.
    #
    # *max_bytes* bounds the encoded font size and defaults to 64 MiB.
    def initialize(io : IO, face_index : UInt32 = 0, max_bytes : Int32 = 64*1024*1024)
      raise Error.new("HarfBuzz 14 or newer is required") if LibHarfBuzz.version_atleast(14, 0, 0) == 0
      raise ArgumentError.new("Font byte limit must be within 1..64 MiB") unless 0 < max_bytes <= 64*1024*1024
      memory = IO::Memory.new
      IO.copy(io, memory, max_bytes.to_i64 + 1)
      raise ArgumentError.new("Font input limit exceeded") if memory.size > max_bytes
      bytes = memory.to_slice
      blob = LibHarfBuzz.blob_create(bytes, bytes.size.to_u32, 0, nil, nil)
      raise Error.new("Could not allocate font data") if blob.null?
      begin
        raise Error.new("Invalid font or face index") unless face_index < LibHarfBuzz.face_count(blob)
        face = LibHarfBuzz.face_create(blob, face_index)
        begin
          @units_per_em = LibHarfBuzz.face_get_upem(face)
          @glyph_count = LibHarfBuzz.face_get_glyph_count(face)
          raise Error.new("Font has no usable glyphs") if glyph_count == 0 || units_per_em == 0 || units_per_em > 16384
          @handle = LibHarfBuzz.font_create(face)
          LibHarfBuzz.ot_font_set_funcs(@handle)
          LibHarfBuzz.font_set_scale(@handle, units_per_em.to_i32, units_per_em.to_i32)
          LibHarfBuzz.font_make_immutable(@handle)
        ensure
          LibHarfBuzz.face_destroy(face)
        end
      ensure
        LibHarfBuzz.blob_destroy(blob)
      end
    end

    def finalize
      LibHarfBuzz.font_destroy(@handle) unless @handle.null?
    end

    def to_unsafe
      @handle
    end

    def metrics : Metrics
      raise Error.new("Font has no horizontal metrics") if LibHarfBuzz.font_get_h_extents(self, out value) == 0
      Metrics.new(value.ascender, value.descender, value.line_gap)
    end

    def glyph(char : Char) : UInt32?
      LibHarfBuzz.font_get_nominal_glyph(self, char.ord.to_u32, out id) == 0 ? nil : id
    end

    # One already-segmented script/direction run. Clusters are UTF-8 byte offsets.
    def shape(text : String, direction : Direction = Direction::LTR, script : String? = nil, language : String = "und", features : Enumerable(String) = [] of String) : Array(Glyph)
      raise ArgumentError.new("Text must be valid UTF-8 within 65536 bytes") unless text.valid_encoding? && text.bytesize <= 65_536
      raise ArgumentError.new("Invalid shaping direction") unless Direction.values.includes?(direction)
      raise ArgumentError.new("Language tag must be ASCII within 63 bytes") unless language.bytesize <= 63 && language.ascii_only?
      feature_count = 0
      native_features = features.map do |feature|
        feature_count += 1
        raise ArgumentError.new("Feature limit exceeded") if feature_count > 256 || feature.bytesize > 256
        raise ArgumentError.new("Invalid OpenType feature #{feature}") if LibHarfBuzz.feature_from_string(feature, feature.bytesize, out value) == 0
        value
      end.to_a
      buffer = LibHarfBuzz.buffer_create
      begin
        LibHarfBuzz.buffer_add_utf8(buffer, text, text.bytesize, 0, text.bytesize)
        LibHarfBuzz.buffer_set_direction(buffer, direction.value)
        if script
          raise ArgumentError.new("Script must be a four-letter ISO 15924 tag") unless script.bytesize == 4 && script.each_char.all?(&.ascii_letter?)
          LibHarfBuzz.buffer_set_script(buffer, LibHarfBuzz.script_from_string(script, script.bytesize))
        end
        LibHarfBuzz.buffer_set_language(buffer, LibHarfBuzz.language_from_string(language, language.bytesize))
        LibHarfBuzz.buffer_guess_segment_properties(buffer)
        raise Error.new("Text shaping failed") if LibHarfBuzz.shape_full(self, buffer, native_features.to_unsafe, native_features.size.to_u32, nil) == 0 || LibHarfBuzz.buffer_allocation_successful(buffer) == 0
        infos = LibHarfBuzz.buffer_get_glyph_infos(buffer, out count)
        positions = LibHarfBuzz.buffer_get_glyph_positions(buffer, out position_count)
        raise Error.new("Invalid or excessive shaping output") unless count == position_count && count <= 262_144
        Array(Glyph).new(count.to_i32) do |i|
          info, position = infos[i], positions[i]
          Glyph.new(info.codepoint, info.cluster, position.x_advance, position.y_advance, position.x_offset, position.y_offset)
        end
      ensure
        LibHarfBuzz.buffer_destroy(buffer)
      end
    end

    def outline(glyph : UInt32, max_commands : Int32 = 65_536) : Array(Command)
      raise ArgumentError.new("Invalid glyph or outline limit") unless glyph < glyph_count && 0 < max_commands <= 65_536
      collector = OutlineCollector.new(max_commands)
      data = Box.box(collector)
      funcs = LibHarfBuzz.draw_funcs_create
      # Callbacks allocate Crystal objects and may trigger GC. Hold an explicit
      # native reference throughout the callback scope, independent of wrappers.
      font = LibHarfBuzz.font_reference(self)
      begin
        LibHarfBuzz.draw_funcs_set_move_to_func(funcs, ->(_f : Void*, d : Void*, _s : Void*, x : Float32, y : Float32, _u : Void*) {
          Box(OutlineCollector).unbox(d).append(Command.new(Verb::Move, {x, y}))
        }, nil, nil)
        LibHarfBuzz.draw_funcs_set_line_to_func(funcs, ->(_f : Void*, d : Void*, _s : Void*, x : Float32, y : Float32, _u : Void*) {
          Box(OutlineCollector).unbox(d).append(Command.new(Verb::Line, {x, y}))
        }, nil, nil)
        # HarfBuzz converts quadratic outlines to cubic commands when no
        # quadratic callback is installed, preserving the analytic curve.
        LibHarfBuzz.draw_funcs_set_cubic_to_func(funcs, ->(_f : Void*, d : Void*, _s : Void*, ax : Float32, ay : Float32, bx : Float32, by : Float32, cx : Float32, cy : Float32, _u : Void*) {
          Box(OutlineCollector).unbox(d).append(Command.new(Verb::Cubic, {ax, ay}, {bx, by}, {cx, cy}))
        }, nil, nil)
        LibHarfBuzz.draw_funcs_set_close_path_func(funcs, ->(_f : Void*, d : Void*, _s : Void*, _u : Void*) {
          Box(OutlineCollector).unbox(d).append(Command.new(Verb::Close))
        }, nil, nil)
        raise Error.new("Glyph has no supported outline") if LibHarfBuzz.font_draw_glyph(font, glyph, funcs, data) == 0
        raise Error.new("Glyph outline limit exceeded") if collector.overflow?
        collector.commands
      ensure
        LibHarfBuzz.draw_funcs_destroy(funcs)
        LibHarfBuzz.font_destroy(font)
      end
    end
  end
end
