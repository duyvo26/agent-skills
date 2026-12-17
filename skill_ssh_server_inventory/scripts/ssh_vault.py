#!/usr/bin/env python3
"""SSH vault for a project: encrypt/decrypt server info with a per-project key."""
import argparse, os, sys, base64, secrets, subprocess, datetime
from pathlib import Path

try:
    from cryptography.hazmat.primitives.ciphers.aead import AESGCM
except Exception:
    print("ERROR: missing 'cryptography' package. Install: pip install cryptography", file=sys.stderr)
    sys.exit(1)

def vault_dir(root): return Path(root) / ".ssh-vault"
def key_path(root): return vault_dir(root) / "vault.key"
def data_path(root): return vault_dir(root) / "servers.md.enc"

def in_git(root):
    return (Path(root) / ".git").exists() or subprocess.run(
        ["git", "-C", str(root), "rev-parse", "--is-inside-work-tree"],
        capture_output=True).returncode == 0

def ensure_gitignore(root):
    gi = Path(root) / ".gitignore"
    lines = gi.read_text().splitlines() if gi.exists() else []
    changed = False
    for pat in (".ssh-vault/", "vault.key"):
        if pat not in lines:
            lines.append(pat); changed = True
    if changed:
        gi.write_text("\n".join(lines) + "\n")
    gdir = Path.home() / ".config" / "git"
    gdir.mkdir(parents=True, exist_ok=True)
    gignore = gdir / "ignore"
    glines = gignore.read_text().splitlines() if gignore.exists() else []
    gchanged = False
    for pat in (".ssh-vault/", "vault.key"):
        if pat not in glines:
            glines.append(pat); gchanged = True
    if gchanged:
        gignore.write_text("\n".join(glines) + "\n")

def check_safe(root):
    if not in_git(root):
        return
    for rel in (".ssh-vault/servers.md.enc", ".ssh-vault/vault.key"):
        r = subprocess.run(["git", "-C", str(root), "ls-files", "--error-unmatch", rel], capture_output=True)
        if r.returncode == 0:
            print(f"ERROR: {rel} is tracked by git. Aborting.", file=sys.stderr); sys.exit(1)
    for rel in (".ssh-vault/servers.md.enc", ".ssh-vault/vault.key"):
        r = subprocess.run(["git", "-C", str(root), "check-ignore", "-q", rel])
        if r.returncode != 0:
            print(f"ERROR: {rel} is not gitignored. Aborting.", file=sys.stderr); sys.exit(1)

def load_key(root):
    p = key_path(root)
    if not p.exists():
        print("ERROR: vault.key not found. Run init first.", file=sys.stderr); sys.exit(1)
    return bytes.fromhex(p.read_text().strip())

def encrypt(root, plaintext):
    key = load_key(root)
    aes = AESGCM(key)
    nonce = secrets.token_bytes(12)
    ct = aes.encrypt(nonce, plaintext, None)
    payload = base64.b64encode(nonce + ct).decode()
    data_path(root).write_text(payload + "\n")
    os.chmod(data_path(root), 0o600)

def decrypt(root):
    p = data_path(root)
    if not p.exists():
        print("ERROR: servers.md.enc not found. Run init first.", file=sys.stderr); sys.exit(1)
    raw = base64.b64decode(p.read_text().strip())
    nonce, ct = raw[:12], raw[12:]
    aes = AESGCM(load_key(root))
    return aes.decrypt(nonce, ct, None)

def parse_sections(md):
    sections = []
    cur = None
    for line in md.splitlines():
        if line.startswith("## "):
            if cur: sections.append(cur)
            cur = {"title": line[3:].strip(), "lines": [line]}
        else:
            if cur is None:
                cur = {"title": None, "lines": []}
            cur["lines"].append(line)
    if cur: sections.append(cur)
    return sections

def cmd_init(args):
    root = Path(args.project).resolve()
    vd = vault_dir(root)
    vd.mkdir(parents=True, exist_ok=True)
    os.chmod(vd, 0o700)
    kp = key_path(root)
    if not kp.exists():
        kp.write_text(secrets.token_bytes(32).hex())
        os.chmod(kp, 0o600)
    ensure_gitignore(root)
    check_safe(root)
    dp = data_path(root)
    if not dp.exists():
        template = "# SSH Servers — " + root.name + "\n\n" + """<!-- Mã hoá AES-256-GCM bằng vault.key của dự án. Không commit/push/upload. -->

## <alias>
- Host:
- Port: 22
- User:
- Auth: key <đường dẫn, vd ~/.ssh/id_ed25519> | alias <host trong ~/.ssh/config> | password: <mật khẩu>
- Mô tả (dùng để làm gì):
- Ứng dụng / dịch vụ:
- Domain / panel:
- Ghi chú:
- Cập nhật: {date}
""".format(date=datetime.date.today().isoformat())
        encrypt(root, template.encode())
    print(f"Initialized SSH vault at {vd}")
    print(f"  key:  {kp} (chmod 600)")
    print(f"  data: {dp} (chmod 600)")

def cmd_encrypt(args):
    root = Path(args.project).resolve()
    vault_dir(root).mkdir(parents=True, exist_ok=True)
    ensure_gitignore(root)
    check_safe(root)
    plaintext = sys.stdin.buffer.read()
    encrypt(root, plaintext)
    print(f"Encrypted -> {data_path(root)}")

def cmd_decrypt(args):
    root = Path(args.project).resolve()
    sys.stdout.buffer.write(decrypt(root))
    sys.stdout.buffer.flush()

def cmd_list(args):
    root = Path(args.project).resolve()
    md = decrypt(root).decode()
    for sec in parse_sections(md):
        if not sec["title"] or sec["title"].startswith("<"):
            continue
        purpose = ""
        for l in sec["lines"]:
            low = l.strip().lower()
            if (low.startswith("- mô tả") or low.startswith("- mo ta")
                    or low.startswith("- mục đích:") or low.startswith("- muc dich:")):
                purpose = l.split(":", 1)[-1].strip()
        print(f"- {sec['title']}" + (f" — {purpose}" if purpose else ""))

def cmd_get(args):
    root = Path(args.project).resolve()
    md = decrypt(root).decode()
    for sec in parse_sections(md):
        if sec["title"] and sec["title"].lower() == args.alias.lower():
            print("\n".join(sec["lines"]))
            return
    print(f"ERROR: alias '{args.alias}' not found.", file=sys.stderr)
    sys.exit(1)

def main():
    p = argparse.ArgumentParser(prog="ssh_vault.py")
    sub = p.add_subparsers(dest="cmd", required=True)
    for name, fn, help in [("init", cmd_init, "Init vault"), ("encrypt", cmd_encrypt, "Encrypt stdin"),
                           ("decrypt", cmd_decrypt, "Decrypt to stdout"), ("list", cmd_list, "List aliases"),
                           ("get", cmd_get, "Get alias entry")]:
        sp = sub.add_parser(name, help=help)
        sp.add_argument("--project", default=".", help="Project root")
        if name == "get":
            sp.add_argument("alias")
        sp.set_defaults(func=fn)
    args = p.parse_args()
    args.func(args)

if __name__ == "__main__":
    main()

