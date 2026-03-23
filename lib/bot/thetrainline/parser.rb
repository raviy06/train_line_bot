module Bot
  module Thetrainline
    # -------------------------------------------------------------------
    # Parser: transforms the raw Trainline journeySearch response into
    # the required array-of-segments format.
    # -------------------------------------------------------------------
    class Parser
      def initialize(raw)
        @search    = raw.dig("data", "journeySearch")
        @locations = raw.dig("data", "locations")    || {}
        @carriers  = raw.dig("data", "carriers")     || {}
        @modes     = raw.dig("data", "transportModes") || {}
        @fare_types = raw.dig("data", "fareTypes")   || {}
        @fares_data = @search["fares"]               || {}
        @legs_data  = @search["legs"]                || {}
        @sections   = @search["sections"]            || {}
        @alternatives = @search["alternatives"]      || {}
        @journeys   = @search["journeys"]            || {}
      end

      # Returns Array of segment hashes
      def parse
        @journeys.values.map { |journey| build_segment(journey) }
      end

      private

      # ---- Segment builder ----

      def build_segment(journey)
        leg_ids    = journey["legs"]
        first_leg  = @legs_data[leg_ids.first]
        last_leg   = @legs_data[leg_ids.last]

        departure_at = DateTime.parse(journey["departAt"])
        arrival_at   = DateTime.parse(journey["arriveAt"])

        {
          departure_station:  station_name(first_leg["departureLocation"]),
          departure_at:       departure_at,
          arrival_station:    station_name(last_leg["arrivalLocation"]),
          arrival_at:         arrival_at,
          service_agencies:   service_agencies_for(leg_ids),
          duration_in_minutes: parse_duration(journey["duration"]),
          changeovers:        [leg_ids.size - 1, 0].max,
          products:           products_for(leg_ids),
          fares:              fares_for(journey)
        }
      end

      # ---- Fare resolution ----
      #
      # Each journey has sections → each section lists alternatives.
      # Each alternative is a pricing option with fares.
      # We collect all alternatives for a journey and flatten their fares.

      def fares_for(journey)
        section_ids = journey["sections"]
        alt_ids = section_ids.flat_map { |sid| (@sections.dig(sid, "alternatives") || []) }

        alt_ids.flat_map do |alt_id|
          alt = @alternatives[alt_id]
          next [] unless alt

          fare_ids = alt["fares"] || []
          fare_ids.map do |fare_id|
            build_fare(alt, fare_id)
          end
        end.compact
      end

      def build_fare(alternative, fare_id)
        fare = @fares_data[fare_id]
        return nil unless fare

        fare_type_id = fare["fareType"]
        fare_type    = @fare_types[fare_type_id] || {}

        comfort_class = extract_comfort_class(alternative)
        flexibility   = alternative.dig("flexibility", "name")

        price   = alternative.dig("price", "amount") || 0
        currency = alternative.dig("price", "currencyCode") || "USD"

        travel_class = extract_travel_class(fare)

        {
          name:             fare_type["name"],
          price_in_cents:   (price * 100).round,
          currency:         currency,
          flexibility:      flexibility,
          travel_class:     travel_class,
          comfort_class:    comfort_class,
          conditions:       fare_type["conditionsSummary"],
          vendor:           alternative.dig("vendorInformation", "name")
        }
      end

      # ---- Helpers ----

      def station_name(location_id)
        @locations.dig(location_id, "name") || location_id
      end

      def service_agencies_for(leg_ids)
        leg_ids.map { |lid| @legs_data.dig(lid, "carrier") }
               .uniq
               .map { |cid| @carriers.dig(cid, "name") || "thetrainline" }
      end

      def products_for(leg_ids)
        leg_ids.map { |lid| @legs_data.dig(lid, "transportMode") }
               .uniq
               .map { |mid| (@modes.dig(mid, "mode") || "train") }
      end

      # ISO 8601 duration: "PT2H55M" → 175
      def parse_duration(iso)
        return 0 unless iso
        hours   = iso[/(\d+)H/, 1].to_i
        minutes = iso[/(\d+)M/, 1].to_i
        hours * 60 + minutes
      end

      def extract_comfort_class(alternative)
        token = alternative["comfortClassCorrelationToken"] || ""
        # Token format: "flexi-first-<hash>-DB_PST" or "nonflexi-economy-<hash>-DB_PST"
        parts = token.split("-")
        return nil if parts.size < 2
        parts[1] # "first", "economy"
      end

      def extract_travel_class(fare)
        first_leg = (fare["fareLegs"] || []).first
        return nil unless first_leg
        first_leg.dig("travelClass", "name")
      end
    end
  end
end
