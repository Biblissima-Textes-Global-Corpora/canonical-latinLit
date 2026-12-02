#!/usr/bin/env bash
# Merge PerseusDL/canonical-latinLit into this fork, regenerate everything derived, open a PR.
#
#   scripts/sync_upstream.sh              # merge, regenerate, check, push branch, open PR
#   DRY_RUN=1 scripts/sync_upstream.sh    # same, but no push and no PR (branch stays local)
#
# env: UPSTREAM_URL, UPSTREAM_BRANCH, BASE_BRANCH, CATALOG_DATA (path to a PerseusDL/catalog_data clone)
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"

UPSTREAM_URL="${UPSTREAM_URL:-https://github.com/PerseusDL/canonical-latinLit}"
UPSTREAM_BRANCH="${UPSTREAM_BRANCH:-master}"
BASE_BRANCH="${BASE_BRANCH:-master}"
PY="${PYTHON:-python}"
BRANCH="upstream-sync/$(date +%F)"

git remote get-url upstream >/dev/null 2>&1 || git remote add upstream "$UPSTREAM_URL"
git fetch --quiet upstream "$UPSTREAM_BRANCH"
if git merge-base --is-ancestor "upstream/$UPSTREAM_BRANCH" "$BASE_BRANCH"; then
  echo "Already up to date with upstream."; exit 0
fi

git checkout -q -B "$BRANCH" "$BASE_BRANCH"
BASE_SHA="$(git rev-parse HEAD)"

if ! git merge --no-edit "upstream/$UPSTREAM_BRANCH"; then
  # Derived artefacts are regenerated below, so for upstream-owned files "take theirs" is always right;
  # files we own (README, workflows, registry, scripts, catalog) keep our side.
  for f in $(git diff --name-only --diff-filter=U); do
    case "$f" in
      data/*|canonical-latinLit.tracking.json) git checkout --theirs -- "$f"; git add "$f" ;;
      README.md|.github/*|scripts/*|authors*.tsv|canonical-latinLit.xml|.gitignore) git checkout --ours -- "$f"; git add "$f" ;;
      *) echo "unresolved conflict in $f, needs a human" >&2; git merge --abort; exit 2 ;;
    esac
  done
  git commit --no-edit
fi

# data/*: a modify/delete or rename conflict can leave the deleted side behind; make sure we match upstream there
git diff --name-only --diff-filter=D "$BASE_BRANCH"..."upstream/$UPSTREAM_BRANCH" -- data | xargs -r git rm -q --ignore-unmatch

CATALOG_DATA="${CATALOG_DATA:-${RUNNER_TEMP:-/tmp}/catalog_data}"
[ -d "$CATALOG_DATA" ] || git clone -q --depth 1 https://github.com/PerseusDL/catalog_data "$CATALOG_DATA"

$PY scripts/p4_to_p5.py data || true                  # failures are reported by check_catalog.py below
$PY scripts/refs_to_citestructure.py data || true      # exits 1 for files that need manual work; they are reported in the PR
$PY scripts/build_authors.py --catalog-data "$CATALOG_DATA"
$PY scripts/build_collections.py

CHECK=0
$PY scripts/check_catalog.py > check.log 2>&1 || CHECK=$?
git add -A -- . ':!check.log'
git diff --cached --quiet || git commit -q -m "Regenerate P5 conversion, citeStructure, authors and catalog after upstream sync"

{
  $PY scripts/sync_report.py "$BASE_SHA" "upstream/$UPSTREAM_BRANCH"
  echo
  if [ "$CHECK" = 0 ]; then echo "**check_catalog.py: all green.**"; else
    echo "**check_catalog.py failed — do not merge as is:**"; echo '```'; grep '^FAIL\|problem' check.log | head -40; echo '```'; fi
} > pr-body.md

if [ "${DRY_RUN:-0}" = 1 ]; then
  echo "DRY_RUN: branch $BRANCH left local; PR body:"; cat pr-body.md; exit 0
fi
git push -q -u origin "$BRANCH"
gh pr create --base "$BASE_BRANCH" --head "$BRANCH" --title "Sync with PerseusDL/canonical-latinLit ($(date +%F))" --body-file pr-body.md
