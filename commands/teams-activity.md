---
description: Check Teams activity feed and mentions
---

# Teams Activity Check

Check Microsoft Teams activity feed for unread messages, mentions, and reactions using browser automation.

## Step 1: Get Browser Context

Use `mcp__claude-in-chrome__tabs_context_mcp` to check for existing tabs.

## Step 2: Find or Open Teams

Look for an existing Teams tab (URL contains `teams.microsoft.com` or `teams.cloud.microsoft`).

If no Teams tab exists:
1. Create a new tab with `mcp__claude-in-chrome__tabs_create_mcp`
2. Navigate to `https://teams.microsoft.com` with `mcp__claude-in-chrome__navigate`
3. Wait for the page to load, then check if the user is logged in

## Step 3: Navigate to Activity Feed

If not already on the Activity view, click the "Activity" button in the left navigation.

## Step 4: Read Activity Feed

Use `mcp__claude-in-chrome__read_page` with the activity list element to read all activity items. Use `depth: 8` to get message details.

## Step 5: Summarize

Present a clear summary organized by:

### Mentions (@you)
List all messages where someone mentioned the user, with:
- Who mentioned them
- What they said (brief)
- Which chat/channel
- Time

### Reactions
List reactions to the user's messages (grouped, not individually)

### Other Activity
Any other relevant activity items

### Action Items
Flag any messages that appear to need a response or action from the user.

$ARGUMENTS
