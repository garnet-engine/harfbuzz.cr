require "spec"
require "../src/harfbuzz"

it "shapes ligatures into copied glyph records with UTF-8 byte clusters" do
  font = File.open("#{__DIR__}/fonts/NotoSans-Regular.ttf") { |io| HarfBuzz::Font.new(io) }
  glyphs = font.shape("ffi")
  glyphs.size.should eq(1)
  glyphs.first.cluster.should eq(0)
  glyphs.first.x_advance.should be > 0
  font.shape("ffi", features: ["liga=0"]).size.should eq(3)
  glyphs.clear
  font.shape("ffi").size.should eq(1)
  font.outline(font.shape("O").first.id).count(&.verb.close?).should eq(2)
  font.outline(font.shape(" ").first.id).should be_empty
end

it "shapes joined Arabic in visual order and rejects invalid font data" do
  font = File.open("#{__DIR__}/fonts/NotoNaskhArabic-Regular.ttf") { |io| HarfBuzz::Font.new(io) }
  glyphs = font.shape("سلام", direction: :rtl, script: "Arab", language: "ar")
  glyphs.map(&.cluster).should eq(glyphs.map(&.cluster).sort.reverse)
  glyphs.all? { |g| g.id > 0 }.should be_true
  expect_raises(HarfBuzz::Error) { HarfBuzz::Font.new(IO::Memory.new("invalid")) }
  expect_raises(ArgumentError) { font.shape("text", features: ["liga=not-a-number"]) }
end

it "retains copied font data and enforces outline/input limits" do
  bytes = File.read("#{__DIR__}/fonts/NotoSans-Regular.ttf").to_slice.dup
  font = HarfBuzz::Font.new(IO::Memory.new(bytes))
  bytes.fill(0)
  GC.collect
  id = font.glyph('A').not_nil!
  font.outline(id).should_not be_empty
  expect_raises(HarfBuzz::Error) { font.outline(id, max_commands: 1) }
  expect_raises(ArgumentError) { font.outline(font.glyph_count) }
  expect_raises(ArgumentError) { font.shape("a"*65_537) }
  expect_raises(ArgumentError) { HarfBuzz::Font.new(IO::Memory.new(Bytes.new(9)), max_bytes: 8) }
end

it "rejects excessive feature lists and invalid directions before native shaping" do
  font = File.open("#{__DIR__}/fonts/NotoSans-Regular.ttf") { |io| HarfBuzz::Font.new(io) }
  expect_raises(ArgumentError) { font.shape("a", features: Array(String).new(257, "liga=1")) }
  expect_raises(ArgumentError) { font.shape("a", direction: HarfBuzz::Direction.new(99)) }
end

it "reports Unicode script tags for layout segmentation" do
  HarfBuzz.script('A').should eq("Latn")
  HarfBuzz.script('س').should eq("Arab")
  HarfBuzz.script(' ').should eq("Zyyy")
  HarfBuzz.script('\u0301').should eq("Zinh")
end
