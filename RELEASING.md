# Releasing PlaceCal

PlaceCal uses **Kamal 2** for deployments. Pushes to `main` auto-deploy to staging. Publishing a GitHub release deploys to production.

## 1. Validate changes on staging

Every pull request merged to `main` is automatically deployed to [placecal-staging.org](https://placecal-staging.org/) and added to the draft release by [release-drafter](https://github.com/release-drafter/release-drafter).

When several are merged close together, only the newest commit on `main` is deployed, and it includes the others. If its tests fail, staging stays as it was until a later commit passes.

1. For each PR in the [draft release](https://github.com/geeksforsocialchange/PlaceCal/releases):
   - **Bug fix**: Check the bug is fixed on staging. Screenshot it and comment on the issue.
   - **New feature**: Screenshot/video the feature on staging and comment on the PR.
2. Open new issues for anything that doesn't look right.
3. Add the `verified` label to resolved issues.

## 2. Deploy to production

1. [Edit the draft release](https://github.com/geeksforsocialchange/PlaceCal/releases).
2. Check the version number. Release Drafter sets it from the PR labels: any `enhancement` PR makes it a minor release, otherwise it's a patch.
3. Add a short plain-language summary of what's changed for people using PlaceCal at the top, above Release Drafter's list. Keep the "Full changelog" link and the list as they are, except for the PRs in step 4.
4. Set the release's target to the full SHA of the commit you checked on staging, and remove any PRs merged after that commit from the list.
5. Publish the release. This triggers the production deploy via GitHub Actions and posts the release notes to Discord.

## 3. Verify the deploy

```sh
# Check the deploy completed successfully
kamal app details -d production

# Check the running version
kamal app version -d production
```

You can also check the version number in the admin sidebar or the footer of [placecal.org](https://placecal.org/).

## 4. Rollback (if needed)

```sh
# List the versions still on the server (each version is a full commit SHA)
kamal app containers -d production

# Roll back to one of them
kamal rollback <version> -d production
```

## Manual deploys

For ad-hoc deploys (e.g. hotfixes), use the [workflow_dispatch trigger](https://github.com/geeksforsocialchange/PlaceCal/actions/workflows/test-and-deploy.yml) or deploy from your local machine:

```sh
kamal deploy -d staging    # or -d production
```
