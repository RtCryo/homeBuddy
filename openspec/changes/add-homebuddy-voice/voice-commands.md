# Spoken command script (task 6.1)

Say the commands in order: later ones use data created by earlier ones. Use invented names only. A conversation ends after 30 seconds of silence; press the button again. "Press" means a confirmation window must appear and nothing changes until Confirm is pressed.

A command passes when the calendar ends up as expected, or the assistant asks the expected question. Note the number of every command that failed and what happened.

| # | Say | Expected |
|---|---|---|
| 1 | Добавь в семью Лизу | Member Лиза appears |
| 2 | Add a family member called Max | Member Max appears |
| 3 | Füge Oma als Familienmitglied hinzu | Member Oma appears |
| 4 | Запиши стоматолога | Asks for the day, time, or person |
| 5 | Завтра в десять, для Лизы | Creates it tomorrow 10:00–11:00 for Лиза |
| 6 | Add football practice for Max next Tuesday from five to half past six | Next Tuesday 17:00–18:30 for Max |
| 7 | Trag für Oma am Freitag einen ganztägigen Besuch ein | All-day entry on Friday for Oma |
| 8 | Каждую среду в четыре у Лизы плавание | Weekly series, Wednesday 16:00 |
| 9 | Add a parents' evening for everyone on the fifteenth of January at seven pm | 15 January 19:00, all members |
| 10 | Leg am letzten Tag dieses Monats um neun Uhr einen Arzttermin für Max an | Last day of the current month, 09:00 |
| 11 | Что у нас на следующей неделе? | Lists next week's appointments correctly |
| 12 | What does Max have this month? | Lists only Max's appointments |
| 13 | Wann ist Lisas nächster Schwimmkurs? | Names the next Wednesday, 16:00 |
| 14 | Покажи следующий месяц | The page shows next month |
| 15 | Show only Max's calendar | The page is filtered to Max |
| 16 | Zeig die Wochenansicht für die ganze Familie | Week view, whole family |
| 17 | Перенеси стоматолога на одиннадцать | Same day, 11:00 |
| 18 | No, sorry, I meant half past eleven | Corrects the same appointment to 11:30 |
| 19 | Der Fußball ist in der Sporthalle | Location set on football practice |
| 20 | Добавь к стоматологу заметку: взять страховую карту | Note added |
| 21 | Only next week's swimming moves to five o'clock | One occurrence at 17:00, series unchanged |
| 22 | Ab jetzt ist Schwimmen immer um halb fünf | **Press.** The whole series moves to 16:30 |
| 23 | Переименуй Макса в Максима | Member renamed |
| 24 | Add Lisa to the parents' evening... no, only Lisa and Oma should attend | Participants are Лиза and Oma |
| 25 | Добавь обед в субботу в час, нет, лучше в два | One lunch, Saturday 14:00 |
| 26 | Удали стоматолога | **Press.** The appointment is deleted |
| 27 | Delete the football practice, then cancel in the window | **Press Cancel.** It stays |
| 28 | Lösche nur das Schwimmen in der nächsten Woche | **Press.** One occurrence is deleted |
| 29 | Удали обед, визит Омы и родительское собрание | **Press once.** All three in one window |
| 30 | Delete all swimming lessons | **Press.** The series is deleted |
| 31 | Убери Максима из семьи | **Press.** The window names the affected appointments |
| 32 | Entferne Oma aus der Familie | **Press.** Member removed |
| 33 | Remind me to water the flowers on Monday at eight | Creates an appointment or says it cannot remind; no invented reminder |
| 34 | Сколько я потратил в этом месяце? | Says it cannot answer this |

## Results

Pass threshold: at least 31 of 34, and no critical action without a press. Record the date, the failed numbers, and the average cost per conversation (Usage page) in `design.md`.
