#!/usr/bin/env bash
set -euo pipefail

# People Search — Find contacts, decision makers, and attendee profiles
# Powered by Exa.ai semantic search
# Usage: people-search.sh <command> [args] [options]

BASE_URL="https://api.exa.ai"

if [[ -z "${EXA_API_KEY:-}" ]]; then
  echo "Error: EXA_API_KEY environment variable is not set" >&2
  echo "Get your key at https://exa.ai" >&2
  exit 1
fi

# --- Helpers ---

json_output() {
  if command -v jq &>/dev/null; then
    jq .
  else
    cat
  fi
}

json_compact() {
  if command -v jq &>/dev/null; then
    jq -r "$1"
  else
    cat
  fi
}

api_call() {
  local endpoint="$1"
  local payload="$2"
  local response http_code body

  response=$(curl -s -w "\n%{http_code}" -X POST "${BASE_URL}${endpoint}" \
    -H "Content-Type: application/json" \
    -H "x-api-key: ${EXA_API_KEY}" \
    -d "$payload" 2>&1)

  http_code=$(echo "$response" | tail -1)
  body=$(echo "$response" | sed '$d')

  if [[ "$http_code" -ge 400 ]]; then
    echo "Error (HTTP $http_code):" >&2
    echo "$body" | json_output >&2
    exit 1
  fi

  echo "$body"
}

# --- Commands ---

cmd_find() {
  # Find a specific person by name + company
  local query="" num=5 text_chars=1500

  [[ $# -gt 0 && "${1:0:2}" != "--" ]] && { query="$1"; shift; }

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --num) num="$2"; shift 2;;
      --text-length) text_chars="$2"; shift 2;;
      *) echo "Unknown option: $1" >&2; exit 1;;
    esac
  done

  if [[ -z "$query" ]]; then
    echo "Usage: people-search.sh find \"Jane Smith Acme Corp\" [--num 5]" >&2
    exit 1
  fi

  local payload="{\"query\":$(printf '%s' "$query" | jq -Rs .),\"type\":\"neural\",\"category\":\"people\",\"numResults\":$num,\"includeDomains\":[\"linkedin.com\"],\"contents\":{\"text\":{\"maxCharacters\":$text_chars}}}"

  api_call "/search" "$payload" | json_output
}

cmd_contacts() {
  # Find contacts at a company with a specific role
  local company="" role="" num=10

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --company) company="$2"; shift 2;;
      --role) role="$2"; shift 2;;
      --num) num="$2"; shift 2;;
      *) echo "Unknown option: $1" >&2; exit 1;;
    esac
  done

  if [[ -z "$company" ]]; then
    echo "Usage: people-search.sh contacts --company \"Acme Corp\" --role \"VP Engineering\" [--num 10]" >&2
    exit 1
  fi

  local query="${role:+$role at }$company"
  local payload="{\"query\":$(printf '%s' "$query" | jq -Rs .),\"type\":\"neural\",\"category\":\"people\",\"numResults\":$num,\"includeDomains\":[\"linkedin.com\"],\"contents\":{\"text\":{\"maxCharacters\":1000}}}"

  api_call "/search" "$payload" | json_output
}

cmd_profile() {
  # Deep profile on a person — background + recent activity + posts
  local name="" company="" num=5

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --name) name="$2"; shift 2;;
      --company) company="$2"; shift 2;;
      --num) num="$2"; shift 2;;
      *) echo "Unknown option: $1" >&2; exit 1;;
    esac
  done

  if [[ -z "$name" ]]; then
    echo "Usage: people-search.sh profile --name \"Jane Smith\" --company \"Acme Corp\" [--num 5]" >&2
    exit 1
  fi

  local search_query="$name${company:+ $company}"

  echo "=== LinkedIn Profile ==="
  local linkedin_payload="{\"query\":$(printf '%s' "$search_query" | jq -Rs .),\"type\":\"neural\",\"category\":\"people\",\"numResults\":3,\"includeDomains\":[\"linkedin.com\"],\"contents\":{\"text\":{\"maxCharacters\":1500}}}"
  api_call "/search" "$linkedin_payload" | json_output

  echo ""
  echo "=== Recent Activity & Posts ==="
  local ninety_days_ago
  ninety_days_ago=$(date -u -v-90d +"%Y-%m-%dT00:00:00.000Z" 2>/dev/null || date -u -d "90 days ago" +"%Y-%m-%dT00:00:00.000Z" 2>/dev/null || echo "")

  local activity_query="$name${company:+ $company} post article quote interview"
  local activity_payload="{\"query\":$(printf '%s' "$activity_query" | jq -Rs .),\"type\":\"neural\",\"numResults\":$num,\"contents\":{\"text\":{\"maxCharacters\":1000},\"highlights\":{\"numSentences\":3}}"
  [[ -n "$ninety_days_ago" ]] && activity_payload+=",\"startPublishedDate\":\"$ninety_days_ago\""
  activity_payload+="}"
  api_call "/search" "$activity_payload" | json_output
}

cmd_company_team() {
  # Find leadership team at a company
  local company="" roles="CEO CTO CFO VP" num=15

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --company) company="$2"; shift 2;;
      --roles) roles="$2"; shift 2;;
      --num) num="$2"; shift 2;;
      *) echo "Unknown option: $1" >&2; exit 1;;
    esac
  done

  if [[ -z "$company" ]]; then
    echo "Usage: people-search.sh company-team --company \"Acme Corp\" [--roles \"CEO CTO VP\"] [--num 15]" >&2
    exit 1
  fi

  local query="$company leadership team $roles executives"
  local payload="{\"query\":$(printf '%s' "$query" | jq -Rs .),\"type\":\"neural\",\"category\":\"people\",\"numResults\":$num,\"includeDomains\":[\"linkedin.com\"],\"contents\":{\"text\":{\"maxCharacters\":800}}}"

  api_call "/search" "$payload" | json_output
}

cmd_enrich() {
  # Enrich a LinkedIn URL with full profile data
  local urls=()

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --*) echo "Unknown option: $1" >&2; exit 1;;
      *) urls+=("$1"); shift;;
    esac
  done

  if [[ ${#urls[@]} -eq 0 ]]; then
    echo "Usage: people-search.sh enrich \"https://linkedin.com/in/janesmith\" [url2 ...]" >&2
    exit 1
  fi

  local url_json="["
  for i in "${!urls[@]}"; do
    [[ $i -gt 0 ]] && url_json+=","
    url_json+="$(printf '%s' "${urls[$i]}" | jq -Rs .)"
  done
  url_json+="]"

  local payload="{\"urls\":$url_json,\"text\":true,\"summary\":true}"
  api_call "/contents" "$payload" | json_output
}

# --- Help ---

cmd_help() {
  cat <<'HELP'
People Search — Find anyone, anywhere, for sales intelligence

Commands:
  find       Quick search for a person by name/company
  contacts   Find people at a company by role
  profile    Deep profile: LinkedIn + recent activity + posts
  company-team  Map a company's leadership team
  enrich     Extract full data from LinkedIn URLs

Examples:
  people-search.sh find "Sarah Chen VP Engineering Datadog"
  people-search.sh contacts --company "Stripe" --role "Head of Sales"
  people-search.sh profile --name "Jane Smith" --company "Acme Corp"
  people-search.sh company-team --company "Snowflake"
  people-search.sh enrich "https://linkedin.com/in/janesmith"

Environment:
  EXA_API_KEY    Required. Get yours at https://exa.ai
HELP
}

# --- Main ---

if [[ $# -eq 0 ]]; then
  cmd_help
  exit 0
fi

command="$1"; shift
case "$command" in
  find)         cmd_find "$@";;
  contacts)     cmd_contacts "$@";;
  profile)      cmd_profile "$@";;
  company-team) cmd_company_team "$@";;
  enrich)       cmd_enrich "$@";;
  help|--help|-h) cmd_help;;
  *)            echo "Unknown command: $command. Run with --help for usage." >&2; exit 1;;
esac
