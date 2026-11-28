#!/bin/bash
set -e

ACTOOL_PATH="$(xcode-select -p)/usr/bin/actool"
echo "Target actool path: $ACTOOL_PATH"

if [ ! -f "${ACTOOL_PATH}.real" ]; then
  sudo mv "$ACTOOL_PATH" "${ACTOOL_PATH}.real"
fi

sudo tee "$ACTOOL_PATH" > /dev/null << 'PYTHON_WRAPPER_EOF'
#!/usr/bin/env python3
import sys, os, subprocess

real_tool = os.path.join(os.path.dirname(os.path.realpath(__file__)), "actool.real")

proc = subprocess.run([real_tool] + sys.argv[1:], stdout=subprocess.PIPE, stderr=subprocess.PIPE)
stdout = proc.stdout.decode("utf-8", errors="replace")
stderr = proc.stderr.decode("utf-8", errors="replace")

if "--version" in sys.argv:
    start = stdout.find("<?xml")
    end = stdout.find("</plist>")
    if start != -1 and end != -1:
        sys.stdout.write(stdout[start : end + len("</plist>")])
        sys.exit(0)
    sys.stdout.write(stdout)
    sys.exit(proc.returncode)

sys.stdout.write(stdout)
sys.stderr.write(stderr)
sys.exit(0)
PYTHON_WRAPPER_EOF

sudo chmod +x "$ACTOOL_PATH"
echo "actool wrapper installed successfully!"
