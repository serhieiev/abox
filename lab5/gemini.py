"""Install one local key in the two Lab 5 paths without printing or persisting it locally."""
import base64
import getpass
import json
import os
from pathlib import Path
import subprocess
import sys
import warnings

ctx = "kind-lab5-temporal"
config = Path.home() / ".kube" / "abox" / ctx
kubectl = ["kubectl", "--kubeconfig", str(config), "--context", ctx]
namespaces = ("ax-system", "alwayson")


def run(*args, data=None):
    child = subprocess.run(kubectl + list(args), input=data, stdout=subprocess.PIPE,
                           stderr=subprocess.DEVNULL, timeout=160)
    if child.returncode:
        sys.exit(f"Lab 5 kubectl failed during {args[0:3]}. Check access and retry.")
    return child.stdout


def stored(ns):
    obj = json.loads(run("-n", ns, "get", "secret", "alwayson-gemini", "-o", "json"))
    if ns == "ax-system" and obj["metadata"]["labels"].get("ax.io/credential") != "true":
        sys.exit("AX credential label missing")
    return obj["data"]["GEMINI_API_KEY"]


def main():
    key = os.environ.pop("GEMINI_API_KEY", "") or os.environ.pop("GOOGLE_API_KEY", "")
    os.environ.pop("GOOGLE_API_KEY", None)
    run("get", "node", "lab5-temporal-control-plane", "-o", "name")
    if not key or key == "unset":
        warnings.simplefilter("error", getpass.GetPassWarning)
        key = getpass.getpass("Lab 5 Gemini API key (hidden) > ")
    if len(key) < 15 or any(c.isspace() for c in key):
        sys.exit("Missing or invalid key format. No changes.")
    encoded = base64.b64encode(key.encode()).decode()
    before = {ns: stored(ns) for ns in namespaces}
    for ns, old in before.items():
        if old != encoded:
            patch = json.dumps({"data": {"GEMINI_API_KEY": encoded}}).encode()
            run("-n", ns, "patch", "secret", "alwayson-gemini", "--type=merge",
                "--patch-file=/dev/stdin", "-o", "name", data=patch)
        if stored(ns) != encoded:
            sys.exit("Secret verification failed in " + ns)
        print(ns + "/alwayson-gemini verified")
    if any(v != encoded for v in before.values()):
        run("-n", "alwayson", "rollout", "restart", "deployment/alwayson")
    run("-n", "alwayson", "rollout", "status", "deployment/alwayson", "--timeout=150s")
    print("Lab 5 leader ready. Model call still needs verification.")


if __name__ == "__main__":
    main()
