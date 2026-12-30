# frozen_string_literal: true
# Works out PR 3257's emails from an extract. Builds messages, never delivers them.
# usage: DATABASE_URL=.../placecal_email_sim RAILS_ENV=test bin/rails runner sim.rb extract.json template.html out.html summary.json
require 'json'
require 'net/smtp'
require 'active_support/testing/time_helpers'
include ActiveSupport::Testing::TimeHelpers
conn = ActiveRecord::Base.connection
abort 'wrong database' unless conn.current_database == 'placecal_email_sim' && Rails.env.test?
Net::SMTP.prepend(Module.new { def start(*) = raise('simulation must not send') })
ActionMailer::Base.delivery_method = :test
ActiveJob::Base.queue_adapter = :test
ENV['PARTNER_DIGEST_ENABLED'] = 'true'
src, tpl, out, summ = ARGV
D = JSON.parse(File.read(src))
def rows(k) = D[k] || []
conn.disable_referential_integrity do
  %w[email_subscription_events email_subscriptions partner_tags tags_users partners_users events calendars partners tags users].each { conn.execute("TRUNCATE #{it} CASCADE") }
  now = Time.current
  User.insert_all!(rows('users').map { |u| { id: u['id'], email: u['email'], first_name: u['first_name'], last_name: u['last_name'], role: 'citizen', sign_in_count: u['sign_in_count'], last_sign_in_at: u['last_sign_in_at'], invitation_created_at: u['invitation_created_at'], invitation_sent_at: u['invitation_sent_at'], invitation_accepted_at: u['invitation_accepted_at'], created_at: u['created_at'], updated_at: now } }, record_timestamps: false)
  rows('users').each { |u| conn.execute(ActiveRecord::Base.sanitize_sql(['UPDATE users SET role=?, invitation_token=? WHERE id=?', u['role'], ("sim-#{u['id']}" if u['invite_pending']), u['id']])) }
  Partner.insert_all!(rows('partners').map { |p| { id: p['id'], name: p['name'], slug: p['slug'], hidden: p['hidden'], created_at: p['created_at'], updated_at: p['updated_at'] } }, record_timestamps: false)
  Calendar.insert_all!(rows('calendars').map { |c| { id: c['id'], name: c['name'], organiser_id: c['organiser_id'], source: "https://example.com/#{c['id']}", calendar_state: c['calendar_state'], critical_error: c['critical_error'], last_import_at: c['last_import_at'], feed_empty_since: c['feed_empty_since'], importer_used: c['importer_used'], created_at: now, updated_at: now } }, record_timestamps: false)
  # raw timestamps are UTC, as the app stores them
  Event.insert_all!(rows('events').map { |e| { id: e['id'], organiser_id: e['organiser_id'], calendar_id: e['calendar_id'], summary: e['summary'], dtstart: "#{e['dtstart']}Z", dtend: e['dtend'] && "#{e['dtend']}Z", status: e['status'], is_active: e['is_active'], uid: "sim-#{e['id']}", created_at: now, updated_at: now } }, record_timestamps: false) if rows('events').any?
  rows('partnerships').each { |t| conn.execute(ActiveRecord::Base.sanitize_sql(["INSERT INTO tags (id,name,slug,type,created_at,updated_at) VALUES (?,?,?,'Partnership',now(),now())", t['id'], t['name'], t['slug']])) }
  tag_ids = rows('partnerships').pluck('id')
  user_ids = rows('users').pluck('id')
  rows('partner_tags').each { |r| conn.execute("INSERT INTO partner_tags (partner_id,tag_id) VALUES (#{r['partner_id'].to_i},#{r['tag_id'].to_i})") }
  rows('tags_users').each { |r| conn.execute("INSERT INTO tags_users (tag_id,user_id) VALUES (#{r['tag_id'].to_i},#{r['user_id'].to_i})") if tag_ids.include?(r['tag_id']) && user_ids.include?(r['user_id']) }
  rows('partners_users').each { |r| conn.execute("INSERT INTO partners_users (partner_id,user_id) VALUES (#{r['partner_id'].to_i},#{r['user_id'].to_i})") }
end
load Rails.root.join('db/migrate/20260612120100_seed_legacy_email_subscriptions.rb')
SeedLegacyEmailSubscriptions.new.up
pending = rows('users').to_h { [it['id'], it['invite_pending']] }
has_pw = rows('users').to_h { [it['id'], it['has_password']] }

clean = ->(s) { s.gsub(/token=[\w%=-]+/, 'token=hidden') }
people = User.where(id: User.joins(:partners).select(:id)).order(:id).map do |u|
  digest = PartnerDigest.new(u)
  secs = digest.sections
  msg = PartnerDigestMailer.digest(u, digest: digest)
  sends = secs.any? && msg.perform_deliveries
  f = []
  f << 'pending' if pending[u.id]
  f << 'never' if u.last_sign_in_at.nil? && !pending[u.id]
  f << 'dormant' if u.last_sign_in_at && u.last_sign_in_at < 2.years.ago
  f << 'many' if secs.size >= 5
  f << 'staff' if u.root? || u.national_admin? || u.email.match?(/@(gfsc\.studio|gfsc\.community|placecal\.org)\z/i)
  f << 'odd_address' if u.email.match?(/test|example|\+|noreply|no-reply/i) || !u.email.match?(URI::MailTo::EMAIL_REGEXP)
  f << 'no_name' if u.full_name.blank?
  f << 'failing' if secs.any?(&:failing?)
  f << 'nothing_on' if secs.any? && secs.none? { it.upcoming_events.any? } && secs.none?(&:failing?)
  f << 'healthy_empty' if secs.any? { it.healthy? && it.upcoming_events.empty? }
  f << 'healthy_stale' if secs.any? { it.healthy? && (it.last_import_at.nil? || it.last_import_at < 30.days.ago) }
  f << 'old_account' if digest.long_standing_account?
  f << 'no_send' if secs.empty?
  f << 'missing_copy' if msg.encoded.match?(/translation missing/i)
  html = msg.html_part.decoded.force_encoding('UTF-8')
  { id: u.id, name: u.full_name.presence, email: u.email, role: u.role.to_s, last: u.last_sign_in_at&.to_date, since: u.created_at.to_date, pw: has_pw[u.id], flags: f, sends: sends,
    subject: msg.subject, from: msg.from.first, html: clean.(html), kb: (msg.encoded.bytesize / 1024.0).round,
    blank: secs.any? && ActionController::Base.helpers.strip_tags(html).strip.empty?,
    partners: secs.map { |s| { name: s.partner.name, status: s.status, events: s.upcoming_events.size, last: s.last_import_at&.to_date, bad: s.failing_calendars.map { |c| { name: c.name, state: c.calendar_state.to_s } } } },
    hidden: u.partners.where(hidden: true).pluck(:name) }
end

# Run the scheduler's own choice of people day by day, stamping as the delivery job would
start = Date.current + 1
byid = people.index_by { it[:id] }
days = Hash.new { |h, k| h[k] = [] }
200.times do |d|
  travel_to((start + d).in_time_zone.change(hour: 10)) do
    batch = RecurringPartnerDigestJob.due_users.first(RecurringPartnerDigestJob.daily_send_cap)
    batch.each_with_index do |u, i|
      next unless byid[u.id][:sends]
      days[d + 1] << u.id
      (byid[u.id][:days] ||= []) << [d + 1, (Time.current + (i * RecurringPartnerDigestJob::STAGGER)).strftime('%-l:%M%P')]
      u.update_columns(partner_digest_last_sent_at: Time.current)
    end
  end
end
abort 'something was delivered' if ActionMailer::Base.deliveries.any?

partnerships = Partnership.order(:name).map do |p|
  q = BroadcastRecipientsQuery.new(partnership: p)
  { name: p.name, partners: q.partners_count, reach: q.users.size, eligible: q.eligible.size, senders: User.joins(:tags_users).where(tags_users: { tag_id: p.id }).distinct.count }
end
smp_p = Partner.new(id: 1, name: 'Riverside Community Hub').tap { |x| x.define_singleton_method(:new_record?) { false } }
smp_s = User.new(id: 2, first_name: 'Sam', last_name: 'Organiser', email: 'sam@example.com')
smp_u = User.new(id: 1, first_name: 'Jo', last_name: 'Bloggs', email: 'jo@example.com').tap { |x| x.define_singleton_method(:new_record?) { false } }
part = ->(m) { clean.((m.html_part || m).decoded.force_encoding('UTF-8')) }
inv = PartnerVerificationMailer.invite(smp_p, email: 'hub@example.com', invited_by: smp_s)
bc = PartnershipBroadcastMailer.broadcast(smp_u, PartnershipBroadcast.new(partnership: Partnership.new(id: 1, name: 'Millbrook Together'), sender: smp_s, subject: 'Winter network meetup', body: "Hello all,\n\nOur next meetup is on the 12th.\n\nSee you there!"))
fu = User.new(smp_u.attributes).tap { |x| x.partner_digest_last_sent_at = 90.days.ago; x.define_singleton_method(:new_record?) { false } }
ev = ->(i) { Event.new(id: i, summary: "Community lunch #{i}", dtstart: i.days.from_now.change(hour: 14)) }
sec = PartnerDigest::Section
later = PartnerDigestMailer.digest(fu, digest: PartnerDigest.new(fu, sections: [
  sec.new(partner: smp_p, status: :healthy, last_import_at: 1.hour.ago, upcoming_events: [ev.(1), ev.(2)], failing_calendars: []),
  sec.new(partner: Partner.new(id: 3, name: 'Oldtown Library'), status: :failing, last_import_at: nil, upcoming_events: [], failing_calendars: [Calendar.new(id: 1, name: 'Library events', calendar_state: :bad_source)]),
  sec.new(partner: Partner.new(id: 4, name: 'Greenfield Youth Centre'), status: :no_calendar, last_import_at: nil, upcoming_events: [], failing_calendars: [])]))
samples = [
  { t: 'Listing check-in, second time onwards', s: later.subject, h: part.(later) },
  { t: 'Partner verification invite', s: inv.subject, h: part.(inv) },
  { t: 'Partnership broadcast', s: bc.subject, h: part.(bc) }
]
sending = people.select { it[:sends] }
sections = sending.flat_map { it[:partners] }
summary = {
  taken_at: D['taken_at'], start: start, totals: D['totals'], admins: people.size, sends: sending.size, not_sent: people.size - sending.size,
  days: days.transform_values(&:size), flags: sending.flat_map { it[:flags] }.tally, blank: sending.count { it[:blank] },
  per_person: sending.map { it[:partners].size }.tally.sort.to_h, section_status: sections.map { it[:status] }.tally,
  max_kb: sending.pluck(:kb).max, bad_states: sections.flat_map { it[:bad].pluck(:state) }.tally,
  account_years: sending.map { it[:since].year }.tally.sort.to_h, commonest_account_dates: sending.pluck(:since).tally.values.max(3),
  subjects: sending.pluck(:subject).tally, invalid_accounts: User.where(id: sending.pluck(:id)).count { !it.valid? },
  invalid_reasons: User.where(id: sending.pluck(:id)).reject(&:valid?).flat_map { it.errors.attribute_names }.tally,
  partnerships: { count: partnerships.size, eligible: partnerships.sum { it[:eligible] }, biggest_reach: partnerships.pluck(:reach).max },
  partners_with_several_admins: sending.flat_map { |x| x[:partners].pluck(:name) }.tally.count { |_, n| n > 1 }
}
File.write(summ, JSON.pretty_generate(summary))
payload = { summary:, people: people.map { it.except(:id, :pw) }, partnerships:, samples: }
json = payload.to_json.gsub('</', '<\/').gsub('<!--', '<\!--')
File.write(out, File.read(tpl).sub('__DATA__') { json })
puts JSON.pretty_generate(summary)
