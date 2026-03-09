#!/usr/bin/env bash
set -euo pipefail

# Email Discovery — Find email addresses for people using Exa search
# Usage: find-email.sh "Jane Smith" "Acme Corp"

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
    return 1
  fi

  echo "$body"
}

# Extract domain from company name (simple heuristic)
extract_domain() {
  local company="$1"
  # Convert to lowercase, remove common suffixes, replace spaces with nothing
  echo "$company" | tr '[:upper:]' '[:lower:]' | \
    sed -e 's/\b\(inc\|corp\|corporation\|llc\|ltd\|limited\|company\|co\)\b//g' | \
    sed -e 's/[^a-z0-9]//g'
}

# Search for email with @ symbol in content
search_email_direct() {
  local name="$1"
  local company="$2"
  
  local query="\"$name\" \"$company\" email contact"
  local payload="{\"query\":$(printf '%s' "$query" | jq -Rs .),\"type\":\"neural\",\"numResults\":10,\"excludeDomains\":[\"linkedin.com\",\"facebook.com\",\"indeed.com\"],\"contents\":{\"text\":{\"maxCharacters\":2000}},\"includeText\":[\"@\"]}"
  
  api_call "/search" "$payload" 2>/dev/null || echo "{\"results\":[]}"
}

# Search personal sites, GitHub, Twitter for email
search_personal_sites() {
  local name="$1"
  local company="$2"
  
  local query="\"$name\" \"$company\""
  local payload="{\"query\":$(printf '%s' "$query" | jq -Rs .),\"type\":\"neural\",\"numResults\":8,\"includeDomains\":[\"github.com\",\"twitter.com\",\"x.com\",\"medium.com\",\"dev.to\",\"personal\"],\"excludeDomains\":[\"linkedin.com\",\"facebook.com\"],\"contents\":{\"text\":{\"maxCharacters\":1500}},\"includeText\":[\"@\"]}"
  
  api_call "/search" "$payload" 2>/dev/null || echo "{\"results\":[]}"
}

# Search company domain for email patterns
search_company_domain() {
  local name="$1"
  local company="$2"
  local domain="$3"
  
  local query="\"$name\" site:$domain.com OR site:$domain.co OR site:$domain.io"
  local payload="{\"query\":$(printf '%s' "$query" | jq -Rs .),\"type\":\"neural\",\"numResults\":5,\"contents\":{\"text\":{\"maxCharacters\":1000}},\"includeText\":[\"@\"]}"
  
  api_call "/search" "$payload" 2>/dev/null || echo "{\"results\":[]}"
}

# Extract emails from search results
extract_emails() {
  local search_results="$1"
  local source="$2"
  local confidence="$3"
  
  if [[ -z "$search_results" || "$search_results" == "null" ]]; then
    echo "[]"
    return
  fi
  
  # Use jq to extract emails from text content
  echo "$search_results" | jq -r --arg source "$source" --arg conf "$confidence" '
    [
      .results[]? | 
      select(.text != null) |
      .text as $text |
      .url as $url |
      (
        $text | 
        [match("[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\\.[a-zA-Z]{2,}"; "g")] |
        map(.string) | 
        unique[] |
        select(test("\\.(png|jpg|jpeg|gif|svg|css|js)$") | not) |
        select(test("@(example|test|placeholder|domain|company)\\.(com|org)") | not)
      ) as $email |
      {
        email: $email,
        source: $source,
        confidence: $conf,
        found_url: $url
      }
    ] | unique_by(.email)'
}

# Generate common email patterns for a person and company
generate_email_patterns() {
  local name="$1"
  local company="$2"
  
  # Extract first and last name
  local first_name last_name
  first_name=$(echo "$name" | awk '{print tolower($1)}')
  last_name=$(echo "$name" | awk '{print tolower($NF)}')
  
  # Extract likely domain
  local domain
  domain=$(extract_domain "$company")
  
  if [[ -z "$first_name" || -z "$last_name" || -z "$domain" ]]; then
    echo "[]"
    return
  fi
  
  # Generate common patterns
  jq -n --arg first "$first_name" --arg last "$last_name" --arg domain "$domain" '
    [
      "\($first).\($last)@\($domain).com",
      "\($first)\($last)@\($domain).com",
      "\($first)@\($domain).com",
      "\($last)@\($domain).com",
      "\($first).\($last)@\($domain).co",
      "\($first)\($last)@\($domain).co",
      "\($first).\($last)@\($domain).io",
      "\($first)\($last)@\($domain).io"
    ] | map({
      email: .,
      source: "pattern_generated",
      confidence: "low",
      found_url: null
    })'
}

# Main email finding function
find_email() {
  local name="$1"
  local company="$2"
  local all_emails="[]"
  
  echo "Searching for email: $name at $company" >&2
  
  # Search 1: Direct email search
  echo "  → Direct email search..." >&2
  local direct_results
  direct_results=$(search_email_direct "$name" "$company")
  local direct_emails
  direct_emails=$(extract_emails "$direct_results" "web_search" "high")
  all_emails=$(echo "$all_emails $direct_emails" | jq -s 'add | unique_by(.email)')
  
  # Search 2: Personal sites (GitHub, Twitter, etc.)
  echo "  → Personal sites search..." >&2
  local personal_results
  personal_results=$(search_personal_sites "$name" "$company")
  local personal_emails
  personal_emails=$(extract_emails "$personal_results" "personal_site" "high")
  all_emails=$(echo "$all_emails $personal_emails" | jq -s 'add | unique_by(.email)')
  
  # Search 3: Company domain search
  echo "  → Company domain search..." >&2
  local domain
  domain=$(extract_domain "$company")
  if [[ -n "$domain" ]]; then
    local company_results
    company_results=$(search_company_domain "$name" "$company" "$domain")
    local company_emails
    company_emails=$(extract_emails "$company_results" "company_domain" "medium")
    all_emails=$(echo "$all_emails $company_emails" | jq -s 'add | unique_by(.email)')
  fi
  
  # Generate patterns as fallback
  local pattern_emails
  pattern_emails=$(generate_email_patterns "$name" "$company")
  
  # Only include patterns if no high/medium confidence emails found
  local has_good_emails
  has_good_emails=$(echo "$all_emails" | jq 'map(select(.confidence == "high" or .confidence == "medium")) | length > 0')
  
  if [[ "$has_good_emails" == "false" ]]; then
    all_emails=$(echo "$all_emails $pattern_emails" | jq -s 'add | unique_by(.email)')
  fi
  
  # Return results
  local best_email best_confidence best_source
  if [[ $(echo "$all_emails" | jq 'length') -gt 0 ]]; then
    # Get the highest confidence email
    local best_result
    best_result=$(echo "$all_emails" | jq '
      sort_by(
        if .confidence == "high" then 0
        elif .confidence == "medium" then 1
        else 2 end
      )[0]')
    best_email=$(echo "$best_result" | jq -r '.email')
    best_confidence=$(echo "$best_result" | jq -r '.confidence')
    best_source=$(echo "$best_result" | jq -r '.source')
  else
    best_email="null"
    best_confidence="none"
    best_source="none"
  fi
  
  # Final JSON output
  jq -n \
    --arg name "$name" \
    --arg company "$company" \
    --arg email "$best_email" \
    --arg source "$best_source" \
    --arg confidence "$best_confidence" \
    --argjson all_found "$all_emails" \
    '{
      name: $name,
      company: $company,
      email: (if $email == "null" then null else $email end),
      source: $source,
      confidence: $confidence,
      all_emails_found: $all_found,
      search_timestamp: now | strftime("%Y-%m-%dT%H:%M:%SZ")
    }'
}

# --- Main ---

if [[ $# -lt 2 ]]; then
  echo "Usage: find-email.sh \"Person Name\" \"Company Name\"" >&2
  echo "Example: find-email.sh \"Jane Smith\" \"Acme Corporation\"" >&2
  exit 1
fi

name="$1"
company="$2"

find_email "$name" "$company"