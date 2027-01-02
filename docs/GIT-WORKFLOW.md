# Git and releases

GuildLoom uses Semantic Versioning and Conventional Commits. The release path is one feature branch, one reviewed pull request, a merge into `main`, an annotated version tag and one installable ZIP. Preserve published history, tags and assets.

## Versioning

Version 1.0.0 defines the compatibility surface as documented commands and aliases, the main binding, saved profile upgrades and access to GL4 networks. Use 1.0.1 for compatible fixes and 1.1.0 for compatible new features. Removing a public command, invalidating valid memberships or requiring an incompatible migration needs a major release, migration notes, `!` and a `BREAKING CHANGE:` footer. Internal Lua modules and visual layout may change.

All ten TOCs, Core, package metadata, lockfile and changelog must agree. Change the protocol and SavedVariables versions only when their formats require it. A change to a display label alone does not require either.

## Development and review

1. Branch from the current `main`, for example `feat/english-default`. Use a few focused commits with tests and documentation.
2. Write commit messages, code and documentation in English. Use a conventional type and scope, and explain the reason in the body where helpful. Record affected [requirement IDs](REQUIREMENTS.md) in a `Refs:` trailer.
3. For interface changes use English phrases as literal keys in `ns.L`. Add the German translations in `GuildLoom/Locale.lua`. Keep format arguments compatible. Never use translated labels as persistent identifiers or access checks.
4. Run the checks below. Keep the next changelog entry marked Unreleased until the release preparation commit. Update the version files and set the actual release date together.
5. Open a PR against `main` using the repository template. Link each affected ID to a real commit and tests. Include observed outcomes and pending in-game tests.
6. Review permissions, bounded queues, persistence, compatibility, both styles and both languages. Record findings and fixes in the PR. Verify the completed GitHub Actions run for the final head.
7. Merge with a regular merge commit to retain the development history. Confirm the merge has the reviewed contents and a successful run on `main`.

Example commit message

```text
feat(ui): localize the roster and hover panel

Follow the WoW client locale while keeping the same character identities.

Refs: GL-UI, GL-TOOLS
Tests: tests/ui.lua, tests/locale.lua
```

## Requirement coverage

| ID | Behavior | Relevant checks |
| --- | --- | --- |
| GL-ROLLS | Group loot, native popups, master loot, personal result sharing, local rolls, odds and BiS | `tests/rolls-native.lua`, `tests/rolls-hud.lua`, `tests/rolls-windows.lua`, `tests/rolls-sync.lua`, `tests/rolls-journal.lua` |
| GL-READER | Channel isolation, chat reader, guild cache, scoped retention, names and explicit native actions | `tests/chat-ui.lua`, `tests/chat-actions.lua`, `tests/chat-people.lua`, `tests/chat-inbox.lua`, `tests/chat-archive.lua` |
| GL-RANKS | Network hierarchy, delegation, permission gates, policy sync and appearance | `tests/ranks.lua`, `tests/rank-ui.lua`, `tests/rank-features.lua`, `tests/ui.lua`, `tests/officer-sync.lua` |
| GL-REPORTS | Member reports, improvement suggestions, delegated inbox, delivery, diagnostics and manual copy | `tests/access-feedback.lua`, `tests/feedback-delivery.lua`, `tests/suggestions.lua`, `tests/network-reports.lua`, `tests/inbox-ui.lua`, `tests/reports.lua`, `tests/report-ui.lua` |
| GL-PLUGINS | Module isolation, network lifecycle and optional EllesmereUI settings | `tests/plugins.lua`, `tests/plugins-ui.lua`, `tests/plugin-navigation.lua`, `tests/games-plugin.lua`, `tests/services-plugins.lua`, `tests/loot-ui.lua` |
| GL-LOOT | Native RCLootCouncil, automatic history sync, voting columns, attendance, grouped statistics and reports | `tests/loot-council.lua`, `tests/loot-sync.lua`, `tests/raid-tracker.lua`, `tests/loot-insights.lua`, `tests/loot-ui.lua` |
| GL-BIS | Local wishlist import, tooltips and assignment export | `tests/bis.lua`, `tests/loot-ui.lua` |
| GL-OFFI | New officer logins, local preference, preview and compatible partner sync | `tests/officer-sync.lua`, `tests/transport.lua`, `tests/ui.lua`, `scripts/verify-release.mjs` |
| GL-EMOJI | Chat rendering, drafts, picker and sprite order | `tests/emoji.lua`, `tests/emoji-ui.lua`, `tests/chatguard.lua`, `scripts/emoji-atlas.mjs --check` |
| GL-WELCOME | First login, tour, preferences, join and create paths, replay and deferral | `tests/welcome.lua`, `tests/access.lua`, `tests/access-ui.lua` |
| GL-ACCESS | Credentials, account access, alts, guests, roles and protected chat | `tests/access.lua`, `tests/access-ui.lua`, `tests/chatguard.lua`, `tests/access-services.lua`, `scripts/test-generator.mjs` |
| GL-AUTO | Discovery, reconnection, bounded transport, roster exchange, chat drafts | `tests/transport.lua`, `scripts/benchmark.lua`, `scripts/closed-benchmark.lua` |
| GL-PRIVACY | Per-guild sharing and local data boundaries | `tests/services.lua`, `tests/features.lua`, `tests/network.lua` |
| GL-COMMUNITY | Groups, events, sign-ups, polls and applications | `tests/features.lua`, `tests/services.lua`, `tests/suite-ui.lua` |
| GL-TOOLS | Commands, diagnostics, chat tabs, short labels, recipes, map and invitations | `tests/craft-directory.lua`, `tests/plugin-navigation.lua`, `tests/network.lua`, `tests/network-ui.lua`, `tests/bootstrap.lua`, `tests/chat-input.lua`, `tests/chat-style.lua`, `tests/private-chat.lua`, `tests/chat-windows.lua` |
| GL-SUITE | Hub actions, ownership and permissions | `tests/suite-ui.lua`, `tests/services.lua` |
| GL-UI | English defaults, German clients, Classic and Modern styles, HUD and roster | `tests/ui.lua`, `tests/locale.lua`, `scripts/check-locales.mjs` |
| GL-KEY | Key binding registration and main window toggle | `tests/bootstrap.lua`, `scripts/verify-release.mjs` and an in-game key binding check |

Use `git log --all --oneline --grep='Refs:.*GL-UI'` to trace a requirement. A documentation commit alone does not establish that a feature was implemented or tested.

## Checks and publication

- Run `npm ci`, `npm run check` and `npm test`. CI checks Lua 5.1 syntax, the manifest, versions, localization, both offline suites, two roster benchmarks, the offline key generator and packaging.
- Build with `./scripts/package.ps1`. Inspect the ZIP for `GuildLoom/` and nine sibling `GuildLoom_*` plugin directories, the correct manifest, bindings and offline generator. Exclude developer tools, credentials and private data.
- Tag the verified merge commit on `main` with an annotated tag such as `v1.0.0`. Publish the single `GuildLoom-<version>-forever.zip` produced by `scripts/package.ps1` with content type `application/zip`. [WowUp selects the Forever suffix](https://wowup.io/guide/get-addons/overview) and [uses the entire filename as the version](https://github.com/WowUp/WowUp/blob/v2.26.0/wowup-electron/app/services/addon-providers/github-addon-provider.ts#L253-L265). Link the PR, commit, completed checks and tag in the public release. Verify the [latest release](https://github.com/dennisclausen/guildloom/releases/latest) points to this tag and that the downloaded asset matches the local archive. Give WowUp users the repository URL `https://github.com/dennisclausen/guildloom`.
- State pending live checks prominently. The [in-game checklist](IN-GAME-TESTS.md) covers multiple guilds, late joins, mixed locales, login and reload, permissions, roster age, instances, chat restrictions, both styles, minimap placement and key bindings. Mock clients cannot establish live behavior.
