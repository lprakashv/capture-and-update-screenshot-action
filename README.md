# Capture and update screenshots

Capture configured pages with Chromium in GitHub Actions. The action can build and serve the calling repository or capture a reachable website. It uploads PNG files as an artifact and can open a pull request to update images and a marked Markdown section.

The action runs on Linux with Node.js 20.19 or later. It installs its own dependencies. The calling repository supplies the page configuration and any build or server dependencies.

## Define pages

Add `screenshots.json` to the calling repository:

```json
{
  "publish": { "directory": "docs/screenshots", "file": "README.md", "marker": "course-screenshots" },
  "pages": [
    { "name": "home", "path": "/", "waitFor": "main" },
    {
      "name": "lesson",
      "path": "/",
      "viewport": { "width": 1440, "height": 900 },
      "steps": [
        { "action": "click", "selector": "a[href='#lesson']" },
        { "action": "waitFor", "selector": "h1" }
      ],
      "fullPage": true
    }
  ]
}
```

Each page starts in a fresh browser context. `name` is a unique filename without an extension. `path` starts with `/` and is relative to the base URL, including its directory path. For example, `https://example.com/course/` and `/lesson#step` resolve to `https://example.com/course/lesson#step`. The base URL must use HTTP or HTTPS and cannot contain a query or fragment. `waitFor` waits for a visible selector after navigation. Steps run in order: `click`, `fill` (with `value`), `press` (with `key`), or `waitFor`. Selectors use Playwright syntax. The default viewport is 1440 by 900 pixels. `fullPage` defaults to `false`. See [schema.json](schema.json) for the contract. Use a visible element as a readiness marker.

## Capture a repository build

Add this workflow to the calling repository. Change the commands and URL for your site.

```yaml
name: Screenshots
on: [push, pull_request]
permissions:
  contents: read
jobs:
  screenshots:
    runs-on: ubuntu-24.04
    steps:
      - uses: actions/checkout@v6
        with:
          persist-credentials: false
      - uses: actions/setup-node@v6
        with:
          node-version: '22'
      - uses: lprakashv/capture-and-update-screenshot-action@main
        with:
          config: screenshots.json
          source: repository
          build-command: npm ci && npm run build
          start-command: npm run preview -- --host 127.0.0.1 --port 4174
          base-url: http://127.0.0.1:4174
```

`repository` is the default source. The action runs the commands in the checked-out repository, waits for the base URL, and captures each page. `build-command` can be empty. `start-command` is required and must keep the server in the foreground. Commands are trusted shell code supplied by the caller. Download the `screenshots` artifact from the workflow run. For a stable dependency, replace `@main` with a reviewed commit SHA.

## Capture a public website

Use the same workflow, but set these action inputs and omit the build and start commands:

```yaml
          source: public
          base-url: https://example.com/course/
```

The runner must be able to reach the website. The action does not wait for deployment, so a public site can show a different revision from the calling commit. Use `repository` to capture the current checkout before deployment.

## Propose image and document updates

The optional `publish` object in the JSON selects a repository-relative image `directory`, UTF-8 Markdown `file`, and `marker` name. Add one pair of markers at the desired location:

```markdown
<!-- course-screenshots:start -->
<!-- course-screenshots:end -->
```

The action copies each PNG to the directory and replaces only the text between the markers with Markdown images. Links are relative to the Markdown file. Both markers must occur exactly once. Paths must stay inside the repository. Existing images with matching names are replaced; images removed from the configuration are not deleted.

To enable updates, set `publish` to `${{ github.event_name == 'push' && github.ref == 'refs/heads/main' }}`, give the job `contents: write` and `pull-requests: write`, and use `actions/checkout` with `fetch-depth: 0` and credentials persisted. The action commits changes to a dedicated branch and opens a pull request. Merge it to update the target branch. Enable **Allow GitHub Actions to create and approve pull requests** in repository Actions settings if needed. GitHub may not start checks for a pull request created with `GITHUB_TOKEN`; run required checks by an approved method before merging. If the target branch moves after capture, the action fails instead of proposing stale images. Without publication, use read-only permissions and do not persist checkout credentials.

## Inputs and output

| Input | Default | Purpose |
| --- | --- | --- |
| `config` | Required | JSON configuration path in the checked-out repository |
| `base-url` | Required | Site URL used to resolve page paths |
| `source` | `repository` | `repository` or `public` |
| `build-command` | Empty | Build command for `repository` |
| `start-command` | Empty | Foreground server command for `repository` |
| `ready-timeout` | `60` | Seconds to wait for the repository server |
| `artifact-name` | `screenshots` | Uploaded artifact name |
| `publish` | `false` | Propose updates on a push to the target branch |
| `publish-base` | `main` | Target branch for the update pull request |
| `publish-branch` | `screenshot-updates` | Dedicated update branch |
| `token` | `github.token` | Token used to open the update pull request |

The `directory` output gives the PNG directory on the runner for later steps in the same job. Each action invocation uses a separate temporary directory.

## Develop and verify

From a checkout of this repository, run:

```sh
npm ci
npm run lint
npm test
npm run coverage
npm run build
npx playwright install --only-shell chromium
node test/server.js
```

In a second terminal, capture the test site:

```sh
npm run run -- test/screenshots.json http://127.0.0.1:4174 /tmp/screenshot-action-output
```

Stop the test server with Ctrl+C. The action has no separate production deployment: commit and push it to GitHub, then reference its commit from a caller workflow. CI checks Node.js 20.19 and 22 and runs the action against the test site. Use GitHub-hosted Ubuntu runners for the documented setup.

[MIT License](LICENSE)
