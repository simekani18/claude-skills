---
description: Send a message in a Teams chat
argument-hint: [chat-name] [message]
---

# Teams Message Sender

Send a message in a Microsoft Teams chat using browser automation.

## Input

The user wants to send: **$ARGUMENTS**

Parse the arguments to determine:
1. Which chat/channel to send to
2. What message to send

If either is unclear, ask the user to clarify.

## Step 1: Get Browser Context

Use `mcp__claude-in-chrome__tabs_context_mcp` to check for existing tabs.

## Step 2: Find or Open Teams

Look for an existing Teams tab (URL contains `teams.microsoft.com` or `teams.cloud.microsoft`).

If no Teams tab exists:
1. Create a new tab with `mcp__claude-in-chrome__tabs_create_mcp`
2. Navigate to `https://teams.microsoft.com` with `mcp__claude-in-chrome__navigate`

## Step 3: Navigate to the Chat

1. Click "Chat" in the left navigation
2. Find the target chat in the list or use search
3. Click to open it

## Step 4: Confirm Before Sending

**IMPORTANT: Always show the user the exact message you're about to send and which chat it will go to. Wait for explicit confirmation before sending.**

Example:
> I'm about to send this message in **[Chat Name]**:
> "[message text]"
> Should I send it?

## Step 5: Send Message

After user confirms:
1. Click the message input box ("Type a message")
2. Use `mcp__claude-in-chrome__form_input` to type the message
3. Click the Send button or use keyboard shortcut

## Step 6: Confirm Sent

Verify the message appears in the chat and confirm to the user.

$ARGUMENTS
