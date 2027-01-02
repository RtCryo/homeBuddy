# Privacy policy

homeBuddy is software that a household runs on its own computer. The project operates no server and receives no data from any installation. Whoever runs an installation is responsible for the data in it.

## Google Calendar

The synchronization with Google Calendar is optional. A homeBuddy user turns it on under Settings by signing in to a Google account, and homeBuddy asks Google for two permissions:

- to read the list of the account's calendars, in order to find the main calendar,
- to read and change the events of the account's calendars.

homeBuddy reads and writes the events of the main calendar only: title, time, repetition, location, and description. It uses them to keep that calendar and the homeBuddy calendar the same, and for nothing else.

## Where the data is stored

- Appointments are stored in the database of the installation, on the computer that runs it, and in the backups made of that database.
- The access to Google (the refresh token) is stored in that database, encrypted with a key that is kept outside it.
- Logs and metrics contain neither the access nor the contents of appointments.

## Who else receives data

- Google receives the appointments that are synchronized to the main calendar.
- Appointments that came from Google are appointments like all others in homeBuddy. If the installation's voice assistant is set up with an AI provider (OpenAI or Anthropic) and a user asks it about the calendar, the appointments needed for the answer, including these, are sent to that provider.
- Nothing is sold, used for advertising, or used to train models by homeBuddy.

## Ending the access

Disconnect under Settings in homeBuddy: homeBuddy ends the access at Google, deletes the stored access, and synchronizes nothing more. Appointments stay on both sides until you delete them there. The access can also be ended at any time at <https://myaccount.google.com/connections>.

## Contact

Open an issue at <https://github.com/RtCryo/homeBuddy/issues>.
