# 🔎 People Search Skill

A sales contact intelligence skill for [OpenClaw](https://openclaw.ai) agents — powered by [Exa.ai](https://exa.ai).

Find decision makers, research meeting attendees, map org charts, and enrich LinkedIn profiles. Built for sales reps who need the right contact, fast.

## What It Does

| Command | Use Case |
|---------|----------|
| `find` | Quick lookup — "Find Sarah Chen at Datadog" |
| `contacts` | Role-based search — "Who's the VP of Sales at Stripe?" |
| `profile` | Deep dive — LinkedIn + recent posts/activity for pre-call prep |
| `company-team` | Org mapping — Find the entire leadership team |
| `enrich` | Pull full data from LinkedIn URLs |

## Installation

### Via OpenClaw

Copy into your workspace skills directory:

```
~/.openclaw/workspace/skills/people-search/
├── SKILL.md
└── scripts/
    └── people-search.sh
```

### Manual

```bash
git clone https://github.com/Nick5893/people-search-skill.git
cd people-search-skill
chmod +x scripts/people-search.sh
export EXA_API_KEY="your-key-here"
```

## Quick Start

```bash
# Find a specific person
./scripts/people-search.sh find "Jane Smith VP Engineering Acme Corp"

# Find contacts by role at a company
./scripts/people-search.sh contacts --company "Snowflake" --role "Director of Sales"

# Full profile with recent activity (perfect for call prep)
./scripts/people-search.sh profile --name "Sarah Chen" --company "Datadog"

# Map a company's leadership team
./scripts/people-search.sh company-team --company "Stripe"

# Enrich a LinkedIn URL
./scripts/people-search.sh enrich "https://linkedin.com/in/janesmith"
```

## Sales Workflows

### Pre-Call Prep (2 minutes)
```bash
# Who am I meeting?
./scripts/people-search.sh profile --name "Mike Johnson" --company "Acme Corp"

# Who else might be in the room?
./scripts/people-search.sh contacts --company "Acme Corp" --role "VP Engineering"
```
You get: LinkedIn background, career history, recent posts (icebreaker material), communication style signals, and potential allies/blockers in the org.

### Prospecting a New Account
```bash
# Map the org
./scripts/people-search.sh company-team --company "Target Corp"

# Find your ideal buyer
./scripts/people-search.sh contacts --company "Target Corp" --role "Head of Revenue Operations"

# Research the champion
./scripts/people-search.sh profile --name "Lisa Park" --company "Target Corp"
```

### Multi-Threading a Deal
```bash
# Find all the stakeholders
./scripts/people-search.sh contacts --company "Acme" --role "VP" --num 20
./scripts/people-search.sh contacts --company "Acme" --role "Director" --num 20
```

## How It Works

Uses [Exa.ai](https://exa.ai)'s neural search to find people **semantically** — not just keyword matching. Searches are scoped to LinkedIn by default for professional context.

The `profile` command runs two searches:
1. **LinkedIn profile** — title, company, career history
2. **Recent activity** — posts, articles, interviews, conference talks (last 90 days)

All data from publicly available sources. No scraping, no API violations.

## Requirements

- **`EXA_API_KEY`** — Get one at [exa.ai](https://exa.ai) (free tier available)
- **`curl`** — Standard on macOS/Linux
- **`jq`** — Recommended for pretty output (optional, falls back to raw JSON)

## With OpenClaw Agents

When deployed as an OpenClaw skill, your AI agent can use natural language:

> "Find me the VP of Engineering at Datadog"
> "Who's the leadership team at Snowflake?"
> "Prep me for my call with Sarah Chen at Stripe"
> "Find contacts in revenue operations at Acme Corp"

The agent reads the SKILL.md, knows which command to run, and returns structured results in your chat (Slack, Telegram, etc.).

## License

MIT

## Credits

Built by [Nick Muldrow](https://github.com/Nick5893) • Powered by [Exa.ai](https://exa.ai) • Made for [OpenClaw](https://openclaw.ai)
