module Epub
  class DrmLocked < Books::Error
    def message
      "This book is locked with DRM, so Wayleaf can't read it. Books bought from Kindle, Apple Books or Kobo are usually locked. #{Books::DRM_FREE_SOURCES}"
    end
  end
end
