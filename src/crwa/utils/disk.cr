module Crwa
  module Disk
    def self.write(path : String, data : String | Bytes) : Nil
      tmp = "#{path}.tmp"
      File.write(tmp, data, perm: 0o600)
      File.rename(tmp, path)
    end
  end
end
