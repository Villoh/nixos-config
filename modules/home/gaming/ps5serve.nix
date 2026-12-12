{
  writeShellApplication,
  writeText,
  coreutils,
  gnused,
  iproute2,
  python3,
  util-linux,
}:

# Local HTTP server for PS5 Payload Manager sources: it only accepts a URL, so the payloads.json
# catalogs on this machine are served on the LAN while it runs. Roots: PS5_PAYLOAD_ROOTS
# (colon-separated). The server rewrites each catalog's `url` to this machine, only for ELFs that
# exist next to it; the originals are never touched.
#
# `ps5serve update` keeps those catalogs current without a project list in this repo: every
# payloads.json under the roots whose payloads carry a GitHub `source` is refreshed from that
# repo's latest release (the asset is named like `filename`; if `filename` embeds the stored
# `version`, e.g. app_v1.0.1.elf, the new tag is swapped in and `filename` rewritten). Changed assets are downloaded and
# checked against GitHub's sha256; version, url, checksum and date are rewritten, every other
# field is kept. To track a new project, drop a payloads.json next to its ELF with `id`, `name`,
# `filename` and `source`. Projects that publish their own catalog (LPZ Framegen, VI-Patch) are
# better added to Payload Manager by that URL.
let
  updater = writeText "ps5serve-update.py" ''
    import hashlib, json, os, re, shutil, sys, urllib.request

    roots = [r for r in sys.argv[1].split(":") if r]
    token = os.environ.get("GITHUB_TOKEN")  # optional, lifts the API's 60 requests/hour limit
    releases = {}  # one API call per repo per run

    def api(url):
        req = urllib.request.Request(url, headers={"User-Agent": "ps5serve", "Accept": "application/vnd.github+json"})
        if token:
            req.add_header("Authorization", "Bearer " + token)
        return json.load(urllib.request.urlopen(req, timeout=60))

    def latest(repo):
        if repo not in releases:
            releases[repo] = api("https://api.github.com/repos/" + repo + "/releases/latest")
        return releases[repo]

    def sha256(path):
        h = hashlib.sha256()
        with open(path, "rb") as f:
            for chunk in iter(lambda: f.read(1 << 20), b""):
                h.update(chunk)
        return h.hexdigest()

    def fetch(asset, path):
        # No token here: the download redirects to another host.
        tmp = path + ".part"
        try:
            req = urllib.request.Request(asset["browser_download_url"], headers={"User-Agent": "ps5serve"})
            with urllib.request.urlopen(req, timeout=120) as r, open(tmp, "wb") as f:
                shutil.copyfileobj(r, f)
            want = (asset.get("digest") or "").removeprefix("sha256:")
            if os.path.getsize(tmp) != asset["size"] or (want and sha256(tmp) != want):
                raise RuntimeError(asset["name"] + ": download does not match GitHub's size/digest")
            os.replace(tmp, path)
        finally:
            if os.path.exists(tmp):
                os.remove(tmp)

    github = re.compile(r"^https://github\.com/([^/]+/[^/]+?)/?$")
    found = failed = 0
    for root in roots:
        for dirpath, _, files in sorted(os.walk(os.path.realpath(root))):
            if "payloads.json" not in files:
                continue
            catalog = os.path.join(dirpath, "payloads.json")
            data = json.load(open(catalog))
            tracked = [p for p in data.get("payloads", []) if github.match(p.get("source", ""))]
            if not tracked:
                continue  # no GitHub source: left alone
            found += 1
            label = data.get("name", catalog)
            try:
                updated, tags = [], set()
                for p in tracked:
                    rel = latest(github.match(p["source"]).group(1))
                    names = {a["name"]: a for a in rel["assets"]}
                    name = p["filename"]
                    if name not in names and p.get("version") and p["version"] in name:
                        name = name.replace(p["version"], rel["tag_name"])
                    asset = names.get(name)
                    if asset is None:
                        raise RuntimeError(rel["tag_name"] + " has no asset " + p["filename"])
                    path = os.path.join(dirpath, name)
                    want = (asset.get("digest") or "").removeprefix("sha256:")
                    have = sha256(path) if os.path.isfile(path) else None
                    if have is None or (want and have != want) or (not want and os.path.getsize(path) != asset["size"]):
                        fetch(asset, path)
                        updated.append(name)
                        have = sha256(path)
                    p.update(
                        filename=name,
                        url=asset["browser_download_url"],
                        version=rel["tag_name"],
                        last_update=rel["published_at"][:10],
                        checksum=have,
                    )
                    p.setdefault("author", rel["author"]["login"])
                    tags.add(rel["tag_name"])
                text = json.dumps(data, indent=4) + "\n"
                old = open(catalog).read()
                if old != text:
                    open(catalog, "w").write(text)
                print(label + ": " + "/".join(sorted(tags))
                      + (", downloaded " + ", ".join(updated) if updated else ", files up to date")
                      + (", payloads.json rewritten" if old != text else ", payloads.json unchanged"))
            except Exception as e:
                failed += 1
                print(label + ": FAILED, " + str(e), file=sys.stderr)
    if not found:
        print("no payloads.json with a GitHub `source` under: " + ", ".join(roots))
    sys.exit(1 if failed else 0)
  '';

  server = writeText "ps5-payload-serve.py" ''
    import functools, http.server, json, os, shutil, signal, sys, tempfile

    ip, port, roots, pidfile, urlfile = sys.argv[1], int(sys.argv[2]), sys.argv[3], sys.argv[4], sys.argv[5]
    signal.signal(signal.SIGTERM, lambda *a: sys.exit(0))  # lets the finally clean up on stop

    tmp = tempfile.mkdtemp(prefix="payloads-serve-")
    urls = []
    for root in [r for r in roots.split(":") if r]:
        root = os.path.realpath(root)
        for dirpath, _, files in os.walk(root):
            if "payloads.json" not in files:
                continue
            rel = os.path.relpath(dirpath, os.path.dirname(root)).replace(os.sep, "/")
            out = os.path.join(tmp, rel)
            os.makedirs(out, exist_ok=True)
            for f in files:
                if f != "payloads.json":
                    os.symlink(os.path.join(dirpath, f), os.path.join(out, f))
            data = json.load(open(os.path.join(dirpath, "payloads.json")))
            for p in data.get("payloads", []):
                if os.path.isfile(os.path.join(dirpath, p["filename"])):
                    p["url"] = f"http://{ip}:{port}/{rel}/{p['filename']}"
            json.dump(data, open(os.path.join(out, "payloads.json"), "w"), indent=4)
            urls.append(f"{data.get('name', rel)}: http://{ip}:{port}/{rel}/payloads.json")

    class H(http.server.SimpleHTTPRequestHandler):
        def end_headers(self):
            self.send_header("Access-Control-Allow-Origin", "*")
            super().end_headers()

    try:
        srv = http.server.ThreadingHTTPServer(("0.0.0.0", port), functools.partial(H, directory=tmp))
        open(pidfile, "w").write(str(os.getpid()))
        open(urlfile, "w").write("\n".join(urls) + "\n")
        print("serving", len(urls), "catalogs on", f"{ip}:{port}", flush=True)
        srv.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
        for f in (pidfile, urlfile):
            if os.path.exists(f):
                os.remove(f)
  '';
in
writeShellApplication {
  name = "ps5serve";
  runtimeInputs = [
    coreutils
    gnused
    iproute2
    python3
    util-linux
  ];
  text = ''
    state="''${XDG_STATE_HOME:-$HOME/.local/state}/ps5-payload-serve"
    runtime="''${XDG_RUNTIME_DIR:-/tmp}"
    pidfile="$runtime/ps5-payload-serve.pid"
    urlfile="$runtime/ps5-payload-serve.urls"
    fwfile="$runtime/ps5-payload-serve.fw" # "<ps5-ip> <port>" of the running server
    log="$state/server.log"
    ps5dir="''${PS5_DIR:-$HOME/Development/playground/ps5}"
    roots="''${PS5_PAYLOAD_ROOTS:-$ps5dir/payloads:$ps5dir/patches}"
    mkdir -p "$state"

    running() { [ -f "$pidfile" ] && kill -0 "$(cat "$pidfile")" 2>/dev/null; }

    # Address of this machine on the route to the PS5 (differs between wired and Wi-Fi).
    local_ip() {
      ip -4 route get "$1" | sed -n 's/.* src \([0-9.]*\).*/\1/p' | head -1
    }

    launch() { # launch <ps5-ip> <port>
      local ip
      ip="$(local_ip "$1")"
      [ -n "$ip" ] || { echo "no route to $1" >&2; return 1; }
      python3 ${server} "$ip" "$2" "$roots" "$pidfile" "$urlfile"
    }

    show_urls() {
      echo "Paste these in Payload Manager > Payload Sources:"
      sed 's/^/  /' "$urlfile"
    }

    # The firewall rule is only printed, never run: it needs sudo. -I opens, -D closes.
    fw_rule() { # fw_rule <-I|-D> <ps5-ip> <port>
      echo "  sudo iptables $1 nixos-fw -p tcp -s $2 --dport $3 -j nixos-fw-accept"
    }

    show_fw_open() {
      local ps5 port
      [ -f "$fwfile" ] || return 0
      read -r ps5 port < "$fwfile"
      echo "Open the firewall for the PS5 (until reboot):"
      fw_rule -I "$ps5" "$port"
    }

    start() {
      local ps5="''${1:-192.168.1.230}" port="''${2:-8099}" ip
      if running; then
        echo "already running (pid $(cat "$pidfile"))"
        show_urls
        show_fw_open
        return 0
      fi
      ip="$(local_ip "$ps5")"
      [ -n "$ip" ] || { echo "no route to $ps5" >&2; return 1; }
      rm -f "$pidfile" "$urlfile"
      echo "$ps5 $port" > "$fwfile"
      setsid python3 ${server} "$ip" "$port" "$roots" "$pidfile" "$urlfile" >"$log" 2>&1 < /dev/null &
      for _ in $(seq 1 50); do
        [ -f "$urlfile" ] && break
        sleep 0.1
      done
      if [ -f "$urlfile" ]; then
        echo "started (pid $(cat "$pidfile"))"
        show_urls
        show_fw_open
      else
        echo "failed to start, last log lines:" >&2
        tail -n 10 "$log" >&2
        rm -f "$fwfile"
        return 1
      fi
    }

    show_fw_close() {
      local ps5 port
      [ -f "$fwfile" ] || return 0
      read -r ps5 port < "$fwfile"
      echo "Close the firewall rule if you opened it:"
      fw_rule -D "$ps5" "$port"
      rm -f "$fwfile"
    }

    stop() {
      if ! running; then
        echo "not running"
        rm -f "$pidfile" "$urlfile"
        show_fw_close
        return 0
      fi
      kill "$(cat "$pidfile")"
      for _ in $(seq 1 30); do
        running || break
        sleep 0.1
      done
      if running; then echo "did not stop, pid $(cat "$pidfile")" >&2; return 1; fi
      echo "stopped"
      show_fw_close
    }

    status() {
      if running; then
        echo "running (pid $(cat "$pidfile"))"
        show_urls
      else
        echo "stopped"
        return 3
      fi
    }

    usage() {
      cat <<'EOF'
    Usage: ps5serve <command>
      start [PS5_IP] [PORT]   serve the local payloads.json catalogs in the background
                              (defaults: 192.168.1.230, 8099)
      stop                    stop the server
      restart [PS5_IP] [PORT] stop, then start
      status                  running or stopped, plus the URLs (exit 3 when stopped)
      urls                    print the URLs for Payload Manager
      logs [tail args]        server log (requests from the PS5 show up here), e.g. logs -f
      update                  refresh every payloads.json under the roots whose payloads have a
                              GitHub `source`: latest release, new ELFs downloaded and verified,
                              version/url/checksum/date rewritten; then `restart` to serve them
      run [PS5_IP] [PORT]     run in the foreground (Ctrl+C to stop)
    start and stop print the sudo iptables command that opens/closes the firewall for the PS5
    (the PS5 connects in, so the port must be open); they never run it.
    PS5_DIR: base folder of the payloads (default ~/Development/playground/ps5).
    Roots: PS5_PAYLOAD_ROOTS, colon-separated.
    EOF
    }

    cmd="''${1:-help}"
    if [ "$#" -gt 0 ]; then shift; fi
    case "$cmd" in
      start) start "$@" ;;
      stop) stop ;;
      restart) stop && start "$@" ;;
      status) status ;;
      urls) if running; then show_urls; else echo "not running" >&2; exit 3; fi ;;
      update)
        rc=0
        python3 ${updater} "$roots" || rc=$?
        if running; then echo "Server is running: ps5serve restart, to serve the new catalogs."; fi
        exit "$rc"
        ;;
      logs) if [ "$#" -eq 0 ]; then tail -n 50 "$log"; else tail "$@" "$log"; fi ;;
      run)
        echo "Open the firewall for the PS5 (until reboot):"
        fw_rule -I "''${1:-192.168.1.230}" "''${2:-8099}"
        launch "''${1:-192.168.1.230}" "''${2:-8099}"
        ;;
      help | -h | --help) usage ;;
      *) usage >&2; exit 2 ;;
    esac
  '';
  meta = {
    description = "Serve local payloads.json catalogs to PS5 Payload Manager";
    mainProgram = "ps5serve";
  };
}
