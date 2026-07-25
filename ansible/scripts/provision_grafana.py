#!/usr/bin/env python3
import sys
import json
import base64
import argparse
import urllib.request

def main():
    parser = argparse.ArgumentParser(description="Auto-provision Grafana dashboards")
    parser.add_argument("--url", default="http://192.168.10.21:3000", help="Grafana endpoint URL")
    parser.add_argument("--user", default="admin", help="Grafana admin username")
    parser.add_argument("--password", required=True, help="Grafana admin password")
    args = parser.parse_args()

    auth_str = f"{args.user}:{args.password}"
    auth_header = f"Basic {base64.b64encode(auth_str.encode('utf-8')).decode('utf-8')}"
    headers = {"User-Agent": "Mozilla/5.0"}

    # Core dashboard IDs on grafana.com
    dashboards = [1860, 11462, 9628, 763]

    for did in dashboards:
        try:
            download_url = f"https://grafana.com/api/dashboards/{did}/revisions/1/download"
            req = urllib.request.Request(download_url, headers=headers)
            with urllib.request.urlopen(req) as resp:
                dash_json = json.loads(resp.read().decode("utf-8"))

            inputs = []
            for item in dash_json.get("__inputs", []):
                inputs.append({
                    "name": item.get("name"),
                    "type": "datasource",
                    "pluginId": "prometheus",
                    "value": "Prometheus"
                })

            import_payload = json.dumps({
                "dashboard": dash_json,
                "inputs": inputs,
                "overwrite": True
            }).encode("utf-8")

            import_req = urllib.request.Request(
                f"{args.url}/api/dashboards/import",
                data=import_payload,
                headers={"Content-Type": "application/json", "Authorization": auth_header}
            )
            with urllib.request.urlopen(import_req) as import_resp:
                pass
        except Exception as e:
            sys.stderr.write(f"Warning: Failed to import dashboard {did}: {e}\n")

if __name__ == "__main__":
    main()
