# Airline bag policies

Keeps the Pro bag check current. Claude reads each airline's own baggage page and records how many
personal items, carry-ons and checked bags its standard economy fare includes. The app shows those
counts; it never shows fee amounts.

## How it works

- **A new airline** (`POST /api/airline-policy {"code": "BA"}`): the first time anyone picks an
  airline the server doesn't have, it reads that airline's page now and saves the policy. From then
  on the airline is part of the weekly check. Everyone else gets the saved copy at no AI cost.
- **The weekly check** (`GET /api/refresh-airline-policies`, run daily by Vercel Cron): every saved
  airline whose last check is a week old is read again, up to 8 a day.
- **The app** (`GET /api/airline-policy`): every saved policy in one file, cached for an hour.

Each check costs as little as it can:

1. The server downloads the page itself (no AI). If the text matches last week's, it records the
   check and stops: no AI call.
2. A changed page is sent to Claude in one request, with no tools.
3. Only when the airline's site refuses the download (some block servers), or a new airline has no
   known page yet, does Claude fetch or search the page itself. Both tools are limited to the
   airline's own domain.

An answer is accepted only if:

- it found the allowance;
- every count is 0 to 3;
- its quoted sentence is really on the page;
- its source is on the airline's own site.

Anything else keeps the last good policy, and that airline waits a day before trying again.

## Limits on AI use

| Guard | Default | Setting |
|---|---|---|
| Only airlines in `data/airlines.json` are accepted | 45 airlines | edit the file |
| New airlines pulled per day, across all users | 20 | `NEW_PULLS_PER_DAY` |
| Weekly checks per daily cron run | 8 | `CHECKS_PER_RUN` |
| Unchanged page | no AI call | |
| Two people picking the same new airline | one pull (5-minute lock) | |
| After a failed pull | wait 1 day | |

Every AI call logs one line (`airline_policy_ai_call`) with its token counts.

## Model and cost

The model is `claude-opus-5-5`, at low effort. To change it, set `CLAUDE_MODEL` (for example
`claude-haiku-5-5`, which costs about 1/40th as much).

An airline page is usually 10,000 to 40,000 tokens of text. One read with Opus 5.5 costs roughly
$0.05 to $0.20, and with Haiku 5.5 about $0.005. Only airlines someone has picked are checked
weekly, and unchanged pages are free. With all 45 airlines picked and every page changing every
week (the worst case), that is about $40 a month with Opus 5.5, or about $1 with Haiku 5.5.

## Set up (Vercel)

1. Create a Vercel project with **Root Directory** set to `server`.
2. Add a Blob store to the project (Storage → Blob). Vercel then sets `BLOB_READ_WRITE_TOKEN`.
3. Add environment variables:
   - `ANTHROPIC_API_KEY`: from the Claude Console.
   - `CRON_SECRET`: any long random string. Vercel Cron sends it to the refresh route.
   - Optional: `CLAUDE_MODEL`, `NEW_PULLS_PER_DAY`, `CHECKS_PER_RUN`.
4. Deploy. Then set `AirlinePolicyEndpoint` in `project.yml` to
   `https://<your-project>.vercel.app/api/airline-policy` and run `xcodegen generate`.

Until step 4, the app uses its 8 bundled airlines and says it couldn't read the others.

## Develop

```bash
npm install
npm run typecheck
npm test
```

`data/airlines.json` is also bundled into the app as its airline list (see `project.yml`). To add
an airline, add its IATA code, name and domain. `policyUrl` is optional: without it, the first pull
searches the airline's site for its baggage page.
