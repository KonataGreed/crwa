module Crwa
  module QR
    # Draws the pairing QR in the terminal (needs: pkg install libqrencode)
    # Falls back to printing the raw string
    def self.print(data : String) : Bool
      Process.run("qrencode", ["-t", "ANSIUTF8", "-m", "1", data], output: STDOUT).success?
    rescue
      puts data
      false
    end
  end
end
