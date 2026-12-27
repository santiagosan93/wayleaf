module Pdf
  class Unreadable < Books::Error
    REASONS = {
      "locked" => "This PDF is locked with a password or DRM, so Wayleaf can't read it. Use a copy without either one. #{Books::DRM_FREE_SOURCES}",
      "scanned" => "This PDF is a scan: its pages are pictures, with no text Wayleaf can read. Try the EPUB of this book instead.",
      "damaged" => "Wayleaf couldn't read this PDF. It may be damaged. Download it again, or try the EPUB of this book.",
      "too_many_pages" => "This PDF has more than 1,000 pages, too many for Wayleaf to read.",
      "too_much_text" => Books::TOO_MUCH_TEXT,
      "too_complex" => "This PDF is too complicated for Wayleaf to read. Try the EPUB of this book instead.",
      "too_slow" => "Wayleaf ran out of time reading this PDF. Try again in a minute, or try the EPUB of this book.",
      "no_chapters" => "Wayleaf couldn't find where the chapters start in this PDF. Try the EPUB of this book instead.",
      "too_many_chapters" => "This PDF's chapter list is too long to check."
    }.freeze

    def self.because(reason)
      new(REASONS.fetch(reason))
    end
  end
end
