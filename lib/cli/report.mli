(** The pieces of text that the reports of the commands share. *)

open Perpend_core
open Perpend_manifest

val count : int -> string -> string
(** [count n word] is [n] and [word], with the plural [s] when [n] is not one:
    ["1 file"], ["2 files"]. *)

val section : ?files:int -> string -> string list -> string
(** [section ?files name lines] is a section of files: a header with [name] and
    the number of its files, as in ["unattributed (2 files)"], then a line per
    element of [lines], indented by two spaces.  Every line ends with a newline.
    The number of files is [files].  Without [files], it is the number of
    [lines]: every line stands for one file.  [files] is for a section where one
    line can stand for several files. *)

val ambiguous_line : string -> (Glob.t * Manifest.Id.t) list -> string
(** [ambiguous_line subject candidates] is a line of a report for one ambiguous
    file, or for several files with the same candidates: [subject], a colon and
    [candidates], as {!Candidates.to_string} prints them, as in
    ["src/a.css: **/__tests__/** (tests), **/*.css (styles)"].  [subject] is the
    text that stands for these files, such as the path of the file.  The
    function adds no indent and no newline: {!section} adds them to its
    lines. *)
