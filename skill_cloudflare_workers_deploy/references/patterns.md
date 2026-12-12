# Patterns — script copy-paste cho migration lên Cloudflare

## 1. `scripts/import-dump.mjs` — sinh migration D1 từ dump SQLite

Dùng khi DB thật nằm trong file `.db` tải từ server. Ghi `DELETE` + `INSERT` (idempotent),
giữ đúng tên cột, rewrite URL domain cũ thành tương đối, copy `sqlite_sequence`.

```js
#!/usr/bin/env node
import { DatabaseSync } from 'node:sqlite';
import { existsSync } from 'node:fs';

const dbPath = process.argv[2];
if (!dbPath || !existsSync(dbPath)) {
  console.error('Cach dung: node scripts/import-dump.mjs <path/to/app.db>');
  process.exit(1);
}

const TABLES = ['users', 'demo_videos', 'partners', 'site_config', 'submissions'];
const OLD_ORIGIN = /https?:\/\/(?:www\.)?old-domain\.com\/api\/v1\/upload-file\//g;
const NEW_ORIGIN = '/api/v1/upload-file/';

const db = new DatabaseSync(dbPath, { readOnly: true });

function literal(v) {
  if (v === null || v === undefined) return 'NULL';
  if (typeof v === 'number' || typeof v === 'bigint') return String(v);
  if (v instanceof Uint8Array) return `X'${Buffer.from(v).toString('hex')}'`;
  return "'" + String(v).replace(OLD_ORIGIN, NEW_ORIGIN).replace(/'/g, "''") + "'";
}

const out = ['-- Migration: dong bo du lieu THAT tu ' + dbPath, ''];

for (const table of TABLES) {
  const rows = db.prepare(`SELECT * FROM ${table}`).all();
  const cols = rows.length ? Object.keys(rows[0]) : [];
  out.push(`-- ${table} (${rows.length} records)`);
  out.push(`DELETE FROM ${table};`);
  if (rows.length) {
    const values = rows.map((r) => `(${cols.map((c) => literal(r[c])).join(', ')})`);
    out.push(`INSERT INTO ${table} (${cols.join(', ')}) VALUES`);
    out.push(values.join(',\n') + ';');
  }
  out.push('');
}

// AUTOINCREMENT: khong cap lai id da dung
try {
  for (const s of db.prepare('SELECT name, seq FROM sqlite_sequence').all()) {
    out.push(`DELETE FROM sqlite_sequence WHERE name = ${literal(s.name)};`);
    out.push(`INSERT INTO sqlite_sequence (name, seq) VALUES (${literal(s.name)}, ${literal(s.seq)});`);
  }
} catch { /* dump khong co sqlite_sequence */ }

db.close();
process.stdout.write(out.join('\n'));
```

**Không** thêm `BEGIN;` / `COMMIT;` — D1 từ chối:
`To execute a transaction, please use the state.storage.transaction() ... APIs`.

## 2. Copy file upload lên R2

```bash
unzip -q -j _DATA_SERVER/download.zip -d _tmp/files
for f in _tmp/files/*; do
  n=$(basename "$f")
  case "${n##*.}" in
    png|PNG) t=image/png ;;
    jpg|JPG|jpeg|JPEG) t=image/jpeg ;;
    webp|WEBP) t=image/webp ;;
    gif) t=image/gif ;;
    svg) t=image/svg+xml ;;
    mp4) t=video/mp4 ;;
    *) t=application/octet-stream ;;
  esac
  npx --no-install wrangler r2 object put "myapp-uploads/uploads/$n" \
    --file "$f" --content-type "$t" --remote
done
```

## 3. So khớp data từng dòng (nguồn ↔ D1 local)

```bash
D1=$(find .wrangler -path "*d1*" -name "*.sqlite" ! -name "metadata.sqlite" | head -1)
node --input-type=module -e '
import { DatabaseSync } from "node:sqlite";
const src = new DatabaseSync("_DATA_SERVER/app.db", { readOnly: true });
const d1  = new DatabaseSync(process.argv[1], { readOnly: true });
const norm = (rows) => rows.map(r => JSON.stringify(Object.fromEntries(
  Object.keys(r).sort().map(k => [k, r[k] === null ? "<null>" : String(r[k])])))).sort();
let ok = true;
for (const t of ["users","submissions","demo_videos","partners","site_config"]) {
  const a = norm(src.prepare(`select * from ${t}`).all());
  const b = norm(d1.prepare(`select * from ${t}`).all());
  const same = a.length === b.length && a.every((x, i) => x === b[i]);
  if (!same) ok = false;
  console.log(t.padEnd(18), a.length, "/", b.length, same ? "MATCH" : "DIFF");
}
console.log(ok ? "=> KHOP 100%" : "=> CON LECH");
' "$D1"
```

## 4. So API site cũ ↔ site mới (bỏ domain + thứ tự key)

```js
const canon = (v) => Array.isArray(v) ? v.map(canon)
  : (v && typeof v === 'object')
    ? Object.fromEntries(Object.keys(v).sort().map(k => [k, canon(v[k])]))
    : v;
const strip = (v) => typeof v === 'string'
  ? v.replace(/https?:\/\/old-domain\.com\/api\/v1\/upload-file\//g, '/api/v1/upload-file/').replace(/\?v=\d+/g, '')
  : Array.isArray(v) ? v.map(strip)
  : (v && typeof v === 'object') ? Object.fromEntries(Object.entries(v).map(([k, x]) => [k, strip(x)]))
  : v;

canon(strip(live)) === canon(strip(local));   // phải true
```

## 5. Kiểm layout bằng DOM (không cần ảnh)

```js
const fp = (el) => {
  const r = el.getBoundingClientRect(), c = getComputedStyle(el);
  return [r.x, r.y, r.width, r.height, c.display,
          c.paddingLeft, c.marginLeft, c.textAlign, c.fontSize, c.color].map(Math.round).join('|');
};
({
  h1: fp(document.querySelector('h1')),
  heroGrid: fp(document.querySelector('[class*="max-w-7xl"][class*="grid"]')),
  nav: fp(document.querySelector('nav [class*="max-w-7xl"]')),
  firstImg: fp(document.querySelector('img')),
  scrollHeight: document.documentElement.scrollHeight,
});
```

Chạy cùng một snippet trên site cũ và site mới; khác nhau ⇒ tìm field lệch.
Dấu hiệu dính lề do reset CSS: `paddingLeft = "0px"` dù class có `px-6`.

## 6. Wrangler trong sandbox/CI (EPERM `~/Library/Preferences/.wrangler`)

```bash
export HOME="$PWD/.fakehome"
export WRANGLER_HOME="$PWD/.wrangler-home"
export WRANGLER_LOG_PATH="$WRANGLER_HOME/logs"
mkdir -p "$HOME" "$WRANGLER_HOME" "$WRANGLER_LOG_PATH"
```

`wrangler` 4.x vẫn dùng `$HOME` cho registry (`~/Library/Preferences/.wrangler/registry`)
nên phải override cả `HOME`; chỉ `WRANGLER_HOME` là không đủ.

## 7. Deploy khi R2 chưa bật (giữ site sống)

Sinh config tạm không có `r2_buckets`, deploy, rồi xoá:

```bash
python3 - <<'PY'
import re
lines = open('wrangler.jsonc').read().splitlines(keepends=True)
out, skip, depth = [], False, 0
for ln in lines:
    if not skip and re.match(r'\s*"r2_buckets"\s*:', ln):
        skip = True; depth = ln.count('[') - ln.count(']')
        if depth <= 0: skip = False
        continue
    if skip:
        depth += ln.count('[') - ln.count(']')
        if depth <= 0: skip = False
        continue
    out.append(ln)
open('wrangler.nor2.jsonc', 'w').write(''.join(out))
PY
npx wrangler deploy -c wrangler.nor2.jsonc
rm -f wrangler.nor2.jsonc
```
