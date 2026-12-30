BEGIN TRANSACTION READ ONLY;
SET LOCAL statement_timeout = '60s';
SELECT json_build_object(
 'taken_at', now(),
 'partners', (SELECT json_agg(x) FROM (SELECT p.id,p.name,p.slug,p.hidden,p.is_a_place,p.created_at,p.url,p.social_links,p.public_email,p.partner_email,
   coalesce(n.name, (SELECT sn.name FROM service_areas s JOIN neighbourhoods sn ON sn.id=s.neighbourhood_id WHERE s.partner_id=p.id ORDER BY s.id LIMIT 1)) AS area,
   (SELECT max(v.created_at) FROM versions v WHERE v.item_type='Partner' AND v.item_id=p.id AND v.whodunnit IS NOT NULL) AS last_edit,
   (SELECT array_agg(t.name ORDER BY t.name) FROM partner_tags pt JOIN tags t ON t.id=pt.tag_id WHERE pt.partner_id=p.id AND t.type='Partnership') AS partnerships
   FROM partners p LEFT JOIN addresses a ON a.id=p.address_id LEFT JOIN neighbourhoods n ON n.id=a.neighbourhood_id) x),
 'events', (SELECT json_agg(x) FROM (SELECT pid, max(dtstart) FILTER (WHERE dtstart<now()) AS last, min(dtstart) FILTER (WHERE dtstart>=now()) AS next, count(*) FILTER (WHERE dtstart>=now()) AS upcoming
   FROM (SELECT organiser_id AS pid,dtstart FROM events WHERE status='scheduled' UNION ALL SELECT place_id,dtstart FROM events WHERE status='scheduled' AND place_id IS NOT NULL AND place_id<>organiser_id) e GROUP BY pid) x),
 'calendars', (SELECT json_agg(x) FROM (SELECT organiser_id AS pid,name,calendar_state AS state,last_import_at,feed_empty_since FROM calendars) x),
 'users', (SELECT json_agg(x) FROM (SELECT id,email,first_name,last_name,role,created_at,last_sign_in_at,(invitation_token IS NOT NULL) AS pending,
   (SELECT count(*) FROM neighbourhoods_users nu WHERE nu.user_id=users.id) AS areas,(SELECT count(*) FROM tags_users tu WHERE tu.user_id=users.id) AS partnerships FROM users) x),
 'partners_users', (SELECT json_agg(x) FROM (SELECT DISTINCT partner_id,user_id FROM partners_users) x)
);
ROLLBACK;
