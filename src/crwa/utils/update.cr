require "http/client"
require "json"

module Crwa
  def self.latest_version : String?
    response = HTTP::Client.get("https://api.github.com/repos/KonataGreed/crwa/tags?per_page=1", HTTP::Headers{"Accept" => "application/vnd.github+json"})
    return nil unless response.success?
    tag = JSON.parse(response.body).as_a.first?.try { |t| t["name"].as_s }
    tag.try(&.lchop("v"))
  rescue
    nil
  end

  def self.check_update : String?
    latest = latest_version || (return nil)
    newer?(latest, VERSION) ? latest : nil
  end

  private def self.newer?(a : String, b : String) : Bool
    parts = ->(v : String) { v.split('.').map(&.to_i) }
    (parts.call(a) <=> parts.call(b)) > 0
  end
end
