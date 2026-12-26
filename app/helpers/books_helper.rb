module BooksHelper
  def gutenberg_search_link(query)
    link_to "Search Project Gutenberg for “#{query}”", "https://www.gutenberg.org/ebooks/search/?query=#{CGI.escape(query)}", target: "_blank", rel: "noopener noreferrer", class: "font-medium text-accent underline"
  end
end
