# Stemwick, the app

See the [README](../README.md) one level up.

- `lib/app`: theme, router, the frame that puts the payment lab beside the phone on wide screens
- `lib/core`: money, regions, the HTTP client
- `lib/features/*/{domain,data,application,presentation}`: each layer only knows the ones before it
- `packages/payflow`: one payment from the button to the result
- `tool/`: draws the icons and contact sheets of the flowers
