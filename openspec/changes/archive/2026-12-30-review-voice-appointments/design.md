# Design

## Context

See proposal.md for the motivation. Today a tool declares `_meta["homebuddy/confirmation"]` as `none` or as the name of its preview tool, and a preview always means a critical action: only a press runs it, and 60 seconds without a decision discard it. `create_appointment` declares `none`. voiceBuddy must stay free of product-specific behavior, so it cannot treat `create_appointment` specially.

## Goals / Non-Goals

**Goals:**
- One generic mechanism that every product can declare.
- The protection of critical actions does not become weaker.

**Non-Goals:**
- A setting for the 15 seconds or for switching the window off.
- Editing fields inside the window. Corrections are spoken.

## Decisions

### 1. A second declaration, not a new value of the first

A reviewed tool names its preview in `homebuddy/confirmation` as before and adds `homebuddy/confirmation-kind: "review"`. A missing or unknown kind means critical, and so does `review` on a tool with `destructiveHint`. An older voiceBuddy (before 2.1.0) ignores the new key and treats the call as critical: nothing is stored without a press, a spoken yes does nothing, and the request is discarded after 60 seconds. It also drops the labelled `fields` of the preview, so its window shows only the appointment's title, without date, time, or participants. The user would confirm what they cannot see, so this is not a safe fallback; see the Migration Plan. Encoding the kind in the existing value (`review:preview_x`) would make an older voiceBuddy hide the tool.

### 2. The window is filled by the product

As for critical actions, the texts come from the product's preview, not from the model. The user therefore sees what will be stored, not what the assistant claims. A preview item may carry labelled `fields` for the detailed description.

### 3. A spoken yes is allowed only for reviews

The model gets a tool to confirm. It is accepted only for a review, and only after the user has spoken since the window opened, so the model cannot confirm its own request. The remaining risk is a misunderstood answer, which creates an appointment that is easy to delete. Before this change it would have been created without any question.

### 4. Fifteen seconds of silence, not of clock time

The countdown runs while nobody speaks and no action runs, and starts again at 15 after each interruption. Counting from the opening of the window would use up the time while the assistant is still asking, and could store an appointment in the middle of a correction. Recognition needs up to a few seconds, so the beginning of speech stops the time, not the recognized text.

### 5. Leaving discards, asking to finish does not

If the conversation breaks off (second press of the button, hidden page, sign-out, lost connection, maximum duration), nothing is stored, as for every open confirmation today; the element says so. When the user only says that nothing more is needed, or the daily limit is reached, the end waits for the window. "Create it, thanks, that's all" must not lose the appointment.

## Risks / Trade-offs

- [A wrong appointment is stored because nobody looks at the screen] → The assistant asks aloud, and announces that it was saved. This is the behavior the owner asked for.
- [A short answer is recognized as nothing or as other words, so a refusal goes unnoticed and time stores the record] → Accepted limit of the countdown. It was seen in the verification below. The window stays visible, Cancel always works, and the appointment is easy to delete.
- [The assistant's own voice reaches the microphone and is taken for an answer] → voiceBuddy filters what it can tell apart. In the verification below, a misheard rest of the assistant's question once led the model to confirm while nobody had spoken.
- [Constant background speech keeps the countdown from finishing] → The user can press Confirm; at the maximum duration the conversation ends with the message that nothing was saved.
- [Every creation takes longer] → A "yes" or a press ends the wait at once.

## Migration Plan

1. Release voiceBuddy. Nothing changes yet, because no tool declares a review.
2. Release calendarBuddy. The window appears.

Rollback: set a calendarBuddy release before 2.5.0; creation then runs directly again, without a window. voiceBuddy MUST NOT be rolled back alone to a release before 2.1.0 while calendarBuddy declares the review: roll calendarBuddy back first, then voiceBuddy.

## Verification

Done on 2026-12-30 in the local stack with calendarBuddy 3.0.0 and voiceBuddy 3.0.0, composed mode with Claude (Haiku), with a headless browser whose microphone was fed synthetic speech from the installation's own speech service and, in part, the loudspeaker at 6 percent. The language setting of the installation was fixed to Russian and was not changed, so German was spoken to an assistant set to Russian.

- Spoken yes, Confirm, 15 seconds of silence, spoken no, Cancel, and a spoken correction worked in Russian and German. A refusal of several words that began in the last two seconds stored nothing.
- A lone "нет" or "nein" in the last two seconds: of five tries, three discarded the appointment, and two stored it, because the word was recognized as nothing (Russian) or as other words (German).
- A lone "Стоп" held the countdown in both Russian tries. A lone "Stopp" failed in both German tries: it was recognized as nothing or as another word, and time stored the appointment.
- With the loudspeaker in the microphone and nobody speaking, the assistant's misheard question once made the model confirm before the 15 seconds were over.
- A deletion ignored a spoken yes and was discarded after 60 seconds.
- Titles, a note, and a member name shown in the window were not found in container logs, Loki, Tempo, Prometheus, or voiceBuddy's database.

Open: the all-in-one mode with OpenAI, German with the language set to German or automatic, and the owner's trial on the tablet (voiceBuddy's task 2.7).
