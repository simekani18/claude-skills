---
description: Check and summarize Outlook inbox
argument-hint: [filter]
---

# Outlook Inbox Check

Check and summarize the Outlook inbox using browser automation.

## Filter

Optional filter from user: **$ARGUMENTS**

Filters could be: "unread", "today", "from [person]", "about [topic]", a number like "10" for last 10 emails, etc.

## Step 1: Get Browser Context

Use `mcp__claude-in-chrome__tabs_context_mcp` to check for existing tabs.

## Step 2: Find or Open Outlook

Look for an existing Outlook tab (URL contains `outlook.office.com`).

If no Outlook tab exists:
1. Create a new tab with `mcp__claude-in-chrome__tabs_create_mcp`
2. Navigate to `https://outlook.office.com` with `mcp__claude-in-chrome__navigate`

## Step 3: Navigate to Inbox

Make sure you're viewing the Inbox. Click "Email" in the left navigation if needed.

## Step 4: Apply Filters (if requested)

- If "unread": Click the Filter button and select unread
- If "from [person]": Use the search box
- If "today": Look at the date groupings
- Otherwise: Read the default inbox view

## Step 5: Read Email List

Use `mcp__claude-in-chrome__read_page` with the message list element to read visible emails. Use `depth: 8` to get sender, subject, and preview details.

## Step 6: Summarize

Present a clear summary organized by category:

### Needs Action
Emails that likely need a response or action (direct messages, requests, approvals)

### PRs & Code
GitHub notifications, PR reviews, build failures

### FYI / Notifications
Automated notifications, newsletters, team updates

### Calendar
Meeting invites, updates, cancellations

For each email show:
- **From**: sender name
- **Subject**: brief subject
- **Time**: when received
- **Preview**: one-line summary

$ARGUMENTS
