#!/usr/bin/env python3
"""Wi-Fi helper for the material shell. Wraps nmcli and prints JSON.

    wifi.py list                 radio state, wifi device, networks in range
    wifi.py connect              reads ONE line of JSON on stdin (see connect())
    wifi.py forget UUID          delete a saved profile
    wifi.py disconnect           disconnect the wifi device
    wifi.py rescan               ask NetworkManager for a fresh scan
    wifi.py radio on|off

Secrets (passwords, keys) never go on a command line, where any local process
could read them from /proc: they are piped to `nmcli connection edit`.
"""
import json
import re
import subprocess
import sys


def nm(*args, stdin=None, timeout=90):
    try:
        p = subprocess.run(["nmcli", *args], input=stdin, capture_output=True,
                           text=True, timeout=timeout)
        return p.returncode, p.stdout, p.stderr
    except subprocess.TimeoutExpired:
        return 1, "", "Error: timed out waiting for NetworkManager"


def split_terse(line):
    """Split one line of `nmcli -t` output (':' separated, '\\:' and '\\\\' escaped)."""
    out, cur, i = [], [], 0
    while i < len(line):
        c = line[i]
        if c == "\\" and i + 1 < len(line):
            cur.append(line[i + 1])
            i += 2
            continue
        if c == ":":
            out.append("".join(cur))
            cur = []
        else:
            cur.append(c)
        i += 1
    out.append("".join(cur))
    return out


def rows(*args):
    rc, out, _ = nm("-t", *args)
    return [split_terse(l) for l in out.splitlines() if l] if rc == 0 else []


def wifi_device():
    for dev, typ, *_ in rows("-f", "DEVICE,TYPE", "device"):
        if typ == "wifi":
            return dev
    return ""


def clean_error(text):
    for line in text.splitlines():
        line = line.strip()
        if line and not line.startswith("Hint:"):
            return re.sub(r"^Error:\s*", "", line)
    return "Unknown error"


# Security kinds used by the UI (and connect()):
#   none   open network             owe     Enhanced Open (OWE)
#   wep    static WEP               psk     WPA/WPA2 Personal
#   sae    WPA3 Personal            leap    Cisco LEAP
#   dynwep Dynamic WEP (802.1X)     eap     WPA/WPA2/WPA3 Enterprise
#   eap192 WPA3 Enterprise 192-bit
def security_kind(security, wpa, rsn):
    flags = set(f"{wpa} {rsn}".replace("(none)", "").split())
    if "eap_suite_b_192" in flags:
        return "eap192"
    if "802.1X" in flags:
        return "eap"
    if "psk" in flags:          # also WPA2/WPA3 transition networks
        return "psk"
    if "sae" in flags:
        return "sae"
    if "owe" in flags:
        return "owe"
    if "802.1X" in security:
        return "dynwep"
    if "WEP" in security:
        return "wep"
    return "none"


def saved_profiles():
    """{uuid: {ssid, name, ts}} for every saved wifi profile."""
    out = {}
    for u, typ, name, ts in rows("-f", "UUID,TYPE,NAME,TIMESTAMP", "connection", "show"):
        if typ != "802-11-wireless":
            continue
        rc, o, _ = nm("-g", "802-11-wireless.ssid", "connection", "show", "uuid", u)
        ssid = "".join(split_terse(o.rstrip("\n"))) if rc == 0 else name
        out[u] = {"ssid": ssid, "name": name, "ts": int(ts or 0)}
    return out


def cmd_list():
    rc, o, _ = nm("radio", "wifi")
    enabled = o.strip() == "enabled"
    dev = wifi_device()

    active = {}  # uuid -> state
    for u, typ, d, state in rows("-f", "UUID,TYPE,DEVICE,STATE", "connection", "show", "--active"):
        if typ == "802-11-wireless":
            active[u] = state

    saved = saved_profiles()
    by_ssid = {}
    for u, p in sorted(saved.items(), key=lambda kv: kv[1]["ts"]):
        by_ssid[p["ssid"]] = u   # newest profile wins

    nets = {}
    if enabled:
        for f in rows("-f", "IN-USE,SSID,SECURITY,WPA-FLAGS,RSN-FLAGS,SIGNAL,FREQ",
                      "device", "wifi", "list", "--rescan", "no"):
            if len(f) < 7 or not f[1]:
                continue        # hidden networks have no SSID
            inuse, ssid, sec, wpa, rsn, sig, freq = f[:7]
            sig = int(sig or 0)
            mhz = int((freq.split() or ["0"])[0] or 0)
            band = "6 GHz" if mhz >= 5925 else "5 GHz" if mhz >= 4900 else "2.4 GHz"
            n = nets.get(ssid)
            if n is None:
                n = nets[ssid] = {"ssid": ssid, "signal": sig, "security": sec,
                                  "kind": security_kind(sec, wpa, rsn), "bands": [],
                                  "inUse": False}
            elif sig > n["signal"]:
                n["signal"], n["security"] = sig, sec
                n["kind"] = security_kind(sec, wpa, rsn)
            if band not in n["bands"]:
                n["bands"].append(band)
            n["inUse"] = n["inUse"] or inuse == "*"

    out = []
    for n in nets.values():
        uuid = by_ssid.get(n["ssid"], "")
        # an active profile for this SSID beats the newest one
        for u, p in saved.items():
            if p["ssid"] == n["ssid"] and u in active:
                uuid = u
        state = active.get(uuid, "")
        n["saved"] = uuid
        n["state"] = "connected" if state == "activated" or n["inUse"] else \
                     "connecting" if state == "activating" else ""
        n["bands"].sort()
        out.append(n)
    out.sort(key=lambda n: (n["state"] != "connected", n["state"] != "connecting",
                            not n["saved"], -n["signal"]))
    print(json.dumps({"enabled": enabled, "device": dev, "networks": out}))


def build_profile(req):
    """Return (nmcli `connection add` settings, [(property, secret)])."""
    kind = req.get("kind", "none")
    s, secrets = [], []
    sec = "802-11-wireless-security."
    x = "802-1x."

    def opt(prop, val):
        if val not in (None, ""):
            s.extend([prop, str(val)])

    if req.get("hidden"):
        s += ["802-11-wireless.hidden", "yes"]

    if kind == "none":
        pass
    elif kind == "owe":
        s += [sec + "key-mgmt", "owe"]
    elif kind == "wep":
        idx = int(req.get("wepIndex", 0))
        s += [sec + "key-mgmt", "none",
              sec + "wep-key-type", "2" if req.get("wepKeyType") == "passphrase" else "1",
              sec + "wep-tx-keyidx", str(idx),
              sec + "auth-alg", "shared" if req.get("wepAuth") == "shared" else "open"]
        secrets.append((sec + f"wep-key{idx}", req.get("password", "")))
    elif kind in ("psk", "sae"):
        s += [sec + "key-mgmt", "wpa-psk" if kind == "psk" else "sae"]
        secrets.append((sec + "psk", req.get("password", "")))
    elif kind == "leap":
        s += [sec + "key-mgmt", "ieee8021x", sec + "auth-alg", "leap",
              sec + "leap-username", req.get("identity", "")]
        secrets.append((sec + "leap-password", req.get("password", "")))
    elif kind in ("eap", "eap192", "dynwep"):
        km = {"eap": "wpa-eap", "eap192": "wpa-eap-suite-b-192", "dynwep": "ieee8021x"}[kind]
        s += [sec + "key-mgmt", km]
        if kind == "eap192":
            s += [sec + "pmf", "required"]
        eap = "tls" if kind == "eap192" else req.get("eap", "peap")
        s += [x + "eap", eap]
        opt(x + "identity", req.get("identity"))
        if eap in ("peap", "ttls", "fast"):
            opt(x + "anonymous-identity", req.get("anonIdentity"))
        if eap in ("peap", "ttls", "tls"):
            if req.get("caCert"):
                s += [x + "ca-cert", req["caCert"]]
            elif req.get("systemCa"):
                s += [x + "system-ca-certs", "yes"]
            opt(x + "domain-suffix-match", req.get("domain"))
        if eap == "peap":
            if req.get("peapVer") in ("0", "1"):
                s += [x + "phase1-peapver", req["peapVer"]]
            s += [x + "phase2-auth", req.get("phase2") or "mschapv2"]
        elif eap == "ttls":
            p2 = req.get("phase2") or "mschapv2"
            if p2.startswith("eap-"):
                s += [x + "phase2-autheap", p2[4:]]
            else:
                s += [x + "phase2-auth", p2]
        elif eap == "fast":
            s += [x + "phase1-fast-provisioning", str(req.get("fastProvisioning", "1")),
                  x + "phase2-auth", req.get("phase2") or "mschapv2"]
            opt(x + "pac-file", req.get("pacFile"))
        if eap == "tls":
            opt(x + "client-cert", req.get("clientCert"))
            opt(x + "private-key", req.get("privateKey"))
            if req.get("keyPassword"):
                secrets.append((x + "private-key-password", req["keyPassword"]))
        else:
            secrets.append((x + "password", req.get("password", "")))
    else:
        raise ValueError(f"unknown security type {kind!r}")
    return s, secrets


def activate(uuid, dev):
    args = ["-w", "60", "connection", "up", "uuid", uuid]
    if dev:
        args += ["ifname", dev]
    return nm(*args, timeout=90)


def connect(req):
    dev = wifi_device()

    # 1. Saved profile: just bring it up.
    if req.get("uuid"):
        rc, o, e = activate(req["uuid"], dev)
        return {"ok": rc == 0, "error": "" if rc == 0 else clean_error(e or o)}

    ssid = req.get("ssid", "")
    if not ssid:
        return {"ok": False, "error": "Network name is required"}
    try:
        settings, secrets = build_profile(req)
    except ValueError as ex:
        return {"ok": False, "error": str(ex)}

    names = {n for _, n in rows("-f", "UUID,NAME", "connection", "show")}
    name, i = ssid, 2
    while name in names:
        name, i = f"{ssid} ({i})", i + 1

    # 2. Create the profile (no secrets in argv).
    rc, o, e = nm("connection", "add", "type", "wifi", "con-name", name,
                  "ifname", dev or "*", "ssid", ssid, "autoconnect", "yes", *settings)
    m = re.search(r"\(([0-9a-f-]{36})\)", o)
    if rc != 0 or not m:
        return {"ok": False, "error": clean_error(e or o)}
    uuid = m.group(1)

    # 3. Secrets through stdin.
    if secrets:
        script = "".join(f"set {p} {v}\n" for p, v in secrets if v != "") + "save persistent\nquit\n"
        rc, o, e = nm("connection", "edit", "uuid", uuid, stdin=script)
        err = [l for l in (o + e).splitlines() if l.strip().lower().startswith("error")]
        if rc != 0 or err:
            nm("connection", "delete", "uuid", uuid)
            return {"ok": False, "error": clean_error("\n".join(err) or e or o)}

    # 4. Connect; drop the new profile if that fails, else drop older duplicates.
    rc, o, e = activate(uuid, dev)
    if rc != 0:
        nm("connection", "delete", "uuid", uuid)
        return {"ok": False, "error": clean_error(e or o)}
    for u, p in saved_profiles().items():
        if u != uuid and p["ssid"] == ssid:
            nm("connection", "delete", "uuid", u)
    return {"ok": True, "error": ""}


def main():
    cmd = sys.argv[1] if len(sys.argv) > 1 else "list"
    if cmd == "list":
        cmd_list()
    elif cmd == "connect":
        try:
            req = json.loads(sys.stdin.readline() or "{}")
        except json.JSONDecodeError as ex:
            req, res = None, {"ok": False, "error": f"bad request: {ex}"}
        if req is not None:
            res = connect(req)
        print(json.dumps(res))
    elif cmd == "forget" and len(sys.argv) > 2:
        rc, o, e = nm("connection", "delete", "uuid", sys.argv[2])
        print(json.dumps({"ok": rc == 0, "error": "" if rc == 0 else clean_error(e or o)}))
    elif cmd == "disconnect":
        dev = wifi_device()
        rc, o, e = nm("device", "disconnect", dev) if dev else (1, "", "No wifi device")
        print(json.dumps({"ok": rc == 0, "error": "" if rc == 0 else clean_error(e or o)}))
    elif cmd == "rescan":
        nm("device", "wifi", "rescan")
        print(json.dumps({"ok": True, "error": ""}))
    elif cmd == "radio" and len(sys.argv) > 2:
        rc, o, e = nm("radio", "wifi", "on" if sys.argv[2] == "on" else "off")
        print(json.dumps({"ok": rc == 0, "error": "" if rc == 0 else clean_error(e or o)}))
    else:
        print(__doc__, file=sys.stderr)
        sys.exit(2)


if __name__ == "__main__":
    main()
