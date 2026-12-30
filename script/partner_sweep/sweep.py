"""Usage: python3 -I sweep.py extract.json page.html out.html summary.json   Read-only link and DNS checks, then a page."""
import collections, concurrent.futures as cf, datetime as dt, json, re, subprocess, sys, urllib.parse as up

src, tpl, out, summ = sys.argv[1:5]
D = json.load(open(src, encoding='utf-8'))
NOW = dt.datetime.fromisoformat(D['taken_at'].replace('Z', '+00:00')).replace(tzinfo=None)
SOCIAL = ('facebook.com', 'instagram.com', 'twitter.com', 'x.com', 'linkedin.com', 'tiktok.com')
PARKED = re.compile(r'domain (name )?(is|may be) for sale|buy this domain|sedoparking|hugedomains|parkingcrew|this domain has expired|account (has been )?suspended|domain isn.t connected|website (is )?no longer available|site not found|this site is currently unavailable', re.I)
date = lambda s: s and dt.datetime.fromisoformat(s.replace('Z', '+00:00')).replace(tzinfo=None)
days = lambda s: (NOW - date(s)).days if s else None
host = lambda u: (up.urlsplit(u).hostname or '').removeprefix('www.')

def curl(url):
    r = subprocess.run(['curl', '-sSL', '--compressed', '-m', '20', '--connect-timeout', '8', '--max-redirs', '8', '--max-filesize', '8000000',
        '--proto', '=http,https', '--proto-redir', '=http,https', '-A', 'Mozilla/5.0 (compatible; link-check)', '-w', '\n%{http_code} %{url_effective}', '--', url], capture_output=True)
    body, _, tail = r.stdout.decode('utf-8', 'replace').rpartition('\n')
    code, _, final = tail.partition(' ')
    return r.returncode, int(code or 0), final or url, body

def site(url):
    url = url.strip()
    if not re.match(r'https?://', url, re.I): url = 'https://' + url
    if not host(url): return 'broken', "isn't a web address"
    if any(host(url) == s or host(url).endswith('.' + s) for s in SOCIAL): return 'unknown', "is a social media page, which can't be tested"
    for _ in range(2):
        rc, code, final, body = curl(url)
        if rc == 0 and code < 500: break
    if rc in (60, 51, 35): return 'unknown', 'has a security certificate problem'
    if rc == 6: return 'broken', "address doesn't exist any more"
    if rc in (7, 28, 52, 56): return 'unknown', "didn't answer"
    if rc not in (0, 63): return 'unknown', f"couldn't be loaded (curl {rc})"
    if code in (404, 410): return 'broken', f'page is missing ({code})'
    if code in (401, 403, 405, 406, 429, 999): return 'unknown', f'blocks automatic checks ({code})'
    if code >= 400: return 'broken' if code >= 500 else 'unknown', f'gives an error ({code})'
    if len(body) < 60000 and PARKED.search(body): return 'broken', 'looks parked, expired or suspended'
    if host(final) != host(url): return 'ok', f'works, but goes to {host(final)}'
    return 'ok', 'works'

def dig(domain, kind):
    r = subprocess.run(['dig', '+time=4', '+tries=2', domain, kind], capture_output=True, text=True)
    st = re.search(r'status: (\w+)', r.stdout)
    return (st.group(1) if st else 'FAIL'), re.search(r'^[^;\s]\S*\s+\d+\s+IN\s+' + kind, r.stdout, re.M) is not None

def mail(domain):
    if not re.fullmatch(r'[a-z0-9.-]+\.[a-z]{2,}', domain): return 'broken'
    st, mx = dig(domain, 'MX')
    if mx: return 'ok'
    if st == 'NXDOMAIN': return 'broken'
    if st != 'NOERROR': return 'unknown'
    st, a = dig(domain, 'A')
    return 'ok' if a else 'broken' if st == 'NOERROR' else 'unknown'

P, U = D['partners'] or [], D['users'] or []
dom = lambda e: (e or '').strip().lower().rpartition('@')[2]
urls = {p['url'].strip() for p in P if (p['url'] or '').strip()}
doms = {dom(e) for e in [u['email'] for u in U] + [p['public_email'] for p in P] + [p['partner_email'] for p in P] if e}
with cf.ThreadPoolExecutor(16) as ex:
    fs, fm = {u: ex.submit(site, u) for u in urls}, {d: ex.submit(mail, d) for d in doms}
    S, M = {u: f.result() for u, f in fs.items()}, {d: f.result() for d, f in fm.items()}

ev = {e['pid']: e for e in D['events'] or []}
cals, admins, manages = (collections.defaultdict(list) for _ in range(3))
for c in D['calendars'] or []: cals[c['pid']].append(c)
byu, byp = {u['id']: u for u in U}, {p['id']: p for p in P}
for x in D['partners_users'] or []:
    if x['partner_id'] in byp and x['user_id'] in byu: admins[x['partner_id']].append(byu[x['user_id']]); manages[x['user_id']].append(byp[x['partner_id']])
same = collections.defaultdict(list)
for p in P:
    if (p['url'] or '').strip():
        s = up.urlsplit(p['url'].strip().lower() if '://' in p['url'] else 'https://' + p['url'].strip().lower())
        same[((s.hostname or '').removeprefix('www.'), s.path.rstrip('/'), s.query)].append(p)
twins = {p['id']: [q['name'] for q in g if q is not p] for g in same.values() for p in g if len(g) > 1}
who = lambda u: ' '.join(filter(None, [u['first_name'], u['last_name']])) or u['email']

def partner(p):
    e, cs, ad = ev.get(p['id'], {}), cals[p['id']], admins[p['id']]
    st, note = S.get((p['url'] or '').strip(), ('none', ''))
    signin = max((u['last_sign_in_at'] for u in ad if u['last_sign_in_at']), default=None)
    bad = [m for m in dict.fromkeys(x for x in (p['public_email'], p['partner_email']) if x) if M[dom(m)] == 'broken']
    recent = lambda s, n: s is not None and days(s) <= n
    life = [t for ok, t in [(e.get('upcoming'), 'has events coming up'), (recent(e.get('last'), 180), 'had an event in the past 6 months'), (recent(signin, 365), 'an admin signed in this past year'), (recent(p['last_edit'], 365), 'someone edited it this past year'), (recent(p['created_at'], 365), 'was added this past year')] if ok]
    worry = [t for ok, t in [(st == 'broken', f'Website {note}'), (bad, "Contact email's domain can't receive mail"), (any(c['state'] in ('error', 'bad_source') for c in cs), 'Calendar feed is broken'), (p['id'] in twins, 'Same website as ' + ', '.join(twins.get(p['id'], [])[:3])), (not ad, 'No admin'), (p['hidden'], 'Hidden')] if ok]
    dead = st == 'broken' or bool(bad)
    group = 'active' if life and not dead else 'mixed' if life else 'gone' if dead else 'quiet'
    return dict(id=p['id'], name=p['name'], slug=p['slug'], hidden=p['hidden'], area=p['area'], ps=p['partnerships'] or [], url=p['url'], site=st, note=note, social=[l for l in p['social_links'] or [] if re.match(r'https?://', l)], since=p['created_at'][:10],
        last=(e.get('last') or '')[:10], next=(e.get('next') or '')[:10], up=e.get('upcoming', 0), signin=(signin or '')[:10], edit=(p['last_edit'] or '')[:10], admins=[who(u) for u in ad], life=life, worry=worry, group=group)

def user(u):
    ms, d = manages[u['id']], days(u['last_sign_in_at'])
    other = u['role'] in ('root', 'national_admin', 'editor') or u['areas'] or u['partnerships']
    worry = [t for ok, t in [(M[dom(u['email'])] == 'broken', "Email domain can't receive mail"), (u['pending'], 'Never accepted invitation'), (not u['pending'] and d is None, 'Never signed in'), (d is not None and d > 730, 'Not signed in for 2 years'), (not ms and not other, 'Looks after nothing')] if ok]
    group = 'gone' if M[dom(u['email'])] == 'broken' else 'nothing' if not ms and not other else 'active' if d is not None and d <= 365 else 'quiet'
    return dict(id=u['id'], name=who(u), email=u['email'], role=u['role'], since=u['created_at'][:10], signin=(u['last_sign_in_at'] or '')[:10], partners=[m['name'] for m in ms], areas=u['areas'], ps=u['partnerships'], worry=worry, group=group)

R = dict(taken=D['taken_at'], partners=[partner(p) for p in P], users=[user(u) for u in U])
c = lambda xs: dict(collections.Counter(xs))
summary = dict(partners=len(P), users=len(U), partner_groups=c(p['group'] for p in R['partners']), user_groups=c(u['group'] for u in R['users']), sites=c(p['site'] for p in R['partners']), site_notes=c(re.sub(r'goes to .*', 'goes elsewhere', p['note']) for p in R['partners'] if p['note']),
    partner_flags=c(w.split(' as ')[0] for p in R['partners'] for w in p['worry']), user_flags=c(w for u in R['users'] for w in u['worry']), mail_domains=c(M.values()))
json.dump(summary, open(summ, 'w'), indent=1)
page = open(tpl, encoding='utf-8').read()
open(out, 'w', encoding='utf-8').write(page.replace('__DATA__', json.dumps(R).replace('<', '\\u003c')))
print(json.dumps(summary, indent=1))
