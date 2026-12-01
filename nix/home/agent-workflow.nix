# The agent workflow, on every host: OpenSpec decides what gets built, a
# few of Matt Pocock's skills decide how to work. The global CLAUDE.md
# (system/.claude/CLAUDE.md, "Workflow") says when to use which. Both are
# pinned in the flake, so the weekly flake-lock PR is how they update.
{
  inputs,
  lib,
  pkgs,
  ...
}:

let
  inherit (inputs.nixpkgs-unstable.legacyPackages.${pkgs.stdenv.hostPlatform.system}) openspec;

  # OpenSpec sends usage telemetry unless told not to.
  telemetryOff = {
    OPENSPEC_TELEMETRY = "0";
    DO_NOT_TRACK = "1";
  };

  # `openspec init` writes its core skills into a scratch project; keep
  # those. They find a repo's openspec/ themselves, so they work from
  # ~/.claude/skills in every repo, and never initialise a repo unasked.
  openspecSkills =
    pkgs.runCommand "openspec-skills-${openspec.version}"
      (
        telemetryOff
        // {
          nativeBuildInputs = [ openspec ];
          CI = "1";
          OPEN_SPEC_INTERACTIVE = "0";
        }
      )
      ''
        export HOME=$TMPDIR
        mkdir $TMPDIR/project && cd $TMPDIR/project
        openspec init --scope project --tools claude --no-animation .
        mkdir $out
        cp -rL .agents/skills/openspec* $out/
        for s in openspec openspec-propose openspec-apply-change openspec-archive-change \
          openspec-explore openspec-update-change openspec-sync-specs; do
          [ -f "$out/$s/SKILL.md" ] || { echo "openspec init made no $s skill" >&2; exit 1; }
        done
      '';

  # github.com/mattpocock/skills, only these. Left out: to-spec, to-tickets,
  # implement*, wayfinder and triage (OpenSpec covers them), code-review
  # (the built-in /code-review), and the rest.
  pocock = [
    "engineering/grill-with-docs" # you type it; runs grilling + domain-modeling
    "engineering/improve-codebase-architecture" # you type it; uses codebase-design
    "engineering/tdd"
    "engineering/diagnosing-bugs"
    "engineering/codebase-design"
    "engineering/domain-modeling"
    "engineering/prototype"
    "engineering/research"
    "engineering/retro" # you type it; uses writing-for-agents
    "productivity/grilling"
    "productivity/handoff" # you type it
    "productivity/writing-for-agents"
  ];
  pocockSkills = pkgs.runCommand "pocock-skills" { } ''
    mkdir $out
    for s in ${lib.escapeShellArgs pocock}; do
      cp -r ${inputs.mattpocock-skills}/skills/$s $out/
    done
  '';
in
{
  home.packages = [ openspec ];
  home.sessionVariables = telemetryOff;
  # Claude started outside a login shell (the desktop app, T3) too.
  dotfiles.claude.settings.env = telemetryOff;

  dotfiles.claude.skills = [
    openspecSkills
    pocockSkills
  ];
}
