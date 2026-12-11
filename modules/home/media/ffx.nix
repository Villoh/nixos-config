{ writers, python3Packages }:

# fuckingfast.co direct-link resolver for gopeed/aria2. Cloudflare fingerprints TLS and blocks Go
# (gopeed's own fetch, so a gopeed extension cannot work), hence Chrome-impersonating curl_cffi.
# The link is in the hx-redirect header of POST /f/<id>/go. Usage: ffx URL... (or URLs on stdin).
# A script, so no updateScript.
writers.writePython3Bin "ffx" { libraries = [ python3Packages.curl-cffi ]; } ''
  import sys
  from urllib.parse import urlparse

  from curl_cffi import requests

  s = requests.Session(impersonate="chrome")
  urls = sys.argv[1:] or sys.stdin.read().split()
  rc = 0
  for url in urls:
      page = url.split("#")[0]
      fid = urlparse(page).path.strip("/").split("/")[-1]
      h = {"HX-Request": "true", "HX-Current-URL": page, "Referer": page}
      s.get(page, timeout=20)
      r = s.post(f"https://fuckingfast.co/f/{fid}/go", headers=h,
                 allow_redirects=False, timeout=20)
      link = r.headers.get("hx-redirect")
      if link:
          print(link)
      else:
          print(f"ffx: {url}: HTTP {r.status_code}", file=sys.stderr)
          rc = 1
  sys.exit(rc)
''
