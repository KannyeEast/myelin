# What the core alone (shell/ without its modules) has, read from its files,
# for the flake checks that boot it or check a settings file against it:
#   views    `island views` of a boot without a settings file: one
#            "id|title|group|on" line per core view (registry/Views.qml
#            `core`, in the order its `all` sorts them; every one is on)
#   viewsWith extra
#            the same with the modules' panels `extra` sorted in, a list of
#            { id, title, group, order, on } in the modules' folder order
#            (`on`: "on" or "off", as `island views` says)
#   ids      their ids, in that order (the names dock.sections takes)
#   states   the ids of those island.states turns on, in that order
#   targets  the IPC targets: every IpcHandler's `target:` in a .qml file
#            outside modules/
# A file these readers can't follow fails the evaluation, naming it.
{ lib, shell }:
let
  inherit (lib) splitString;
  fail = file: what: throw "nix/core.nix: shell/${file}: ${what}";
  viewsFile = "registry/Views.qml";
  viewsText = builtins.readFile (shell + "/${viewsFile}");
  # The text after `start` up to `end`
  between =
    file: start: end: text:
    let
      after = splitString start text;
    in
    if builtins.length after != 2 then
      fail file "no single `${start}`"
    else
      builtins.head (splitString end (builtins.elemAt after 1));
  # Views.qml's `core` list, its comment lines left out; empty for
  # `core: []` (an empty list written over lines needs no case of its own)
  coreText =
    if lib.hasInfix "readonly property var core: []" viewsText then
      ""
    else
      lib.concatMapStrings (l: if builtins.match "[ \t]*//.*" l == null then l + "\n" else "") (
        splitString "\n" (between viewsFile "readonly property var core: [" "\n    ]\n" viewsText)
      );
  # A property of one entry: a string literal, or `order` (a whole number)
  field =
    entry: name:
    let
      m = builtins.match ".*[[:space:]]${name}: ${if name == "order" then "([0-9]+)" else "\"([^\"]*)\""}.*" entry;
    in
    if m == null then fail viewsFile "a core view without ${name}: ${entry}" else builtins.head m;
  groups = map builtins.head (
    builtins.filter builtins.isList (
      builtins.split "\"([^\"]*)\"" (between viewsFile "readonly property var groups: [" "]" viewsText)
    )
  );
  rank =
    group:
    if group == "" then
      builtins.length groups
    else
      lib.lists.findFirstIndex (
        g: g == group
      ) (fail viewsFile "a view's group ${group} is none of `groups`") groups;
  # Every field read at once: a view without one fails even where the sort
  # never compares it
  entries = map (e: builtins.deepSeq e e) (
    lib.imap0 (i: entry: rec {
      inherit i;
      id = field entry "id";
      title = field entry "title";
      group = field entry "group";
      order = lib.toInt (field entry "order");
      enable = field entry "enable";
      g = rank group;
    }) (builtins.tail (splitString "{" coreText))
  );
  # Views.all's order: group (in `groups` order, "" last), then order, then
  # place in the list (the core's views first, then the modules' panels)
  sort = builtins.sort (
    a: b: a.g < b.g || (a.g == b.g && (a.order < b.order || (a.order == b.order && a.i < b.i)))
  );
  sorted = sort entries;
  # The views' lines, the modules' panels `extra` sorted in among the core's
  viewsWith =
    extra:
    lib.concatMapStringsSep "\n" (v: "${v.id}|${v.title}|${v.group}|${v.on}") (
      sort (
        map (v: v // { on = "on"; }) entries
        ++ lib.imap0 (
          i: v:
          v
          // {
            i = builtins.length entries + i;
            g = rank v.group;
          }
        ) extra
      )
    );
  # Every .qml file outside modules/, as [ { name; text; } ]
  qmlFiles =
    map
      (path: {
        name = lib.removePrefix "${toString shell}/" (toString path);
        text = builtins.readFile path;
      })
      (
        builtins.filter (
          path:
          lib.hasSuffix ".qml" (toString path) && !lib.hasPrefix "${toString shell}/modules/" (toString path)
        ) (lib.filesystem.listFilesRecursive shell)
      );
  targetsOf =
    f:
    let
      found = map builtins.head (
        builtins.filter (m: m != null) (
          map (builtins.match "[ \t]*target: \"([^\"]*)\"[ \t]*") (splitString "\n" f.text)
        )
      );
      handlers = builtins.length (splitString "IpcHandler {" f.text) - 1;
    in
    if builtins.length found != handlers then
      fail f.name "${toString handlers} IpcHandlers, ${toString (builtins.length found)} `target: \"<name>\"` lines"
    else
      found;
in
{
  inherit viewsWith;
  views = viewsWith [ ];
  ids = map (v: v.id) sorted;
  states = map (v: v.id) (builtins.filter (v: v.enable == "island.states") sorted);
  targets = lib.sort lib.lessThan (lib.concatMap targetsOf qmlFiles);
}
