---
description: Read and summarize a Teams chat or channel
argument-hint: [chat-name]
---

# Teams Chat Reader

Read and summarize a specific Microsoft Teams chat or channel using browser automation.

## Target Chat

The user wants to read: **$ARGUMENTS**

If no chat name is provided, ask the user which chat they want to read.

## Step 1: Get Browser Context

Use `mcp__claude-in-chrome__tabs_context_mcp` to check for existing tabs.

## Step 2: Find or Open Teams

Look for an existing Teams tab (URL contains `teams.microsoft.com` or `teams.cloud.microsoft`).

If no Teams tab exists:
1. Create a new tab with `mcp__claude-in-chrome__tabs_create_mcp`
2. Navigate to `https://teams.microsoft.com` with `mcp__claude-in-chrome__navigate`

## Step 3: Navigate to Chat

1. Click the "Chat" button in the left navigation if not already in chats
2. Use `mcp__claude-in-chrome__read_page` to find the chat list
3. Look for the chat matching the user's request
4. Click on it to open it

If the chat isn't visible in the list, use the search box to find it.

## Step 4: Read Messages

Use `mcp__claude-in-chrome__read_page` with `depth: 8` to read the chat messages. Focus on the message content area.

## Step 5: Summarize

Present the messages in chronological order with:
- **Who** said it
- **When** (time)
- **What** they said (brief summary, not verbatim)

Then provide:
- Key topics discussed
- Any action items or decisions
- Anything that needs the user's response

$ARGUMENTS
