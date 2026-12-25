#!/usr/bin/env bash
# Scans the latest released image of every public repository of the organization that has one, and prints a table in
# Markdown. Exits 1 when an image has a high or critical vulnerability with a fix, or could not be scanned. Needs gh,
# jq, docker and grype (GRYPE names it).
set -euo pipefail
GRYPE=${GRYPE:-grype}
bad=0
ignore=$(mktemp)
trap 'rm -f "$ignore"' EXIT
echo "| Image | Critical | High | Most urgent |"
echo "| --- | --- | --- | --- |"
for repo in ${*:-$(gh api --paginate "orgs/openasy/repos?type=public&per_page=100" --jq '.[] | select(.archived | not) | .name' | sort)}; do
  tag=$(gh api "repos/openasy/$repo/releases/latest" --jq .tag_name 2>/dev/null) || continue
  image="ghcr.io/openasy/$repo:${tag#v}"
  # Libraries, such as ui and auth, are released without an image.
  docker manifest inspect "$image" >/dev/null 2>&1 || continue
  # What a repository leaves out, with its reasons, is left out here too.
  gh api "repos/openasy/$repo/contents/.grype.yaml" -H "Accept: application/vnd.github.raw" >"$ignore" 2>/dev/null || echo "ignore: []" >"$ignore"
  if ! found=$("$GRYPE" "registry:$image" -c "$ignore" --only-fixed -q -o json); then
    echo "| $image | | | could not be scanned |"
    bad=1
    continue
  fi
  row=$(jq -r '[.matches[] | {s: .vulnerability.severity, n: "\(.artifact.name) \(.artifact.version) (\(.vulnerability.id))"}] | unique
    | [(map(select(.s == "Critical")) | length), (map(select(.s == "High")) | length), (map(select(.s == "Critical" or .s == "High")) | sort_by(.s) | .[:3] | map(.n) | join(", "))]
    | "\(.[0]) | \(.[1]) | \(.[2])"' <<<"$found")
  echo "| $image | $row |"
  # dast-agent carries ZAP's own image, whose fixes come with ZAP's releases: it is listed and does not fail the run.
  [[ $row == "0 | 0 |"* || $repo == dast-agent ]] || bad=1
done
exit $bad
