(** The [files] command: every module with its files.

    [files] shows how well the manifest describes the repository.  It needs only
    the manifest and the paths of the files of the repository: it does not read
    the files themselves.  It shows which files each module gets, which files no
    pattern matches, and which files are ambiguous: patterns of several modules
    match them, and no single module wins.  {!Perpend_engine.Attribution}
    defines which module gets a file.  The report follows the manifest, module
    by module, so that the two can be read side by side while the patterns are
    adjusted. *)

open Perpend_core
open Perpend_manifest

val report : expand:bool -> Manifest.t -> Path.t list -> string
(** [report ~expand manifest paths] is the report for [paths]: a section for
    every module of [manifest] whose contents are files
    ({!Perpend_manifest.Manifest.Module.type-contents}), in the order of the
    manifest, then the sections [unattributed] and [ambiguous], then a summary
    line.  A module that stands for external packages has no patterns and gets
    no section.  A blank line separates the sections from each other and from
    the summary line.

    A section starts with its name and the number of its files in parentheses,
    as in ["lib/core (8 files)"], and has its lines below it, indented by two
    spaces.

    - The section of a module is for the files that belong to it.  A module with
      no files is shown too.  Its patterns match nothing, or every file that
      they match goes elsewhere: another module has the pattern that describes
      the file most closely, or the file is ambiguous.
    - [unattributed] is for the files that no pattern matches.
    - [ambiguous] is for the files that patterns of several modules match and
      that no single module wins.

    With [~expand:true], every file is a line of its section, in the order of
    [paths]: the path of the file, and in [ambiguous] also a colon and the
    candidates, as {!Candidates.to_string} prints them.  The candidates of a
    file are the patterns that compete for it, each with its module (see
    {!Perpend_engine.Attribution.of_path}).

    With [~expand:false], a directory can be folded: it is one line in place of
    the lines of the files under it.  The full list of a large repository can
    have thousands of lines, and it is hard to find a section in it.

    A directory is folded when all of this is true:

    - All the files of [paths] under it, at any depth, have the same verdict
      ({!Perpend_engine.Attribution.verdict}).  Two ambiguous verdicts are the
      same when their candidates are the same.
    - There are two such files or more.  With one file, the line would hide the
      name of the file and make the report no shorter.
    - It is not inside a directory that meets the two conditions above.  When a
      directory and a directory inside it both meet them, only the outer one is
      folded.

    The top level of the repository is never folded, so a file there is always
    a line.

    The line of a folded directory has its path with a final ['/'] and the
    number of the files under it, as in ["vendor/ (312 files)"]; in
    [ambiguous] the colon and the candidates follow.  It is at the place of the
    first of these files in [paths].  A file that is not under a folded
    directory is a line, as with [~expand:true].

    The summary line has the number of files, of unattributed files and of
    ambiguous files.  The numbers in a report count files, not lines.  The text
    ends with a newline. *)
