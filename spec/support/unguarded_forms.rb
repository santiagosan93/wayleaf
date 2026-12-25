require "haml"
require "prism"

class UnguardedForms
  GUARDS = {
    "submit-once" => /(?<!\S)(turbo:submit-start|submit)->submit-once#disable(?!\S)/,
    "file-upload" => /(?<!\S)submit->file-upload#start(?!\S)/
  }.freeze
  TARGETS = { "submit-once" => :submit_once_target, "file-upload" => :file_upload_target }.freeze
  AUTOSAVES = %w[ section-autosave ].freeze
  FORMS = %i[ form_with form_for form_tag button_to ].freeze
  LINKS = %i[ link_to link_to_if link_to_unless ].freeze

  def self.in_views
    Rails.root.glob("app/views/**/*.haml").flat_map { |file| new(file.read, file.relative_path_from(Rails.root)).problems }
  end

  def initialize(haml, name = "view")
    @root = Haml::Parser.new({}).call(haml)
    @name = name
  end

  def problems
    nodes(@root).flat_map { |node| problems_in(node) }
  end

  private

    def problems_in(node)
      return [] if without_javascript?(node)
      return [ "#{at(node)}: use form_with or button_to, not a bare %form" ] if tag?(node, "form")

      calls_in(node).filter_map { |call| problem_with(call, node) }
    end

    def problem_with(call, node)
      options = options_of(call)
      return ("#{at(node)}: a link writes data, use button_to" if writing_link?(call, options)) if LINKS.include?(call.name)
      return if options[:method].to_s == "get"

      data = (call.name == :button_to ? options.dig(:form, :data) : options[:data]) || {}
      controller = data[:controller].to_s.split
      return if (controller & AUTOSAVES).any?

      guard = (controller & GUARDS.keys).first
      return "#{at(node)}: #{call.name} writes data but doesn't lock on the first click" unless guard && GUARDS.fetch(guard).match?(data[:action].to_s)

      "#{at(node)}: #{call.name} has no #{TARGETS.fetch(guard)}, so there is no button to lock" unless target?(call, node, TARGETS.fetch(guard))
    end

    def writing_link?(call, options)
      method = options.dig(:data, :turbo_method) || options.dig(:data, "turbo-method") || options[:method]
      method && method.to_s != "get"
    end

    def target?(call, node, key)
      return options_of(call).dig(:data, key).present? if call.name == :button_to

      nodes(node).drop(1).reject { |child| without_javascript?(child) }.any? do |child|
        calls_in(child, names: nil).any? { |inner| options_of(inner).dig(:data, key).in?(%w[ button submit ]) }
      end
    end

    def nodes(node)
      [ node ] + node.children.flat_map { |child| nodes(child) }
    end

    def without_javascript?(node)
      node && (tag?(node, "noscript") || without_javascript?(node.parent))
    end

    def tag?(node, name)
      node.type == :tag && node.value[:name] == name
    end

    def at(node)
      "#{@name}:#{node.line}"
    end

    def calls_in(node, names: FORMS + LINKS)
      code = node.type == :tag ? node.value[:value] : node.value&.dig(:text)
      return [] unless %i[ script silent_script tag ].include?(node.type) && code.is_a?(String)

      descend(Prism.parse(code).value).grep(Prism::CallNode).select { |call| names.nil? || names.include?(call.name) }
    end

    def descend(node)
      [ node ] + node.compact_child_nodes.flat_map { |child| descend(child) }
    end

    def options_of(call)
      hash = call.arguments&.arguments&.grep(Prism::KeywordHashNode)&.last
      hash ? to_ruby(hash) : {}
    end

    def to_ruby(node)
      case node
      when Prism::KeywordHashNode, Prism::HashNode
        node.elements.grep(Prism::AssocNode).to_h { |pair| [ to_ruby(pair.key).to_s.to_sym, to_ruby(pair.value) ] }
      when Prism::StringNode, Prism::SymbolNode then node.unescaped
      when Prism::TrueNode then true
      when Prism::FalseNode, Prism::NilNode then nil
      else node.slice
      end
    end
end
