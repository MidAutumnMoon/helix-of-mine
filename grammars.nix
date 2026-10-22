{
  stdenv,
  lib,
  runCommand,
  tree-sitter,
  fetchurl,
  includeGrammarIf ? _: true,
  grammarOverlays ? [ ],
  ...
}:
let
  languagesConfig = builtins.fromTOML (builtins.readFile ./languages.toml);
  grammarPins = builtins.fromJSON (builtins.readFile ./grammar-sources.json);
  isGitGrammar =
    grammar:
    builtins.hasAttr "source" grammar
    && builtins.hasAttr "git" grammar.source
    && builtins.hasAttr "rev" grammar.source;
  # Throw rather than fetch at eval time: an unpinned or stale grammar must
  # fail loudly instead of blocking evaluation on the network.
  pinFor =
    grammar:
    if
      grammarPins ? ${grammar.name}
      && grammarPins.${grammar.name}.rev == grammar.source.rev
      && grammarPins.${grammar.name}.git == grammar.source.git
    then
      grammarPins.${grammar.name}
    else
      throw ''
        helix: grammar '${grammar.name}' (${grammar.source.git}) has no pin at
        rev ${grammar.source.rev} in grammar-sources.json.
        Run contrib/update-grammar-sources.sh to regenerate the pins.
      '';
  # If `use-grammars.only` is set, use only those grammars.
  # If `use-grammars.except` is set, use all other grammars.
  # Otherwise use all grammars.
  useGrammar =
    grammar:
    if languagesConfig ? use-grammars.only then
      builtins.elem grammar.name languagesConfig.use-grammars.only
    else if languagesConfig ? use-grammars.except then
      !(builtins.elem grammar.name languagesConfig.use-grammars.except)
    else
      true;
  grammarsToUse = builtins.filter useGrammar languagesConfig.grammar;
  gitGrammars = builtins.filter isGitGrammar grammarsToUse;
  buildGrammar =
    grammar:
    let
      pin = pinFor grammar;
    in
    # see https://github.com/NixOS/nixpkgs/blob/79a616fd724cfc5c3ea28d5ca6d1355d196b07e9/pkgs/by-name/tr/tree-sitter/grammars/build-grammar.nix
    tree-sitter.passthru.buildGrammar {
      language = grammar.name;
      version = grammar.source.rev;
      src = fetchurl {
        inherit (pin) url hash;
      };
      location = grammar.source.subpath or null;
      # The pinned tarball can't be inspected at eval time for tree-sitter.json
      # metadata; the subpath above is authoritative.
      excludeBrokenTreeSitterJson = true;
    };
  grammarsToBuild = builtins.filter includeGrammarIf gitGrammars;
  builtGrammars = builtins.map (grammar: {
    inherit (grammar) name;
    value = buildGrammar grammar;
  }) grammarsToBuild;
  extensibleGrammars = lib.makeExtensible (self: builtins.listToAttrs builtGrammars);
  overlaidGrammars = lib.pipe extensibleGrammars (
    builtins.map (overlay: grammar: grammar.extend overlay) grammarOverlays
  );
  linkedGrammars = lib.filterAttrs (n: v: lib.isDerivation v) overlaidGrammars;
  sharedLibExtension = stdenv.hostPlatform.extensions.sharedLibrary;
  grammarLinks = lib.mapAttrsToList (
    name: artifact:
    "ln -s ${artifact}/${artifact.passthru.SHARED_LIB or "parser"} $out/${name}${sharedLibExtension}"
  ) linkedGrammars;
in
runCommand "consolidated-helix-grammars"
  {
    passthru.names = builtins.attrNames linkedGrammars;
  }
  ''
    mkdir -p $out
    ${builtins.concatStringsSep "\n" grammarLinks}
  ''
