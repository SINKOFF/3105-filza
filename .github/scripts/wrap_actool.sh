#!/bin/bash
set -e

ACTOOL_PATH="$(xcode-select -p)/usr/bin/actool"
echo "Target actool path: $ACTOOL_PATH"

if [ ! -f "${ACTOOL_PATH}.real" ]; then
  sudo mv "$ACTOOL_PATH" "${ACTOOL_PATH}.real"

  sudo tee "$ACTOOL_PATH" > /dev/null << 'WRAPPER_EOF'
#!/bin/bash
REAL="$(dirname "$0")/actool.real"

for arg in "$@"; do
  if [ "$arg" = "--version" ]; then
    exec "$REAL" "$@"
  fi
done

"$REAL" "$@" || true
exit 0
WRAPPER_EOF

  sudo chmod +x "$ACTOOL_PATH"
  echo "actool wrapper installed successfully!"
fi
