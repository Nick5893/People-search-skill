---
name: people-search
description: >
  Find contacts, decision makers, and build attendee profiles for sales calls.
  Search by name, company, role, or LinkedIn URL. Powers pre-call prep, prospecting,
  and account mapping.
homepage: https://github.com/Nick5893/people-search-skill
metadata:
  openclaw:
    emoji: "🔎"
    requires:
      bins: ["curl"]
      env: ["EXA_API_KEY"]
    install: []
    tags: ["sales", "prospecting", "people-search", "linkedin", "contacts", "enrichment"]
---

# 🔎 People Search — Sales Contact Intelligence

Find anyone, anywhere. Built for sales reps who need to find decision makers, research attendees before calls, and map account org charts — all from the command line or through your AI agent.

## When to Use

**Triggers:**
- "Find [person] at [company]"
- "Who's the VP of Engineering at [company]?"
- "Get me contacts at [company]"
- "Research [person] before my call"
- "Map the leadership team at [company]"
- "Enrich this LinkedIn profile"
- "Who are the decision makers at [company]?"
- "Find me the CTO at [company]"

## Requirements

- `EXA_API_KEY` environment variable ([get one here](https://exa.ai))
- `curl` (standard on all systems)
- `jq` recommended (falls back to raw JSON)

## Commands

### `find` — Quick person lookup
Search for a specific person by name, company, and/or title. Returns LinkedIn profiles.

```bash
scripts/people-search.sh find "Sarah Chen VP Engineering Datadog"
scripts/people-search.sh find "Jane Smith Acme Corp" --num 3
```

### `contacts` — Find people at a company by role
Find everyone matching a role at a target company.

```bash
scripts/people-search.sh contacts --company "Stripe" --role "Head of Sales"
scripts/people-search.sh contacts --company "Snowflake" --role "Director of Engineering" --num 5
```

### `profile` — Deep attendee profile
Full profile with LinkedIn data + recent posts/activity. Perfect for pre-call prep.

```bash
scripts/people-search.sh profile --name "Jane Smith" --company "Acme Corp"
```

Returns:
- LinkedIn profile (title, background, career history)
- Recent posts, articles, interviews, quotes (last 90 days)
- Use for: icebreakers, understanding what they care about, communication style

### `company-team` — Map leadership team
Find the executive team at any company.

```bash
scripts/people-search.sh company-team --company "Snowflake"
scripts/people-search.sh company-team --company "Datadog" --roles "CTO VP Director"
```

### `enrich` — Extract data from LinkedIn URLs
Pull full profile data from one or more LinkedIn URLs.

```bash
scripts/people-search.sh enrich "https://linkedin.com/in/janesmith"
scripts/people-search.sh enrich "https://linkedin.com/in/person1" "https://linkedin.com/in/person2"
```

## Sales Workflows

### Pre-Call Prep
```bash
# 1. Find the person you're meeting
scripts/people-search.sh find "Sarah Chen Datadog"

# 2. Get their full profile + recent activity
scripts/people-search.sh profile --name "Sarah Chen" --company "Datadog"

# 3. Map who else might be on the call
scripts/people-search.sh contacts --company "Datadog" --role "VP Engineering"
```

### Prospecting into a New Account
```bash
# 1. Map the leadership team
scripts/people-search.sh company-team --company "Acme Corp"

# 2. Find your ideal buyer persona
scripts/people-search.sh contacts --company "Acme Corp" --role "Head of Revenue Operations"

# 3. Deep dive on the champion candidate
scripts/people-search.sh profile --name "Mike Johnson" --company "Acme Corp"
```

### Account Org Chart
```bash
# Find all the key players
scripts/people-search.sh contacts --company "Stripe" --role "VP" --num 20
scripts/people-search.sh contacts --company "Stripe" --role "Director" --num 20
scripts/people-search.sh contacts --company "Stripe" --role "Head of" --num 20
```

## How It Works

Uses [Exa.ai](https://exa.ai)'s neural search engine to find people semantically — not just keyword matching. Searches are scoped to LinkedIn by default for professional context. The `profile` command runs two parallel searches: one for the LinkedIn profile and one for recent public activity (posts, articles, interviews, conference talks).

All data comes from publicly available sources. No scraping, no LinkedIn API violations.

## Options Reference

| Command | Flag | Description | Default |
|---------|------|-------------|---------|
| `find` | `--num` | Number of results | `5` |
| `find` | `--text-length` | Max chars per result | `1500` |
| `contacts` | `--company` | Target company (required) | — |
| `contacts` | `--role` | Role/title to search | — |
| `contacts` | `--num` | Number of results | `10` |
| `profile` | `--name` | Person's name (required) | — |
| `profile` | `--company` | Their company | — |
| `profile` | `--num` | Activity results | `5` |
| `company-team` | `--company` | Target company (required) | — |
| `company-team` | `--roles` | Roles to search | `"CEO CTO CFO VP"` |
| `company-team` | `--num` | Number of results | `15` |
