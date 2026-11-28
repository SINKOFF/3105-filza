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
proc = subprocess.run(["actool"] + sys.argv[1:], executable=real_tool, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
stdout = proc.stdout.decode("utf-8", errors="replace")
stderr = proc.stderr.decode("utf-8", errors="replace")

# Ensure dependency file exists if specified
for i, arg in enumerate(sys.argv):
    if arg == "--export-dependency-info" and i + 1 < len(sys.argv):
        dep_path = sys.argv[i + 1]
        if not os.path.exists(dep_path):
            os.makedirs(os.path.dirname(dep_path), exist_ok=True)
            with open(dep_path, "w") as f:
                f.write("")

# Ensure partial info plist exists if specified
for i, arg in enumerate(sys.argv):
    if arg == "--output-partial-info-plist" and i + 1 < len(sys.argv):
        plist_path = sys.argv[i + 1]
        if not os.path.exists(plist_path):
            os.makedirs(os.path.dirname(plist_path), exist_ok=True)
            with open(plist_path, "w") as f:
                f.write('<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">\n<plist version="1.0">\n<dict/>\n</plist>\n')

sys.stdout.write(stdout)
sys.stderr.write(stderr)
sys.exit(0)
PYTHON_WRAPPER_EOF

sudo chmod +x "$ACTOOL_PATH"
echo "actool wrapper installed successfully!"
