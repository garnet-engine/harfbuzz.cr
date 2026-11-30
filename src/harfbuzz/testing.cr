# Optional redistributable fixtures; requiring the main library loads no fonts.
module HarfBuzz::Testing
  SANS   = File.expand_path("../../spec/fonts/NotoSans-Regular.ttf", __DIR__)
  ARABIC = File.expand_path("../../spec/fonts/NotoNaskhArabic-Regular.ttf", __DIR__)
end
