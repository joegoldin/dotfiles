#!/usr/bin/env python3
import getpass
import http.cookiejar
import json
from pathlib import Path
import sys
import urllib.error
import urllib.parse
import urllib.request


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        # Do not forward credentials or project updates to a different origin.
        return None


def apply_projects(base_url, username, password, projects):
    parsed = urllib.parse.urlsplit(base_url)
    if (parsed.scheme != "https" or not parsed.hostname or parsed.username is not None
            or parsed.path not in ("", "/") or parsed.query or parsed.fragment):
        raise ValueError("expected Hydra's HTTPS origin")
    base_url = base_url.rstrip("/")
    opener = urllib.request.build_opener(
        NoRedirect(), urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar())
    )

    def send(method, path, payload, expected):
        request = urllib.request.Request(
            base_url + path,
            data=json.dumps(payload).encode(),
            headers={"Content-Type": "application/json", "Accept": "application/json",
                     "Referer": base_url},
            method=method,
        )
        try:
            with opener.open(request, timeout=30) as response:
                status = response.status
        except urllib.error.HTTPError as error:
            status = error.code
            error.close()
        if status not in expected:
            raise ValueError(f"{method} {path}: unexpected HTTP {status}")

    send("POST", "/login", {"username": username, "password": password}, {302})
    for name, project in projects.items():
        path = "/project/" + urllib.parse.quote(name, safe="")
        send("PUT", path, {**project, "name": name}, {200, 201})
        print(f"Registered {name}")


def main():
    if len(sys.argv) != 4 or not sys.stdin.isatty():
        sys.exit("usage (in a terminal): apply-projects.py REGISTRY HYDRA_URL USERNAME")
    _, registry_path, base_url, username = sys.argv
    try:
        with Path(registry_path).open() as registry:
            projects = json.load(registry)
        apply_projects(base_url, username, getpass.getpass("Hydra password: "), projects)
    except (OSError, ValueError) as error:
        sys.exit(str(error))


if __name__ == "__main__":
    main()
