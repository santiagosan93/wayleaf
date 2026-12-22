require "zip"

out, title, author, count = ARGV
abort "usage: ruby make_epub.rb <out.epub> <title> <author> <chapter-count>" unless out && title && author && count

paragraph = "Wendy looked out of the window and saw the stars shining over the roofs of London while the nursery clock ticked. " * 8
chapters = (1..Integer(count)).map { |number| [ "ch#{number}.xhtml", "Chapter #{number}. The adventure number #{number}" ] }

def xhtml(title, body)
  %(<?xml version="1.0" encoding="utf-8"?>\n<html xmlns="http://www.w3.org/1999/xhtml"><head><title>#{title}</title></head><body>#{body}</body></html>)
end

manifest = chapters.each_with_index.map { |(file, _), index| %(<item id="c#{index}" href="#{file}" media-type="application/xhtml+xml"/>) }.join
spine = chapters.each_index.map { |index| %(<itemref idref="c#{index}"/>) }.join
toc = chapters.map { |file, chapter| %(<li><a href="#{file}">#{chapter}</a></li>) }.join

Zip::OutputStream.open(out) do |zip|
  zip.put_next_entry("mimetype", nil, nil, Zip::Entry::STORED)
  zip.write("application/epub+zip")
  zip.put_next_entry("META-INF/container.xml")
  zip.write(%(<?xml version="1.0"?><container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container"><rootfiles><rootfile full-path="OEBPS/content.opf" media-type="application/oebps-package+xml"/></rootfiles></container>))
  zip.put_next_entry("OEBPS/content.opf")
  zip.write(%(<?xml version="1.0" encoding="utf-8"?><package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="id"><metadata xmlns:dc="http://purl.org/dc/elements/1.1/"><dc:identifier id="id">urn:uuid:#{rand(10**12)}</dc:identifier><dc:title>#{title}</dc:title><dc:creator>#{author}</dc:creator><dc:language>en</dc:language></metadata><manifest><item id="nav" href="nav.xhtml" media-type="application/xhtml+xml" properties="nav"/>#{manifest}</manifest><spine>#{spine}</spine></package>))
  zip.put_next_entry("OEBPS/nav.xhtml")
  zip.write(xhtml(title, %(<nav xmlns:epub="http://www.idpf.org/2007/ops" epub:type="toc"><ol>#{toc}</ol></nav>)))

  chapters.each do |file, chapter|
    zip.put_next_entry("OEBPS/#{file}")
    zip.write(xhtml(chapter, "<h2>#{chapter}</h2><p>#{paragraph}</p><p>#{paragraph}</p>"))
  end
end
