module Crwa
  class Client
    private def find_quote(msg : Hash(Int32, Bytes)) : Quote?
      {3, 6, 7, 8, 9, 26}.each do |field|
        raw = msg[field]? || next
        begin
          ctx = Arm.decode(raw)[17]? || next
          info = Arm.decode(ctx)
          quoted = info[3]? || next
          inner = unwrap(quoted)
          media, caption = parse_media(inner)
          text = string(inner, 1) || inner[6]?.try { |x| string(Arm.decode(x), 1) } || caption || ""
          return Quote.new(string(info, 1) || "", string(info, 2) || "", text, media)
        rescue
          next
        end
      end
      nil
    end
  end
end
