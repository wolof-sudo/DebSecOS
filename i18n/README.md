# Translations

English is the source language. Every other language is a separate package `debsecos-l10n-<lang>`.

- Shell (QML): strings use `qsTr()`. Template: `i18n/shell/debsecos-shell.ts` (regenerate with `lupdate shell -ts i18n/shell/debsecos-shell.ts`). One file per language: `i18n/shell/<lang>.ts`.
- Shell scripts and the mirror receiver: gettext, domain `debsecos`, template `i18n/po/debsecos.pot`.
- Android app: `android-mirror/app/src/main/res/values-<lang>/strings.xml`.
- Missing translation → English text is shown (Qt and Android both fall back automatically).

Contribute through Weblate (once set up) or a pull request. New language = copy `debsecos-l10n-de` to `debsecos-l10n-<lang>`.
