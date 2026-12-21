module Epub
  class TableOfContents
    Target = Data.define(:title, :path, :fragment)

    def initialize(archive, package)
      @archive = archive
      @package = package
    end

    def targets
      from_nav.presence || from_ncx
    end

    private

      def from_nav
        path = @package.nav_path
        document = path && @archive.xml(path)
        nav = document&.at_xpath("//nav[contains(@type, 'toc')]")
        return [] unless nav

        nav.xpath(".//a[@href]").filter_map { |link| target(link.text, link["href"], File.dirname(path)) }
      end

      def from_ncx
        path = @package.ncx_path
        document = path && @archive.xml(path)
        return [] unless document

        document.xpath("//navPoint").filter_map do |point|
          target(point.at_xpath("navLabel/text")&.text, point.at_xpath("content")&.[]("src"), File.dirname(path))
        end
      end

      def target(title, reference, directory)
        title = title.to_s.squish
        path = Archive.resolve(directory, reference)
        return nil if title.blank? || path.blank?

        Target.new(title: title, path: path, fragment: reference.to_s.split("#", 2)[1].presence)
      end
  end
end
