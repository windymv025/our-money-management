// Entry point of the Cloud Functions codebase: exports every Command (AD-5).
// Each Command is written with `defineCommand` (src/command/define_command.ts)
// in its own file under `src/commands/`, for example `recordConsent`
// (Story 1.6).
//
// No Command exists yet. P1 runs on the Spark plan, so nothing here is
// deployed; Commands run on the Firebase Emulator only
// (docs/firebase-environments.md).
export {};
