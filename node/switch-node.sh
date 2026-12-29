#!/usr/bin/env bash
set -euo pipefail

usage() {
	echo "Usage: $0 <node_version>"
	echo "Example: $0 18"
	echo
	echo "If no version is passed, the script will look for a .nvmrc file in the current directory."
	exit 1
}

if [ $# -eq 1 ]; then
	VERSION="$1"
elif [ -f ".nvmrc" ]; then
	VERSION=$(cat .nvmrc | tr -d 'v' | tr -d '[:space:]')
	if [ -z "$VERSION" ]; then
		echo "⚠️  .nvmrc file is empty."
		usage
	fi
	echo "📂 Using version from .nvmrc: $VERSION"
else
	usage
fi

FORMULA="node@$VERSION"

if ! brew list --versions "$FORMULA" >/dev/null 2>&1; then
	echo "⚠️  $FORMULA is not installed."
	echo "➡️  Installing $FORMULA via Homebrew..."
	brew install "$FORMULA"
fi

# The newest node@X is an alias for `node`, which may be an older major.
INSTALLED=$(brew list --versions "$FORMULA" | awk '{print $NF}')

if [ "${INSTALLED%%.*}" != "$VERSION" ]; then
	echo "⬆️  $FORMULA resolves to $INSTALLED. Upgrading..."
	brew upgrade "$FORMULA"
fi

echo "🔗 Unlinking installed node versions..."
for v in $(brew list --formula -1 | grep -E '^node(@[0-9]+)?$'); do
	brew unlink "$v" >/dev/null 2>&1 || true
done

echo "🔗 Linking $FORMULA..."
brew link --force --overwrite "$FORMULA"

echo "✅ Now using: $(node -v)"
