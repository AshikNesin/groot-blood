# Starting a project

```sh
./new-app shop            # in ../shop
./new-app shop ~/code/shop
```

You need `git`, `node`, `pnpm` and `blood`. The project has its own `app/`, `web/`, `Makefile`, `Dockerfile`, GitHub workflows and `AGENTS.md`. It doesn't have `groot/`: `app/package.blood` names this repository and a version tag, and `blood` fetches it.

```blood
Dep { name: "groot", source: .Git { url: "https://github.com/ashiknesin/groot-blood.git", tag: "v0.1.0", path: "groot" }, caps: [..] }
```

Everything comes from the newest `v*` tag in this clone, or from the one `--tag` names, not from files you have changed since.

## Upgrading a project

In the project:

```sh
make upgrade TAG=v0.2.0
git diff
make test
```

It puts the new tag in `app/package.blood`, replaces `web/vendor/groot`, adds or updates the npm packages groot's pages use, and runs `blood pkg lock`. If the new version needs another Blood, it changes that in `workspace.blood` and the `Dockerfile` too. Your own code isn't touched.

`blood` lets a fetched package use the disk, the network and so on only where `workspace.blood` grants it. `new-app` works out the grants from this repository's `workspace.blood` and `groot/package.blood`, and an upgrade does it again. Your own grants go below the comment `Yours go here`.

## Releasing a version of groot

```sh
git tag v0.2.0 && git push origin v0.2.0
```

To try one before you push it, tag it in a clone and make a project from there. `--local` makes the project fetch groot from that clone:

```sh
git clone . /tmp/groot-trial && cd /tmp/groot-trial
git tag v0.2.0
./new-app --local trial
```

If the repository is private, whoever builds a project needs access to it. On your own machine that is `gh auth login` and `gh auth setup-git`. In GitHub Actions, give `setup-blood` a `token` that can read it. A `docker build` needs Git credentials passed in as a build secret, which the `Dockerfile` doesn't do.

## In groot's code

A project that fetches groot also checks the tests inside groot's ordinary files, and refuses those that provide a real clock, disk or random source. Put such tests in a `NAME_tests.blood` file, which a project skips.
