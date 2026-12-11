#!/usr/bin/env python3
"""Does this event get the full verification? The `scope` job of ci.yml and codeql.yml asks (#1010).

Branch model A (docs/DELIVERY.md): dev-swift → beta → master. The checks run once, on a PR into dev-swift that is
ready for review; a promotion (dev-swift → beta, beta → master, branches of this repository) is code already verified
on dev-swift, so only the branch-flow guard runs; a hotfix/* PR into beta or master never went through dev-swift, so it
gets the full set. A draft gets nothing. The PR's draft state, base and head are its *current* ones, read from the API
by the caller (not the event payload), so re-running an old run after the PR changed still decides right.

Prints, for $GITHUB_OUTPUT:
  run=true|false   whether the verification jobs run;
  kind=…           event (not a PR), full (ready PR into dev-swift, hotfix), promotion, draft, other;
  reason=…         one line for the log.
The `CI verdict` / `CodeQL verdict` job (the required check that cannot be skipped) passes a run with nothing run only
for kind=promotion: a draft, or a PR into beta/master that is neither a promotion nor a hotfix, fails it, so no skipped
check ever stands for "verified". Anything this script cannot decide (an unknown draft state) is a full run.

  scripts/ci_scope.py --event pull_request --base dev-swift --head fix/x --draft false \\
      --head-repo owner/repo --repo owner/repo
"""
import argparse
import sys

INTEGRATION = "dev-swift"
PROMOTIONS = {("beta", INTEGRATION), ("master", "beta")}
PROMOTION_BASES = ("beta", "master")
HOTFIX_PREFIX = "hotfix/"


def decide(event, base, head, draft, head_repo="", repo=""):
    """Return (run, kind, reason). `draft` is "true", "false" or anything else for unknown."""
    if event != "pull_request":
        return True, "event", f"{event or 'unknown event'}: not a pull request"
    draft = (draft or "").strip().lower()
    if draft not in ("true", "false"):
        return True, "full", "draft state unknown: run everything"
    if draft == "true":
        return False, "draft", "draft: the checks run when the PR is marked ready for review"
    if base == INTEGRATION:
        return True, "full", f"ready PR into {INTEGRATION}"
    if base in PROMOTION_BASES:
        if head.startswith(HOTFIX_PREFIX) and len(head) > len(HOTFIX_PREFIX):
            return True, "full", f"hotfix into {base}: it never went through {INTEGRATION}"
        if (base, head) in PROMOTIONS and head_repo and head_repo == repo:
            return False, "promotion", f"promotion {head} → {base}: verified on {INTEGRATION}, the branch-flow guard decides"
        return False, "other", f"{head} → {base} is neither a promotion nor a hotfix (branch-flow refuses it)"
    return False, "other", f"PR into {base}: only PRs into {INTEGRATION} (and hotfixes) are verified"


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    for name in ("event", "base", "head", "draft", "head-repo", "repo"):
        parser.add_argument(f"--{name}", default="")
    args = parser.parse_args(argv)
    run, kind, reason = decide(args.event, args.base, args.head, args.draft, args.head_repo, args.repo)
    print(f"run={'true' if run else 'false'}")
    print(f"kind={kind}")
    print(f"reason={reason}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
