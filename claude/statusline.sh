#!/bin/bash
{
	read -r CURRENT_MODEL
	read -r PERCENT_USED
	read -r CURRENT_DIR
} < <(jq -r '.model.display_name, (.context_window.used_percentage // 0), .workspace.current_dir')
CURRENT_DIR=$(basename "$CURRENT_DIR")

GIT_BRANCH="|"
BRANCH=$(git branch --show-current 2>/dev/null)
if [ -n "$BRANCH" ]; then
	GIT_BRANCH="🌿 $BRANCH"
fi

echo "📁 $CURRENT_DIR $GIT_BRANCH 🤖($PERCENT_USED%) ${CURRENT_MODEL##*/}"
