#!/usr/bin/env python3
import argparse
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
    parser = argparse.ArgumentParser()
    parser.add_argument("registry", type=Path)
    parser.add_argument("url")
    parser.add_argument("username")
    parser.add_argument("--password-stdin", action="store_true")
    args = parser.parse_args()
    if not args.password_stdin and not sys.stdin.isatty():
        parser.error("use a terminal for the password prompt or pass --password-stdin")
    try:
        with args.registry.open() as registry:
            projects = json.load(registry)
        if args.password_stdin:
            password = sys.stdin.read().removesuffix("\n")
        else:
            password = getpass.getpass("Hydra password: ")
        if not password or "\n" in password:
            raise ValueError("expected one non-empty line for the Hydra password")
        apply_projects(args.url, args.username, password, projects)
    except (OSError, ValueError) as error:
        sys.exit(str(error))


if __name__ == "__main__":
    main()
