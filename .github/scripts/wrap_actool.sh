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

if "--version" in sys.argv:
    version_xml = """<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>com.apple.actool.version</key>
    <dict>
        <key>bundle-version</key>
        <string>24112</string>
        <key>short-bundle-version</key>
        <string>16.0</string>
    </dict>
</dict>
</plist>
"""
    sys.stdout.write(version_xml)
    sys.exit(0)

real_tool = os.path.join(os.path.dirname(os.path.realpath(__file__)), "actool.real")
proc = subprocess.run([real_tool] + sys.argv[1:], stdout=subprocess.PIPE, stderr=subprocess.PIPE)
stdout = proc.stdout.decode("utf-8", errors="replace")
stderr = proc.stderr.decode("utf-8", errors="replace")

sys.stdout.write(stdout)
sys.stderr.write(stderr)
sys.exit(0)
PYTHON_WRAPPER_EOF

sudo chmod +x "$ACTOOL_PATH"
echo "actool wrapper installed successfully!"
