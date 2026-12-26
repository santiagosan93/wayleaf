module Books
  MAX_ENTRIES = 500
  MAX_TEXT_CHARS = 5_000_000
  MAX_TITLE_LENGTH = 200
  OPENING_TITLE = "Opening pages".freeze
  TOO_MUCH_TEXT = "This book has too much text for Wayleaf to read.".freeze
  DRM_FREE_SOURCES = "DRM-free books can be found at Standard Ebooks (standardebooks.org) and Project Gutenberg (gutenberg.org).".freeze

  def self.clip(text)
    text&.squish&.truncate(MAX_TITLE_LENGTH)
  end
end
