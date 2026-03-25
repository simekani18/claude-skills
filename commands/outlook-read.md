---
description: Read a specific email in Outlook
argument-hint: [email-subject-or-sender]
---

# Outlook Email Reader

Read and summarize a specific email in Outlook using browser automation.

## Target Email

The user wants to read: **$ARGUMENTS**

If no email is specified, ask the user which email they want to read.

## Step 1: Get Browser Context

Use `mcp__claude-in-chrome__tabs_context_mcp` to check for existing tabs.

## Step 2: Find or Open Outlook

Look for an existing Outlook tab (URL contains `outlook.office.com`).

If no Outlook tab exists:
1. Create a new tab with `mcp__claude-in-chrome__tabs_create_mcp`
2. Navigate to `https://outlook.office.com` with `mcp__claude-in-chrome__navigate`

## Step 3: Find the Email

1. First check if the email is visible in the current message list
2. If not, use the search box to search for the subject or sender
3. Click on the matching email to open it in the reading pane

## Step 4: Read Email Content

Use `mcp__claude-in-chrome__read_page` focusing on the reading pane area to get the full email content. Use `depth: 10` for detailed content.

## Step 5: Summarize

Present:
- **From**: sender
- **To**: recipients
- **Date**: when sent
- **Subject**: full subject

Then provide a concise summary of the email content, highlighting:
- Key points or requests
- Any action items for the user
- Any deadlines mentioned
- Links or attachments referenced

Do NOT reproduce the full email text verbatim.

$ARGUMENTS
