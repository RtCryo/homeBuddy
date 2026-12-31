# Tasks

Root tasks coordinate and verify. Service code is implemented and tested in the linked per-service changes.

## 1. voiceBuddy: `answer-reviews-directly` and `add-speech-speed`

- [x] 1.1 Verify that both changes are merged with passing checks (voiceBuddy pull requests 26 and 27), and that release 3.2.0 has published the images. Released as 3.2.0 (voiceBuddy pull request 28).

## 2. Root workspace

- [x] 2.1 Describe the behavior and the setting in `README.md`.

## 3. Verification in the installation

- [x] 3.1 In the composed mode, say yes and no 1.5, 2.5, and 4 seconds after the window opens, at two levels of the loudspeaker. Verify that no refusal is stored, and how soon the window closes. Verified on 2026-12-31 with a test account, synthetic speech, and Claude Haiku. All six refusals canceled the appointment: five without the model, 0.5 to 2.5 seconds after the word ended, and "А нет" through the model. Of six agreements, four stored at once. One, spoken over the loud question, was not heard, and time stored the appointment. One conversation was lost before the window opened, because a piece of sound took more than five seconds while several browsers were being tested; repeated alone, it stored at once.
- [x] 3.2 Verify that silence still stores after 15 seconds, and that a correction still opens a new window. Verified on 2026-12-31: silence stored after 15 seconds, and "Нет, в шестнадцать часов" opened a new window with 16:00.
- [x] 3.3 Verify that the speed changes the length of the sample, and that an installation that has not set it speaks as before. Verified on 2026-12-31: the same sample lasts 5.4 seconds at 1.0, 7.8 at 0.7, and 3.6 at 1.5, and the page showed 1.0 after the update.
- [x] 3.4 With the owner, repeat yes and no on the tablet. The owner tried both on 2026-12-31 with 3.2.0 and reported that they worked.

## 4. Completion

- [x] 4.1 Archive this change, then open the pull request. Verify that `openspec validate --all --strict` passes.
