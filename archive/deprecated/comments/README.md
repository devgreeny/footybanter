# Deprecated Comment System

**Archived:** December 2025

## Overview

These files implemented a per-banter comment system that has been replaced by the **Game Thread** feature.

## Files

- `Comment.swift` - Model for individual comments
- `CommentManager.swift` - Service for fetching/posting comments on banters
- `CommentsView.swift` - UI for viewing/adding comments on a banter

## Why Deprecated?

The per-banter comment system was replaced with a per-match **Game Thread** feature that:

1. Creates a shared conversation space for ALL friends watching a match
2. Allows @mentions for tagging friends
3. Is active from 24 hours before kickoff until 5 hours after the match ends
4. Provides a more engaging "match day chat" experience vs isolated comments

## Replacement Files

- `Banter/Models/GameThreadMessage.swift`
- `Banter/Services/GameThreadManager.swift`
- `Banter/Views/Feed/GameThreadView.swift`

