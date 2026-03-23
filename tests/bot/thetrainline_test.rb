# frozen_string_literal: true

require "minitest/autorun"
require "date"
require_relative "../../lib/bot/thetrainline"
require_relative "../../lib/bot/thetrainline/parser"

class Bot::ThetrainlineTest < Minitest::Test
  def setup
    @results = Bot::Thetrainline.find(
      "Poznan",
      "Berlin",
      DateTime.parse("2026-04-02T00:00:00")
    )
  end

  def test_returns_array
    assert_kind_of Array, @results
  end

  def test_returns_5_journeys
    assert_equal 5, @results.size
  end

  def test_segment_has_required_keys
    required_keys = %i[
      departure_station departure_at arrival_station arrival_at
      service_agencies duration_in_minutes changeovers products fares
    ]
    segment = @results.first
    required_keys.each do |key|
      assert segment.key?(key), "Missing key: #{key}"
    end
  end

  # --- First journey: Poznan Gl → Berlin Hbf (direct, 03:19–06:14) ---

  def test_first_journey_departure_station
    assert_equal "Poznan Gl", @results.first[:departure_station]
  end

  def test_first_journey_arrival_station
    assert_equal "Berlin Hbf", @results.first[:arrival_station]
  end

  def test_first_journey_departure_at
    expected = DateTime.parse("2026-04-02T03:19:00+02:00")
    assert_equal expected, @results.first[:departure_at]
  end

  def test_first_journey_arrival_at
    expected = DateTime.parse("2026-04-02T06:14:00+02:00")
    assert_equal expected, @results.first[:arrival_at]
  end

  def test_first_journey_duration
    assert_equal 175, @results.first[:duration_in_minutes]
  end

  def test_first_journey_no_changeovers
    assert_equal 0, @results.first[:changeovers]
  end

  def test_first_journey_products
    assert_equal ["train"], @results.first[:products]
  end

  def test_first_journey_has_fares
    fares = @results.first[:fares]
    assert_kind_of Array, fares
    assert fares.size >= 2, "Expected at least 2 fares, got #{fares.size}"
  end

  # --- Second journey: multi-leg with changeovers ---

  def test_multi_leg_journey_has_changeovers
    multi_leg = @results.find { |s| s[:changeovers] > 0 }
    refute_nil multi_leg, "Expected at least one journey with changeovers"
    assert_equal 2, multi_leg[:changeovers]
  end

  def test_multi_leg_journey_arrival_is_last_leg
    multi_leg = @results.find { |s| s[:changeovers] > 0 }
    assert_equal "Berlin-Lichtenberg", multi_leg[:arrival_station]
  end

  def test_multi_leg_journey_duration
    multi_leg = @results.find { |s| s[:changeovers] > 0 }
    assert_equal 235, multi_leg[:duration_in_minutes] # 3H55M
  end

  # --- Fare format tests ---

  def test_fare_has_required_keys
    fare = @results.first[:fares].first
    %i[name price_in_cents currency].each do |key|
      assert fare.key?(key), "Fare missing key: #{key}"
    end
  end

  def test_fare_price_in_cents
    fare = @results.first[:fares].first
    assert_kind_of Integer, fare[:price_in_cents]
    assert fare[:price_in_cents] > 0
  end

  def test_fare_has_name
    fare = @results.first[:fares].first
    assert_includes fare[:name], "Europa"
  end

  def test_cheapest_fare_for_direct_journey
    cheapest = @results.first[:fares].min_by { |f| f[:price_in_cents] }
    assert_equal 3414, cheapest[:price_in_cents]
    assert_equal "Super Sparpreis Europa", cheapest[:name]
  end

  def test_fare_includes_flexibility
    fare = @results.first[:fares].first
    assert %w[flexi nonflexi semiflexi].include?(fare[:flexibility]),
           "Unexpected flexibility: #{fare[:flexibility]}"
  end

  def test_fare_includes_travel_class
    fare = @results.first[:fares].first
    assert %w[First Standard].include?(fare[:travel_class]),
           "Unexpected travel_class: #{fare[:travel_class]}"
  end

  # --- All journeys depart from Poznan ---

  def test_all_depart_from_poznan
    @results.each do |segment|
      assert_equal "Poznan Gl", segment[:departure_station],
                   "Expected all to depart from Poznan Gl"
    end
  end

  # --- Journeys are sorted by departure time (by virtue of hash order) ---

  def test_departure_times_are_chronological
    times = @results.map { |s| s[:departure_at] }
    assert_equal times.sort, times
  end
end
