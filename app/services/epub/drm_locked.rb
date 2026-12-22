module Epub
  class DrmLocked < Error
    def message
      "This book is locked with DRM, so Wayleaf can't read it. Books bought from Kindle, Apple Books or Kobo are usually locked. DRM-free books can be found at Standard Ebooks (standardebooks.org) and Project Gutenberg (gutenberg.org)."
    end
  end
end
