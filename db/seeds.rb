# Demo data for development: an owner, two "Google" accounts with no tokens
# (so nothing talks to Google), the design's calendars, and a week of events
# around today. Safe to run again: it replaces the demo accounts' contents.
unless Rails.env.development?
  puts "Seeds are for development."
  return
end

email = ENV.fetch("OWNER_EMAILS", "").split(",").first&.strip.presence || "owner@example.com"
user = User.find_or_create_by!(email:) { it.name = "Alex Demo" }

business = user.google_accounts.find_or_create_by!(email: "demo-business@example.com") { it.name = "Business (demo)" }
personal = user.google_accounts.find_or_create_by!(email: "demo-personal@example.com") { it.name = "Personal (demo)" }
[ business, personal ].each { it.calendars.destroy_all }

cal = ->(account, id, name, color, **opts) { account.calendars.create!(google_id: id, name:, color:, access_role: "owner", **opts) }
work = cal.(business, "demo-business", "Business", "#2f5bd3", primary: true)
pt_holidays = cal.(business, "pt.portuguese#holiday@group.v.calendar.google.com", "Holidays in Portugal", "#6b6b6b", access_role: "reader", all_day_blocks: true)
mine = cal.(personal, "demo-personal", "Personal", "#d4691c", primary: true)
family = cal.(personal, "demo-family", "Family", "#13836f", access_role: "reader")
es_holidays = cal.(personal, "es.spain#holiday@group.v.calendar.google.com", "Holidays in Spain", "#8a5cc2", access_role: "reader", blocks: false)
user.update!(target_calendar: work)

monday = Date.current.beginning_of_week
zone = user.zone
event = lambda do |calendar, day, from, to, title, guests: []|
  starts = zone.local(day.year, day.month, day.day, *from.split(":").map(&:to_i))
  ends = zone.local(day.year, day.month, day.day, *to.split(":").map(&:to_i))
  attendees = guests.map { |name, address| { "email" => address, "displayName" => name, "responseStatus" => "accepted" } }
  calendar.events.create!(google_id: SecureRandom.hex(8), title:, starts_at: starts, ends_at: ends, attendees:)
end
sofia = [ "Sofia Marques", "sofia@atlas.example" ]
pedro = [ "Pedro Nunes", "pedro@atlas.example" ]
marta = [ "Marta Ruiz", "marta@example.com" ]
all_day = ->(calendar, day, title) { calendar.events.create!(google_id: SecureRandom.hex(8), title:, all_day: true, starts_at: zone.local(day.year, day.month, day.day), ends_at: zone.local(day.year, day.month, day.day).advance(days: 1)) }

event.(mine, monday, "08:00", "09:00", "Gym")
event.(work, monday, "14:00", "16:00", "Proposal · Atlas project", guests: [ sofia, pedro ])
event.(work, monday - 14, "10:00", "11:00", "Atlas · kick-off", guests: [ sofia, pedro ])
event.(work, monday - 28, "15:00", "16:00", "Atlas · scope workshop", guests: [ sofia ])
all_day.(pt_holidays, monday + 1, "Restauração da Independência")
event.(family, monday + 1, "13:00", "15:00", "Family lunch")
event.(work, monday + 2, "11:00", "12:00", "Accountant · open atividade")
event.(family, monday + 2, "17:30", "18:00", "School pickup")
event.(work, monday + 3, "09:30", "12:30", "Workshop · Lumen", guests: [ marta ])
event.(family, monday + 3, "15:00", "16:00", "Dentist")
event.(work, monday + 4, "15:00", "16:00", "Invoices & admin")
event.(mine, monday + 4, "19:00", "20:00", "Dinner out")
event.(family, monday + 5, "10:00", "12:00", "Farmers market")
all_day.(es_holidays, monday + 6, "Día de la Constitución")
event.(work, monday + 7, "10:00", "11:00", "Weekly planning")
event.(work, monday + 8, "14:00", "14:45", "Proposal review · Atlas", guests: [ sofia, pedro ])
event.(mine, monday + 9, "12:30", "14:00", "Lunch with Rita")

# Saved contacts, as the People API would give them.
[ [ "Sofia Marques", "Atlas", %w[sofia@atlas.example] ], [ "Sofía Gil", "Ondas", %w[sofia.gil@ondas.example] ],
  [ "Rita Pais", nil, %w[rita@example.com rita.pais@example.org] ], [ "Inês Moura", nil, %w[ines@example.com] ] ].each_with_index do |(name, organization, emails), i|
  business.contacts.create!(resource_name: "people/demo#{i}", name:, organization:, email: emails.first, emails:)
end

user.booking_links.destroy_all
user.booking_links.create!(title: "Kick-off: Lumen website rebuild", duration_minutes: 45,
  notes: "We'll go through goals, the current site and a rough timeline.", guest_name: "Marta Ruiz", guest_email: "marta@example.com")
booked = user.booking_links.create!(title: "Intro call", duration_minutes: 30, calendar: work)
slot = (Date.current..Date.current + 10).lazy.map { Availability.new(user, it).slots_for(30).first }.find(&:itself)
Booker.new(booked).book(starts_at: slot, name: "Javier López", email: "javier@example.com", message: "Looking forward to it.", time_zone: "Europe/Madrid") if slot

puts "Demo owner #{user.email}: #{Event.count} events, #{user.booking_links.count} booking links."
