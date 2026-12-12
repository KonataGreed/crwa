module Crwa
  class Client
    def send_poll(to : String, name : String, options : Array(String), selectable : Int32 = 1) : String
      choices = options.uniq
      raise ArgumentError.new("a poll needs at least 2 options") if choices.size < 2
      raise ArgumentError.new("a poll takes at most 12 options") if choices.size > 12
      raise ArgumentError.new("selectable must be between 0 and #{choices.size}") unless (0..choices.size).includes?(selectable)

      poll = cr.pb.str(2, name)
      choices.each { |option| poll.msg(3, cr.pb.str(1, option)) }
      poll.int(4, selectable)

      field = selectable == 1 ? 64 : 49
      secret = Random::Secure.random_bytes(32)
      context = cr.pb.bytes(3, secret)
      message = cr.pb.msg(field, poll).msg(35, context)
      meta = [WANode.new("meta", {"polltype" => "creation"})]
      id = send_message(to, message.to_slice, "poll", nil, {} of String => String, meta)
      remember_poll(id, secret, CR.bare(@jid), name, choices)
      id
    end

    def send_pb(to : String, message : Pb, type : String = "text", mediatype : String? = nil) : String
      send_message(to, message.to_slice, type, mediatype)
    end

    def send_pb(to : String, type : String = "text", mediatype : String? = nil, &block : Pb ->) : String
      send_pb(to, cr.pb(&block), type, mediatype)
    end
  end
end
