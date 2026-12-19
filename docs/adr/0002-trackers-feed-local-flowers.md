# Trackers feed local flowers, Beehive owns no integrations

A flight can start from a ticket in a tracker (GitHub issues first, later Linear, Jira and others). The Queen fetches the ticket with the tools the Beekeeper's session already has (`gh`, an MCP server) and writes a snapshot flower into the flight folder (`.beehive/flights/<ID>/flower.md`). From there the flight is the flight it always was: bees receive a flower path and never learn about trackers. We chose this over shipping tracker clients because every client is code to maintain, needs credentials Beehive should not hold, and varies per team. The Beekeeper's own tools already carry their login.

## Consequences

- Only the Queen is tracker-aware. Bee prompts stay tracker-free, and there is no `trackers:` section in the hive config.
- The snapshot lives in the flight folder, which is gitignored, so a flight still starts from a clean working tree.
- The snapshot follows the flower template and starts with a `Source:` line (tracker, key, URL). Comments and attachments are left out unless the ticket text links to them.
- Acceptance criteria come only from the ticket. With none, the Queen stops and names the two fixes (add them to the ticket, or hand-write a flower). It never drafts criteria.
- Beehive only reads from trackers. Writing back (comments, status, links) is a later flower.
- If no tool can reach the tracker, the Queen stops and names what is missing. Which tools work well in practice is learned from real flights.
