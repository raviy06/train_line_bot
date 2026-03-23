# frozen_string_literal: true

require "pp"
require "date"
require_relative "lib/bot/thetrainline"
require_relative "lib/bot/thetrainline/parser"

results = Bot::TrainLine.find("Poznan", "Berlin", DateTime.parse("2026-04-02T00:00:00"))

puts "=" * 80
puts "Bot::TrainLine.find(\"Poznan\", \"Berlin\", DateTime.parse(\"2026-04-02T00:00:00\"))"
puts "=" * 80
puts
puts "Found #{results.size} journeys:"
puts

results.each_with_index do |segment, i|
  puts "-" * 60
  puts "Journey #{i + 1}:"
  puts "-" * 60

  # Print segment without fares first
  display = segment.dup
  fares = display.delete(:fares)

  pp display

  puts
  puts "  Fares (#{fares.size}):"
  fares.each do |fare|
    puts "    #{fare[:name]} | #{fare[:travel_class]} | " \
         "#{fare[:flexibility]} | " \
         "$#{'%.2f' % (fare[:price_in_cents] / 100.0)} #{fare[:currency]}"
  end
  puts
end
