require "http/client"
require "uri"

module Crwa
  module Fetch
    MAX_REDIRECTS = 5

    record Result, data : Bytes, mime : String?, name : String

    def self.get(url : String, limit : Int64 = 50_i64 * 1024 * 1024, safe : Bool = true) : Result
      current = url
      (MAX_REDIRECTS + 1).times do
        raise ArgumentError.new("unsafe or invalid url: #{current}") if safe && !CR.safe_url?(current)
        HTTP::Client.get(current, HTTP::Headers{"User-Agent" => "crwa"}) do |res|
          if res.status.redirection?
            location = res.headers["Location"]? || raise "redirect without a location"
            current = URI.parse(current).resolve(location).to_s
            next
          end
          raise "download failed: #{res.status_code}" unless res.success?
          declared = res.headers["Content-Length"]?.try(&.to_i64?)
          raise "file is larger than #{CR.human_size(limit)}" if declared && declared > limit
          io = IO::Memory.new
          IO.copy(res.body_io, io, limit + 1)
          raise "file is larger than #{CR.human_size(limit)}" if io.size > limit
          return Result.new(io.to_slice.dup, res.content_type, name_of(current))
        end
      end
      raise "too many redirects"
    end

    def self.name_of(url : String) : String
      path = URI.parse(url).path
      base = File.basename(URI.decode(path || ""))
      base.empty? || base == "/" ? "file" : CR.safe_filename(base)
    rescue
      "file"
    end
  end
end
