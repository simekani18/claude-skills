---
description: Get a combined summary of Teams and Outlook
---

# Work Summary - Teams + Outlook

Get a combined overview of what needs attention across Microsoft Teams and Outlook using browser automation.

## Step 1: Get Browser Context

Use `mcp__claude-in-chrome__tabs_context_mcp` to check for existing tabs.

## Step 2: Open Both Apps

Ensure both Teams and Outlook are open in Chrome tabs:

**Teams**: Look for tab with URL containing `teams.microsoft.com` or `teams.cloud.microsoft`. If not found, create a new tab and navigate to `https://teams.microsoft.com`.

**Outlook**: Look for tab with URL containing `outlook.office.com`. If not found, create a new tab and navigate to `https://outlook.office.com`.

## Step 3: Read Teams Activity

1. On the Teams tab, navigate to Activity feed
2. Read the activity list with `mcp__claude-in-chrome__read_page` (depth: 8)
3. Note all mentions, unread messages, and reactions

## Step 4: Read Outlook Inbox

1. On the Outlook tab, go to Inbox
2. Read the message list with `mcp__claude-in-chrome__read_page` (depth: 8)
3. Note all recent and unread emails

## Step 5: Combined Summary

Present a unified view:

### Action Items (needs your response)
Items from both Teams and Outlook that need the user's attention, ordered by priority:
- Direct mentions in Teams asking for something
- Emails requiring a reply
- PR reviews requested
- Meeting invites needing response

### Updates (FYI)
- Reactions to your messages
- PR merge notifications
- Build status updates
- Team announcements

### Calendar
- Upcoming meetings or reminders visible

### Stats
- Unread Teams mentions: X
- Unread emails: X
- PRs needing attention: X

$ARGUMENTS
