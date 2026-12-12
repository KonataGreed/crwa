module Crwa
  module Outgoing
    TEXT_BODY  = [:image, :video, :document, :buttons, :list, :edit, :native, :carousel]
    TEXT_NEEDS = [:buttons, :list, :edit, :native, :carousel]

    def self.kind!(text : String?, **options) : Symbol
      found = [] of Symbol
      found << :image if options[:image]?
      found << :video if options[:video]?
      found << :audio if options[:audio]?
      found << :document if options[:document]?
      found << :sticker if options[:sticker]?
      found << :location if options[:location]?
      found << :contact if options[:contact]?
      found << :poll if options[:poll]?
      found << :buttons if options[:buttons]?
      found << :list if options[:list]?
      found << :react if options[:react]?
      found << :edit if options[:edit]?
      found << :delete if options[:delete]?
      found << :forward if options[:forward]?
      found << :native if options[:native]?
      found << :carousel if options[:carousel]?
      found << :pin if options[:pin]?
      found << :unpin if options[:unpin]?

      if found.empty?
        raise ArgumentError.new("nothing to send: pass text or one content key") unless text
        return :text
      end
      raise ArgumentError.new("send one thing at a time, got #{found.join(", ")}") if found.size > 1

      kind = found.first
      raise ArgumentError.new("quoted: and mentions: only go with plain text") if options[:quoted]? || options[:mentions]?
      raise ArgumentError.new("#{kind} does not take text") if text && !TEXT_BODY.includes?(kind)
      raise ArgumentError.new("#{kind} needs text") if text.nil? && TEXT_NEEDS.includes?(kind)
      raise ArgumentError.new("location takes {lat, lng}") if kind == :location && !options[:location]?.is_a?(Tuple(Float64, Float64))
      raise ArgumentError.new("contact needs name:") if kind == :contact && options[:name]?.nil?
      raise ArgumentError.new("poll needs choices:") if kind == :poll && options[:choices]?.nil?
      raise ArgumentError.new("list needs title: and button:") if kind == :list && (options[:title]?.nil? || options[:button]?.nil?)
      raise ArgumentError.new("react needs on: with a message") if kind == :react && options[:on]?.nil?
      kind
    end
  end
end
