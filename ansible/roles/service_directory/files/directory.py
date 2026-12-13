"""List web routes published through the workstation's Traefik."""

import html
import json
import logging
import os
import re
import ssl
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.error import HTTPError
from urllib.parse import quote, urlencode, urlsplit
from urllib.request import Request, urlopen

ACCOUNT = Path("/var/run/secrets/kubernetes.io/serviceaccount")
API = "https://kubernetes.default.svc/apis/"
DIRECTORY_HOST = os.environ.get("DIRECTORY_HOST", "main.localhost").lower()
PAGE = Path(__file__).with_name("index.html").read_text(encoding="utf-8")
ILLUSTRATION = Path(__file__).with_name("lab-axolotl.webp").read_bytes()
HOSTNAME = re.compile(r"[a-z0-9](?:[a-z0-9.-]*[a-z0-9])?", re.I | re.ASCII)
TRAEFIK_MATCH = re.compile(
    r'Host\(\s*(?P<host_quote>[`"])(?P<host>[^`"]+)(?P=host_quote)\s*\)'
    r'(?:\s*&&\s*Path(?:Prefix)?\(\s*(?P<path_quote>[`"])'
    r'(?P<path>/[^`"]*)(?P=path_quote)\s*\))?'
)
WEB_ENTRYPOINTS = {"web", "websecure"}
ROUTER_ANNOTATION = "traefik.ingress.kubernetes.io/router."


def list_resources(resource, optional=False):
    context = ssl.create_default_context(cafile=str(ACCOUNT / "ca.crt"))
    token = (ACCOUNT / "token").read_text().strip()
    query = {"limit": 250}
    while True:
        request = Request(
            f"{API}{resource}?{urlencode(query)}",
            headers={"Authorization": f"Bearer {token}"},
        )
        try:
            with urlopen(request, context=context, timeout=4) as response:
                page = json.load(response)
        except HTTPError as error:
            if optional and error.code == 404 and "continue" not in query:
                return
            raise
        yield from page["items"]
        continuation = page.get("metadata", {}).get("continue")
        if not continuation:
            return
        query["continue"] = continuation


def web_url(host, path, secure):
    if not HOSTNAME.fullmatch(host) or host.lower() == DIRECTORY_HOST:
        return None
    if not path.startswith("/") or "*" in path:
        return None
    scheme = "https" if secure else "http"
    return f"{scheme}://{host.lower()}{quote(path, safe='/%:@')}"


def ingress_links(item):
    spec = item["spec"]
    annotations = item["metadata"].get("annotations", {})
    ingress_class = spec.get("ingressClassName") or annotations.get("kubernetes.io/ingress.class")
    if ingress_class and ingress_class != "traefik":
        return

    configured = annotations.get(f"{ROUTER_ANNOTATION}entrypoints", "")
    entrypoints = {value.strip() for value in configured.split(",") if value.strip()}
    router_tls = annotations.get(f"{ROUTER_ANNOTATION}tls", "").lower() == "true"
    # Traefik enables TLS on websecure, the only port forwarded for HTTPS.
    secure = not entrypoints or "websecure" in entrypoints
    if not secure and ("web" not in entrypoints or router_tls):
        return

    for rule in spec.get("rules", []):
        host = rule.get("host", "")
        for path in rule.get("http", {}).get("paths", []):
            service = path.get("backend", {}).get("service")
            if service:
                yield web_url(host, path.get("path") or "/", secure), service["name"]


def ingress_route_links(item):
    spec = item["spec"]
    entrypoints = set(spec.get("entryPoints") or WEB_ENTRYPOINTS)
    if not entrypoints & WEB_ENTRYPOINTS or ("tls" in spec and "websecure" not in entrypoints):
        return
    for route in spec.get("routes", []):
        match = TRAEFIK_MATCH.fullmatch(route.get("match", "").strip())
        if match and route.get("services"):
            host, path = match.group("host", "path")
            yield web_url(host, path or "/", "websecure" in entrypoints), item["metadata"]["name"]


def discover():
    links = {}
    incomplete = False
    for resource, extract, optional in (
        ("networking.k8s.io/v1/ingresses", ingress_links, False),
        ("traefik.io/v1alpha1/ingressroutes", ingress_route_links, True),
    ):
        try:
            for item in list_resources(resource, optional):
                metadata = item["metadata"]
                app = metadata.get("labels", {}).get("app.kubernetes.io/name")
                for url, backend in extract(item):
                    if url:
                        links.setdefault(url, (app or backend, metadata["namespace"]))
        except (OSError, ValueError, KeyError) as error:
            logging.warning("Could not read %s: %s", resource, error)
            incomplete = True
    return links, incomplete


def render(links, incomplete):
    cards = []
    for url, (name, namespace) in sorted(
        links.items(), key=lambda item: (item[1][0].casefold(), item[0])
    ):
        cards.append(
            f'<li><a href="{html.escape(url)}" target="_blank" rel="noopener">'
            f'<strong>{html.escape(name)}</strong>'
            f'<span class="service-url">{html.escape(url)}</span>'
            f'<small class="namespace">{html.escape(namespace)}</small></a></li>'
        )

    if incomplete:
        notice = '<p role="status">Some Kubernetes routes could not be loaded.</p>'
    elif not cards:
        notice = '<p role="status">No published web services found.</p>'
    else:
        notice = ""
    contents = "<ul>" + "".join(cards) + "</ul>" if cards else ""
    return PAGE.replace("<!-- DIRECTORY -->", notice + contents).encode("utf-8")


class DirectoryHandler(BaseHTTPRequestHandler):
    def do_GET(self):
        path = urlsplit(self.path).path
        if path == "/healthz":
            status, body, content_type = 200, b"OK", "text/plain; charset=utf-8"
        elif path == "/lab-axolotl.webp":
            status, body, content_type = 200, ILLUSTRATION, "image/webp"
        elif path == "/":
            links, incomplete = discover()
            status = 503 if incomplete and not links else 200
            body = render(links, incomplete)
            content_type = "text/html; charset=utf-8"
        else:
            self.send_error(404)
            return
        self.send_response(status)
        self.send_header("Content-Type", content_type)
        self.send_header("Cache-Control", "no-store")
        self.send_header(
            "Content-Security-Policy",
            "default-src 'none'; img-src 'self'; style-src 'unsafe-inline'; frame-ancestors 'none'",
        )
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


if __name__ == "__main__":
    ThreadingHTTPServer(("0.0.0.0", 8080), DirectoryHandler).serve_forever()
