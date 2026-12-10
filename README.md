# Afterglow release

A GitHub Action that uploads your plugin's installers to [Afterglow](https://afterglow.audio) and
publishes the release. It installs the [afterglow CLI](https://github.com/miraclesupernova/afterglow-cli)
and runs `afterglow release publish`.

```yaml
on:
  push:
    tags: ["v*"]

jobs:
  release:
    runs-on: macos-latest
    steps:
      - uses: actions/checkout@v7
      # Build, sign and notarise your installers into dist/ here.
      - uses: miraclesupernova/afterglow-action@v1
        with:
          api-key: ${{ secrets.AFTERGLOW_API_KEY }}
          product: prd_01jdq8m5x3t0b6s8m4w2c9v7ra
          files: |
            dist/*.pkg
          notes-file: CHANGES.txt
```

For a pushed tag, the version is the tag without its leading `v`. In any other run, set `version`.

If you build the Windows and macOS installers in separate jobs, collect them into one job with
`actions/upload-artifact` and `actions/download-artifact`, then run this Action once with all of
them, since a release is published with exactly the files you give it.

Before a release is published, Afterglow reads each uploaded installer back and checks its
SHA-256, so the step waits for those checks (a few minutes for the largest installers). If a check
fails, the step fails with the reason and the release stays a draft; run the workflow again to
upload that installer anew. With `draft: true` the step doesn't wait.

## Inputs

| Input | |
|---|---|
| `api-key` | Required. A secret key, or a restricted key with `releases:write`. Keep it in a repository secret. |
| `product` | Required. The product's ID (`prd_...`). |
| `files` | Required. One glob per line. Add `@platform[/arch]` when the extension doesn't give the platform, or to set the architecture, as in `dist/*.zip@macos`. |
| `version` | The release's version. Defaults to the pushed tag without its leading `v`. |
| `channel` | `stable` or `beta`. Defaults to `stable`, or `beta` for a pre-release version. |
| `notes-file` | A plain text file of release notes. |
| `date` | The date compiled into the build, as `YYYY-MM-DD`. Defaults to today. |
| `draft` | Set to `true` to upload the installers but leave the release as a draft. |
| `public` | Set to `true` to make the release public: anyone may download it from the product's public links (in live mode), and plugins in trial are offered its installers. |
| `sparkle-key` | Your Sparkle EdDSA private key, from a secret, to sign macOS installers for Sparkle updates. |
| `cli-version` | The afterglow CLI version to run. Defaults to the version this release of the Action was made with. |
| `api-url` | The Afterglow API URL. Defaults to `https://api.afterglow.audio`. |

A pattern with `**` needs bash 4 or later. GitHub's hosted runners have it; on a self-hosted Mac,
install a current bash or list the directories without `**`.

## How the CLI is checked

The Action downloads the CLI for the runner's OS and architecture and checks its SHA-256 before
running it. For the default `cli-version`, the expected checksums are part of this Action, so the
check doesn't depend on the CLI's release page. If you set another `cli-version`, the download is
checked against that release's `SHA256SUMS`, which confirms it arrived intact but not who made
it, and the run shows a warning.

## Support

Please report bugs and ask questions at <support@afterglow.audio>.

## Licence

Apache License 2.0. See [LICENSE](LICENSE).
