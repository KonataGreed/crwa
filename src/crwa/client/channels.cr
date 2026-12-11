require "json"

module Crwa
  class Client
    MEX_FOLLOW   = "7871414976211147"
    MEX_UNFOLLOW = "7238632346214362"
    MEX_INFO     = "6563316087068696"
    MEX_CREATE   = "6234210096708695"

    private def mex(query_id : String, variables : Hash) : JSON::Any
      body = {"variables" => variables}.to_json
      response = request("w:mex", [WANode.new("query", {"query_id" => query_id}, body.to_slice)], "get")
      raw = child(response, "result").try(&.content.as?(Bytes)) || raise "empty channel response"
      data = JSON.parse(String.new(raw))
      if errors = data["errors"]?
        raise "channel error: #{errors.as_a.first?.try(&.["message"]?) || "unknown"}"
      end
      data
    end

    def follow_channel(jid : String) : JSON::Any
      mex(MEX_FOLLOW, {"newsletter_id" => jid})
    end

    def unfollow_channel(jid : String) : JSON::Any
      mex(MEX_UNFOLLOW, {"newsletter_id" => jid})
    end

    def channel_info(key : String) : JSON::Any
      by_jid = key.ends_with?("@newsletter")
      code = by_jid ? key : key.split('/').last
      mex(MEX_INFO, {
        "input" => {
          "key"       => code,
          "type"      => by_jid ? "JID" : "INVITE",
          "view_role" => "GUEST",
        },
        "fetch_viewer_metadata" => true,
        "fetch_full_image"      => true,
        "fetch_creation_time"   => true,
      })
    end

    def create_channel(name : String, description : String = "") : JSON::Any
      mex(MEX_CREATE, {"input" => {"name" => name, "description" => description}})
    end

    def channel?(jid : String) : Bool
      jid.ends_with?("@newsletter")
    end
  end
end
