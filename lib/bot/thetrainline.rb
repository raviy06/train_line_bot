# frozen_string_literal: true

require "json"
require "date"

module Bot
  module Thetrainline
    FIXTURE_DIR = File.expand_path("thetrainline/fixtures", __dir__)

    # Main entry point:
    #   Bot::Thetrainline.find("Poznan", "Berlin", DateTime.parse("2026-04-02T00:00:00"))
    #
    # Returns an Array of segment hashes.
    def self.find(from, to, departure_at)
      raw = fetch_data(from, to, departure_at)
      Parser.new(raw).parse
    end

    # In production this would POST to the Trainline API.
    # Per the task instructions, we use a static fixture instead.
    def self.fetch_data(_from, _to, _departure_at)
      path = File.join(FIXTURE_DIR, "poznan_berlin.json")
      JSON.parse(File.read(path))
    end
  end
end
