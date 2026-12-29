# Design

## Context

The element is `position: fixed` inside a shadow root, 16 px from the right and the bottom, and its host is 88 px high. See [proposal.md](proposal.md) for the motivation.

## Goals / Non-Goals

**Goals:** one optional, declarative way to place the button, without a new contract version.

**Non-Goals:** other corners, dragging the button, and hiding it on some pages.

## Decisions

### 1. CSS custom properties instead of registration options

They cross the shadow root, may differ per media query, and apply before `register` runs. The element already takes the design tokens this way. Unknown properties are ignored, so old and new versions of both sides work together, and the contract version stays 1.

*Alternative:* fields in `register(...)`. Rejected, because a product would have to measure breakpoints in JavaScript and call it again.

### 2. The product answers for the reserved room

Only the product knows its scrolling areas. The default stays safe for products that do nothing.

## Risks / Trade-offs

- [A product sets the room to 0 and forgets its own padding, so the button covers a control] → The contract makes it the product's duty, and calendarBuddy's plan tests it.
- [Large distances push the button out of a small window] → Products set distances per breakpoint; calendarBuddy checks 1440, 1024, 768, and 375 px.

## Migration Plan

Release voiceBuddy, set its version in the installation, then release calendarBuddy. Either can be rolled back alone; the strip returns in that case.
